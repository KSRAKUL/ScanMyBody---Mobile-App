# ScanMyBody

A mobile app that classifies brain MRI scans. It combines a Flutter app with a FastAPI backend running an EfficientNet-B0 model, and shows a Grad-CAM heatmap of the areas that influenced each result.

![Flutter](https://img.shields.io/badge/Flutter-3.27-02569B?logo=flutter&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-0.115-009688?logo=fastapi&logoColor=white)
![PyTorch](https://img.shields.io/badge/PyTorch-2.5-EE4C2C?logo=pytorch&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-ready-2496ED?logo=docker&logoColor=white)

> **Medical disclaimer:** This project is for research and education only. It is not a medical device and does not replace a diagnosis by a qualified doctor.

## Sample output

Results of the shipped model on the scans in [`samples`](samples):

![Input scans, Grad-CAM heatmaps and predictions](docs/images/sample_outputs.png)

## Features

- **Four classes:** glioma, meningioma, pituitary tumor and no tumor, with a confidence score
- **Grad-CAM heatmap:** shows which areas of the scan drove the prediction
- **Input check:** rejects photos and other images that do not look like a brain MRI
- **History:** saved scans stay on the device, and their full reports can be reopened
- **Share and save:** send a report to other apps, or save the images to the gallery
- **Settings:** dark mode, history on or off, and the server address

## Workflow

![Workflow from image selection to report](docs/images/workflow.svg)

## Architecture

![App and backend components](docs/images/architecture.svg)

| Part | Technology |
|---|---|
| Mobile app | Flutter, Dart, Material 3 |
| API | FastAPI, Uvicorn |
| Model | EfficientNet-B0, PyTorch |
| Image processing | OpenCV, Pillow |
| Deployment | Docker, Render |

## Model results

Measured with [`backend/training/evaluate.py`](backend/training/evaluate.py) on the Testing folder of a public four-class brain MRI dataset. 103 test images that also appear in the training folder were left out.

![Confusion matrix](docs/images/confusion_matrix.svg)

| Class | Precision | Recall |
|---|---:|---:|
| Glioma | 99.65% | 94.33% |
| Meningioma | 94.36% | 99.01% |
| No tumor | 99.36% | 100.00% |
| Pituitary | 99.66% | 99.32% |
| **Accuracy (1,208 images)** | | **98.18%** |

The input check wrongly rejects 1.4% of these scans.

**Limitations**

- Scans from other hospitals, scanners or sequences may give lower accuracy than this dataset.
- The model always picks one of its four classes, so other conditions are not recognized.
- The heatmap is coarse. It shows where the model looked, not the outline of a tumor, and it can miss the lesion.
- The input check is a simple filter. Other grayscale images with a similar shape can pass.

## Getting started

### 1. Run the backend

Requires Python 3.10 to 3.12. Run these commands from the project root:

```bash
python -m venv venv
venv\Scripts\activate            # Windows
source venv/bin/activate         # Linux or macOS

pip install -r backend/requirements.txt
uvicorn backend.main:app --host 0.0.0.0 --port 8000
```

Open `http://localhost:8000/docs` to try the API. The [`samples`](samples) folder has one scan per class.

Or use Docker:

```bash
docker build -t scanmybody .
docker run -p 8000:10000 scanmybody
```

### 2. Run the app

Requires Flutter 3.27 or later.

```bash
cd mobile
flutter pub get
flutter run
```

The app connects to `http://10.0.2.2:8000` by default, which is your computer as seen from the Android emulator. On a real phone:

1. Connect the phone and the computer to the same Wi-Fi network.
2. In the app, open **Settings > Server** and enter your computer's address, for example `http://192.168.1.5:8000`.

To build an APK with a fixed server address:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://your-server.example
```

### 3. Deploy to Render (optional)

[`render.yaml`](render.yaml) describes the service. Create a Blueprint from this repository on [Render](https://render.com), then use its URL as the server address in the app.

## API

### `POST /api/v1/analyze`

Send the image as multipart form data in the `file` field (JPG or PNG, up to 15 MB).

```bash
curl -F "file=@samples/meningioma.jpg" http://localhost:8000/api/v1/analyze
```

```json
{
  "status": "success",
  "classification": {
    "type": "meningioma",
    "confidence": 0.9971,
    "risk": "High",
    "class_index": 1,
    "probabilities": {
      "glioma": 0.0,
      "meningioma": 0.9971,
      "notumor": 0.0022,
      "pituitary": 0.0007
    }
  },
  "xai": {
    "explanation": "The scan was classified as meningioma with 99.7% confidence. Model attention is focused on the lower-left area of the image."
  },
  "gradcam": {
    "available": true,
    "heatmap_base64": "iVBORw0KGgo...",
    "tumor_location": "Model attention is focused on the lower-left area of the image"
  }
}
```

`risk` is a fixed label per class: High for glioma and meningioma, Medium for pituitary, Low for no tumor. `gradcam` values are `null` when no tumor is found.

| Status | Meaning |
|---|---|
| 200 | Analysis finished |
| 400 | Unreadable image, or not a brain MRI |
| 413 | File larger than 15 MB |
| 500 | Analysis failed |

### `GET /api/v1/health`

Returns `{"status": "ok", "model_loaded": true}`.

## Project structure

```text
backend/
  api/endpoints.py          API routes
  core/config.py            Settings
  models/                   Model weights and class names
  services/
    validator.py            Input check
    preprocessing.py        Image decoding and transform
    inference.py            Classifier and Grad-CAM pass
    gradcam.py              Heatmap image and position text
    report.py               Explanation text
  tests/                    API tests
  training/                 Training and evaluation scripts
mobile/
  lib/core/                 Theme, settings, helpers
  lib/features/             One folder per screen
  lib/models/               Data classes
  lib/services/             API client and scan history
  test/                     App tests
docs/images/                Images used in this file
samples/                    Example scans
Dockerfile
render.yaml
```

## Tests

```bash
pip install -r backend/requirements-dev.txt
pytest

cd mobile
flutter analyze
flutter test
```

## Training

The dataset folder needs `Training`, `Validation` and `Testing` sub-folders, each with one folder per class.

```bash
python backend/training/train.py --data "path/to/dataset"
python -m backend.training.evaluate "path/to/dataset/Testing" --exclude "path/to/dataset/Training"
```

## Related project

[Explainable AI for Brain Tumor Classification with Stacked Transfer Learning](https://github.com/KSRAKUL/Explainable-AI-for-Brain-Tumor-classification-with-Stacked-Transfer-Learning)

## Author

**KSRAKUL** - [GitHub](https://github.com/KSRAKUL) | [LinkedIn](https://www.linkedin.com/in/ksrakul)
