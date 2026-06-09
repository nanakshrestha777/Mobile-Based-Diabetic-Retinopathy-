# Nayan

A new Flutter project.

## On-Device Android Inference

The Android app runs locally with the bundled ONNX model and does not make HTTP requests.

For testing on a physical phone, enable USB debugging and run:

```bash
cd camera_gallery_app
flutter run -d <your-android-device-id>
```

The app uses the native Android bridge to run the model and generate a CAM-style explanation heatmap from exported feature maps.

## Python Grad-CAM

The file [models/deploystage1.py](models/deploystage1.py) now includes a hook-based Grad-CAM helper that generates a standalone heatmap image from the PyTorch model and saves it as `gradcam_heatmap.png` when run as a script.

## Genuine Grad-CAM API

If you want a true Grad-CAM result from the PyTorch model, run the FastAPI service in [models/gradcam_api.py](models/gradcam_api.py). It accepts an uploaded image and returns the prediction plus a Grad-CAM heatmap encoded as PNG base64.

Run it from the `models` folder:

```bash
python gradcam_api.py
```

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
