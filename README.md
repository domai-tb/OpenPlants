# OpenPlants 🌱

OpenPlants is an open-source, privacy-friendly Flutter companion for tracking plant care.

## Features

- Plant collection, care schedules, journal, and photo timeline
- Local care reminders
- Plant identification, symptom diagnosis, and light assessment
- Dark mode, system text scaling, and English/German/Spanish localization

Plant identification can download the optional ONNX model on request from the official Hugging Face repository through
Model Information. Model weights are not bundled in the APK; photos and inference stay on-device.

## Development

Flutter is pinned with FVM. From the repository root:

```bash
fvm flutter pub get
fvm flutter run
fvm flutter analyze
fvm flutter test --dart-define=platform=vm
```

Feature modules live under `lib/pages/`; app-wide services and dependency setup live under `lib/core/`. Tests are in `test/`.

## License

AGPL v3 — See [LICENSE](LICENSE.md).
