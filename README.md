# LeafCheck

Offline medicinal and botanical leaf identification mobile application built with **Flutter**, **TensorFlow Lite (`tflite_flutter`)**, and a local catalog (`assets/data/plants_db.json`).

## Overview & Problem Statement
Identifying medicinal and botanical leaves reliably in the field can be difficult—especially when leaf species share similar foliage structures or when internet connectivity is unavailable. **LeafCheck** runs on-device without needing an internet connection to classify leaf images across **17 classes** (15 medicinal/botanical leaf classes plus `32_non_target_leaf` and `34_not_a_leaf`), displaying reference leaf visuals, safety/toxicity warnings, benefits, label explanations, and botanical descriptions.

> **Disclaimer:** LeafCheck is an offline educational reference tool and can make mistakes. Always verify plant identity and safe preparation with qualified experts or healthcare professionals before any use or consumption.

## Dataset & Data Preparation
- **Dataset:** `MedLeaves_Dataset` (`5,100` indexed images across `17` classes, spanning `isolated` and `natural` leaf domains)
- **Dataset Link:** `https://data.mendeley.com/datasets/tsvdyhbphs`
- **Mixed Dataset & Leakage-Safe Split:** This dataset combines images from `https://www.kaggle.com/datasets/ai4a-lab/herb-plant-classification-dataset` with supplementary/collected leaf images (`https://www.inaturalist.org/`). Images are verified with `PIL` and `SHA-256`, clustered within each `(class, domain)` using perceptual `dhash` (`threshold = 6`, `seed = 42`), and split `70% / 15% / 15%` at the group level into **3,570 train**, **767 validation**, and **763 test** samples so near-duplicates remain in a single split.
- **App Data & Assets:** Class mappings live in `assets/data/class_mapping.json`, plant metadata/benefits/safety notes live in `assets/data/plants_db.json`, and reference leaf photos live in `assets/images/plants/`.

## Machine Learning Model & Baseline Comparison
- **Training Notebook:** Google Colab notebook (`<PASTE_NOTEBOOK_LINK_OR_PATH_HERE>.ipynb`) using `tf_efficientnet_lite0.in1k` and exported for on-device inference via TensorFlow Lite (`tflite_flutter`).
- **Evaluation Summary (Held-Out Test Set, `N = 763`):**

| Metric | Baseline (Frozen Features + Logistic Regression, `C=0.01`) | Fine-Tuned `EfficientNet-Lite0` | Delta |
| :--- | :---: | :---: | :---: |
| **Test Accuracy** | `76.80%` | `86.37%` | `+9.57%` |
| **Macro Precision** | `77.16%` | `86.70%` | `+9.54%` |
| **Macro Recall** | `76.80%` | `86.38%` | `+9.58%` |
| **Macro F1-Score** | `76.72%` | `86.43%` | `+9.72%` |
| **Weighted F1-Score** | `76.70%` | `86.42%` | `+9.72%` |
| **Top-3 Test Accuracy** | — | `94.50%` | — |
| **Avg Forward Latency (CUDA)** | — | `1.39 ms/img` | — |

- **Key Observations:** Fine-tuning `EfficientNet-Lite0` (`84.88%` best validation accuracy across 15 epochs) substantially outperformed frozen-feature logistic regression across almost all classes—most notably Class 7 (`+0.2347` F1), Class 1 (`+0.1822` F1), Class 5 (`+0.1758` F1), and Class 12 (`+0.1482` F1)—while visually similar foliage (such as species sharing compound/leaflet structures) or out-of-catalog leaves can still cause occasional misclassifications, motivating clear confidence/rejection handling and safety disclaimers.

## Application Features
- **Input:** Capture or select leaf images through the scanner/camera workflow.
- **Prediction:** On-device TFLite preprocessing and inference with rejection handling for non-target leaves and non-leaf scenes.
- **Results & Profile:** Compact `ResultScreen` summary and `PlantProfileScreen` with reference leaf preview, safety/toxicity notes, collapsible benefits, tag explanations (`Herbal`, `Edible`, `Toxic / Caution`), and justified botanical descriptions.
- **Usable Interface:** Offline plant library browsing, clear guidance prompts, and safety disclaimers.

## Setup, Verification & APK Build
```powershell
C:\flutter\bin\flutter.bat pub get
C:\flutter\bin\flutter.bat analyze
C:\flutter\bin\flutter.bat test
C:\flutter\bin\flutter.bat run