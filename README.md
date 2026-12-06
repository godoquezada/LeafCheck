# LeafCheck

Offline medicinal and botanical leaf identification Flutter application powered by TensorFlow Lite (`EfficientNet-Lite0`) and a local catalog (`assets/plants_db.json`).

## Overview
LeafCheck helps users identify supported medicinal/botanical leaf classes (including toxic lookalikes and non-target/non-leaf rejection classes) offline, displaying classification results, reference leaf visuals, safety warnings, benefits, label explanations, and botanical descriptions.

> **Disclaimer:** LeafCheck is an educational and offline reference tool and can make mistakes. Always verify plant identity and safe preparation before use or consumption[cite: 2].

## Dataset & Data Preparation
- **Dataset:** `MedLeaves_Dataset` (17 classes total: 15 supported plant classes and 2 rejection classes; 5,100+ images)[cite: 2].
- **Source & Mixed Composition:** Primary public dataset link: `<PASTE_DATASET_LINK_HERE>`. Because this dataset is combined/mixed, document here which portion comes from the linked source and which additional/supplementary images were added, along with total original records, preprocessing/resizing steps, train/validation/test splits, and source permissions/licensing[cite: 2, 6].

## Machine Learning Model & Baseline Comparison
- **Model Architecture:** `EfficientNet-Lite0` exported to TensorFlow Lite (`tflite_flutter`) for on-device inference[cite: 2].
- **Baseline & Evaluation Summary:** Summarize your baseline model vs. `EfficientNet-Lite0` results from your training notebook here (e.g., accuracy, precision/recall/F1, and key observations across classes)[cite: 2, 8].

## Project Structure
- `lib/` — Flutter UI screens (`ResultScreen`, `PlantProfileScreen`, scanner/library views), models (`PlantInfo`), and services.
- `assets/plants_db.json` — Offline plant metadata, benefits, tag explanations, and safety notes.
- `assets/images/plants/` — Reference leaf images matched by plant ID.
- `test/` — Automated unit and widget tests.

## Setup & Verification
```powershell
C:\flutter\bin\flutter.bat pub get
C:\flutter\bin\flutter.bat analyze
C:\flutter\bin\flutter.bat test
C:\flutter\bin\flutter.bat run