"""Export a PyTorch EfficientNet-Lite0 checkpoint to TFLite for LeafCheck.

Usage:
    python scripts/export_to_tflite.py \
        --checkpoint best_efficientnet_lite0.pth \
        --output assets/models/leafcheck_efficientnet_lite0.tflite \
        --class-mapping assets/models/class_mapping.json

Requirements:
    pip install torch torchvision timm litert-torch numpy
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import litert_torch
import numpy as np
import timm
import torch
import torch.nn as nn


class NHWCWrapper(nn.Module):
    """Accept standard TFLite [B, H, W, C] input and permute to PyTorch [B, C, H, W]."""

    def __init__(self, core_model: nn.Module) -> None:
        super().__init__()
        self.core_model = core_model

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return self.core_model(x.permute(0, 3, 1, 2).contiguous())


def load_class_count(class_mapping_path: Path, fallback: int = 17) -> int:
    """Return the number of classes defined in class_mapping.json (dict or list)."""
    if not class_mapping_path.exists():
        return fallback
    with class_mapping_path.open("r", encoding="utf-8") as handle:
        mapping = json.load(handle)
    if isinstance(mapping, (dict, list)) and len(mapping) > 0:
        return len(mapping)
    raise ValueError(f"Invalid class mapping in {class_mapping_path}")


def extract_state_dict(raw_checkpoint: Any) -> dict[str, torch.Tensor]:
    """Normalize common PyTorch checkpoint wrappers into a clean state_dict."""
    if isinstance(raw_checkpoint, dict):
        for key in ("model_state_dict", "state_dict", "model"):
            nested = raw_checkpoint.get(key)
            if isinstance(nested, dict):
                raw_checkpoint = nested
                break

    if not isinstance(raw_checkpoint, dict):
        raise TypeError("Unsupported checkpoint format; expected a state_dict mapping.")

    cleaned: dict[str, torch.Tensor] = {}
    for key, value in raw_checkpoint.items():
        clean_key = key.removeprefix("module.")
        cleaned[clean_key] = value
    return cleaned


def build_model(num_classes: int, model_name: str) -> torch.nn.Module:
    """Instantiate the EfficientNet-Lite0 architecture via timm."""
    candidates = [model_name]
    if model_name == "efficientnet_lite0":
        candidates.append("tf_efficientnet_lite0")

    last_error: Exception | None = None
    for candidate in candidates:
        try:
            return timm.create_model(
                candidate,
                pretrained=False,
                num_classes=num_classes,
            )
        except Exception as exc:  # noqa: BLE001
            last_error = exc
    raise RuntimeError(f"Unable to construct EfficientNet-Lite0 ({candidates}): {last_error}")


def load_tflite_interpreter(tflite_path: Path) -> Any:
    """Load a LiteRT / TFLite interpreter for numerical parity verification."""
    try:
        from ai_edge_litert.interpreter import Interpreter

        return Interpreter(model_path=str(tflite_path))
    except ImportError:
        pass

    try:
        import tensorflow as tf

        return tf.lite.Interpreter(model_path=str(tflite_path))
    except ImportError:
        pass

    try:
        from tflite_runtime.interpreter import Interpreter

        return Interpreter(model_path=str(tflite_path))
    except ImportError as exc:
        raise ImportError(
            "Install ai-edge-litert, tensorflow, or tflite-runtime to verify parity."
        ) from exc


def verify_numerical_parity(
    wrapped_model: torch.nn.Module,
    tflite_path: Path,
    sample_nhwc: torch.Tensor,
    rtol: float = 1e-3,
    atol: float = 1e-4,
) -> None:
    """Run PyTorch and TFLite on identical NHWC input and verify numpy.allclose."""
    with torch.no_grad():
        torch_output = wrapped_model(sample_nhwc).cpu().numpy()

    interpreter = load_tflite_interpreter(tflite_path)
    interpreter.allocate_tensors()

    input_details = interpreter.get_input_details()[0]
    output_details = interpreter.get_output_details()[0]

    np_input = sample_nhwc.cpu().numpy().astype(np.float32)
    expected_shape = tuple(input_details["shape"])
    if np_input.shape != expected_shape:
        raise ValueError(
            f"Input shape mismatch: expected {np_input.shape} vs TFLite {expected_shape}"
        )

    interpreter.set_tensor(input_details["index"], np_input)
    interpreter.invoke()
    tflite_output = interpreter.get_tensor(output_details["index"])

    max_abs_diff = float(np.max(np.abs(torch_output - tflite_output)))
    is_close = bool(np.allclose(torch_output, tflite_output, rtol=rtol, atol=atol))
    print(f"TFLite input shape: {expected_shape} | output shape: {tuple(output_details['shape'])}")
    print(f"Parity check — max_abs_diff={max_abs_diff:.6e}, allclose={is_close}")
    if not is_close:
        raise AssertionError(
            f"TFLite output diverged from PyTorch (max_abs_diff={max_abs_diff:.6e}, "
            f"rtol={rtol}, atol={atol})"
        )


def export_model(
    checkpoint_path: Path,
    output_path: Path,
    class_mapping_path: Path,
    model_name: str,
    num_classes: int | None,
) -> None:
    """Load checkpoint, convert via litert_torch, and verify numerical parity."""
    resolved_classes = num_classes or load_class_count(class_mapping_path)
    base_model = build_model(num_classes=resolved_classes, model_name=model_name)

    checkpoint = torch.load(checkpoint_path, map_location="cpu", weights_only=True)
    state_dict = extract_state_dict(checkpoint)
    base_model.load_state_dict(state_dict, strict=True)
    base_model.eval()

    wrapped_model = NHWCWrapper(base_model).eval()

    # Deterministic NHWC [1, 224, 224, 3] input normalized with ImageNet statistics.
    rng = np.random.default_rng(seed=42)
    sample_np = rng.standard_normal((1, 224, 224, 3), dtype=np.float32)
    sample_input = torch.from_numpy(sample_np)

    edge_model = litert_torch.convert(wrapped_model, (sample_input,))
    output_path.parent.mkdir(parents=True, exist_ok=True)
    edge_model.export(str(output_path))
    print(f"Exported TFLite model to {output_path}")

    verify_numerical_parity(wrapped_model, output_path, sample_input)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Convert EfficientNet-Lite0 PyTorch weights to TFLite."
    )
    parser.add_argument(
        "--checkpoint",
        type=Path,
        default=Path("best_efficientnet_lite0.pth"),
        help="Path to the trained PyTorch .pth checkpoint.",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("assets/models/leafcheck_efficientnet_lite0.tflite"),
        help="Destination path for the exported .tflite flatbuffer.",
    )
    parser.add_argument(
        "--class-mapping",
        type=Path,
        default=Path("assets/models/class_mapping.json"),
        help="Path to class_mapping.json used to infer num_classes.",
    )
    parser.add_argument(
        "--model-name",
        type=str,
        default="tf_efficientnet_lite0",
        help="timm model name (e.g. tf_efficientnet_lite0 or efficientnet_lite0).",
    )
    parser.add_argument(
        "--num-classes",
        type=int,
        default=None,
        help="Optional explicit class count override (defaults to len(class_mapping.json)).",
    )
    return parser.parse_args()


if __name__ == "__main__":
    args = parse_args()
    export_model(
        checkpoint_path=args.checkpoint,
        output_path=args.output,
        class_mapping_path=args.class_mapping,
        model_name=args.model_name,
        num_classes=args.num_classes,
    )