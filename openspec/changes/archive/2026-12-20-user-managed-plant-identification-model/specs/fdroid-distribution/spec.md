# Spec Delta

## ADDED Requirements

### Requirement: APK builds do not require or bundle model weights
The Android APK SHALL build without running model export and SHALL NOT contain `model.onnx` or `model.onnx.data`. The release workflow SHALL NOT generate or upload a model ZIP.

#### Scenario: Clean app build without model export
- **WHEN** a clean checkout builds the Android APK without running the model exporter
- **THEN** the build succeeds and the APK contains neither `model.onnx` nor `model.onnx.data`

#### Scenario: Tagged app release
- **WHEN** the tagged release workflow builds the app
- **THEN** it uploads the APK with its existing checksum and provenance
- **AND** it does not generate or upload a model ZIP
