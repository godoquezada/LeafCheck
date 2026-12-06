import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Supported 4D tensor layouts for EfficientNet-Lite0 input tensors.
enum TensorLayout {
  nhwc,
  nchw,
}

/// Preprocessed Float32 tensor payload ready for TFLite inference.
class PreprocessedInput {
  const PreprocessedInput({
    required this.floatBuffer,
    required this.tensorBytes,
    required this.layout,
  });

  final Float32List floatBuffer;
  final Uint8List tensorBytes;
  final TensorLayout layout;
}

/// Image preprocessing and probability normalization utilities for LeafCheck.
class ImagePreprocessor {
  ImagePreprocessor._();

  static const int inputSize = 224;
  static const int channelCount = 3;

  // Standard ImageNet normalization statistics in RGB order.
  static const List<double> imageNetMean = [0.485, 0.456, 0.406];
  static const List<double> imageNetStd = [0.229, 0.224, 0.225];

  /// Inspects a TFLite tensor shape (`interpreter.getInputTensor(0).shape`)
  /// and resolves whether it expects NHWC `[1, 224, 224, 3]` or NCHW `[1, 3, 224, 224]`.
  static TensorLayout detectLayout(List<int> shape) {
    if (shape.length != 4 || shape[0] != 1) {
      throw ArgumentError(
        'Expected 4D batch-1 input tensor shape, got $shape.',
      );
    }

    if (shape[1] == inputSize &&
        shape[2] == inputSize &&
        shape[3] == channelCount) {
      return TensorLayout.nhwc;
    }

    if (shape[1] == channelCount &&
        shape[2] == inputSize &&
        shape[3] == inputSize) {
      return TensorLayout.nchw;
    }

    throw ArgumentError(
      'Unsupported input tensor shape $shape. Expected [1, 224, 224, 3] or [1, 3, 224, 224].',
    );
  }

  /// Crops the input image to a centered 1:1 square matching the viewfinder
  /// guide, resizes to 224x224 RGB, and normalizes with ImageNet mean & std.
  static PreprocessedInput preprocessImageBytes(
    Uint8List imageBytes,
    List<int> inputShape,
  ) {
    final layout = detectLayout(inputShape);
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      throw const FormatException('Unable to decode the selected image.');
    }

    // Bake EXIF orientation so the center crop matches what the user saw.
    final oriented = img.bakeOrientation(decoded);

    final cropSize = math.min(oriented.width, oriented.height);
    final cropX = (oriented.width - cropSize) ~/ 2;
    final cropY = (oriented.height - cropSize) ~/ 2;

    final cropped = img.copyCrop(
      oriented,
      x: cropX,
      y: cropY,
      width: cropSize,
      height: cropSize,
    );

    final resized = img.copyResize(
      cropped,
      width: inputSize,
      height: inputSize,
      interpolation: img.Interpolation.linear,
    );

    final rgb = (resized.numChannels == channelCount && !resized.hasPalette)
        ? resized
        : resized.convert(numChannels: channelCount);

    final floatBuffer = Float32List(inputSize * inputSize * channelCount);
    final planeSize = inputSize * inputSize;

    final meanR = imageNetMean[0];
    final meanG = imageNetMean[1];
    final meanB = imageNetMean[2];
    final stdR = imageNetStd[0];
    final stdG = imageNetStd[1];
    final stdB = imageNetStd[2];

    var nhwcIndex = 0;
    for (var y = 0; y < inputSize; y++) {
      for (var x = 0; x < inputSize; x++) {
        final pixel = rgb.getPixel(x, y);
        final r = (pixel.rNormalized.toDouble() - meanR) / stdR;
        final g = (pixel.gNormalized.toDouble() - meanG) / stdG;
        final b = (pixel.bNormalized.toDouble() - meanB) / stdB;

        if (layout == TensorLayout.nhwc) {
          floatBuffer[nhwcIndex++] = r;
          floatBuffer[nhwcIndex++] = g;
          floatBuffer[nhwcIndex++] = b;
        } else {
          final spatialOffset = y * inputSize + x;
          floatBuffer[spatialOffset] = r;
          floatBuffer[planeSize + spatialOffset] = g;
          floatBuffer[(2 * planeSize) + spatialOffset] = b;
        }
      }
    }

    return PreprocessedInput(
      floatBuffer: floatBuffer,
      tensorBytes: floatBuffer.buffer.asUint8List(),
      layout: layout,
    );
  }

  /// Returns a probability distribution over classes. If the model outputs raw
  /// logits (sum deviates from 1.0 or values fall outside [0, 1]), applies
  /// numerically stable softmax.
  static List<double> ensureProbabilities(List<double> rawOutput) {
    if (rawOutput.isEmpty) {
      return const [];
    }

    var sum = 0.0;
    var allInUnitRange = true;
    for (final value in rawOutput) {
      if (value.isNaN || value.isInfinite) {
        allInUnitRange = false;
        break;
      }
      if (value < 0.0 || value > 1.0) {
        allInUnitRange = false;
      }
      sum += value;
    }

    if (allInUnitRange && (sum - 1.0).abs() <= 1e-3) {
      return List<double>.from(rawOutput, growable: false);
    }

    return softmax(rawOutput);
  }

  /// Computes a numerically stable softmax over [logits].
  static List<double> softmax(List<double> logits) {
    if (logits.isEmpty) {
      return const [];
    }

    final maxLogit = logits.reduce(math.max);
    final exps = List<double>.filled(logits.length, 0.0);
    var sumExp = 0.0;
    for (var i = 0; i < logits.length; i++) {
      final expVal = math.exp(logits[i] - maxLogit);
      exps[i] = expVal;
      sumExp += expVal;
    }

    if (sumExp == 0.0) {
      final uniform = 1.0 / logits.length;
      return List<double>.filled(logits.length, uniform, growable: false);
    }

    for (var i = 0; i < exps.length; i++) {
      exps[i] /= sumExp;
    }
    return exps;
  }
}
