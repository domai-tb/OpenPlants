# Proposal

## Why

The current setup requires users to download four Hugging Face files manually, then select them through a file picker. Identification can also be enabled without an installed model, so adding a plant may fail only after inference starts.

## What Changes

- Keep ONNX weights out of the APK and build independent of model export.
- Replace browser download and local-file import with an explicit in-app **Download model** action that fetches the four runtime files from the official Hugging Face repository.
- Stage, validate, and activate downloaded files as one package. Show download progress and allow cancellation; any failure or cancellation preserves the current installation and settings.
- Block enabling identification until a valid model is installed. Keep the setting off and offer a download action when no model exists.
- If an installed model is removed while identification is enabled, preserve the preference but show missing-model status and prevent identification.
- Check model availability before add-plant identification starts. If the model is absent, offer download or manual entry without losing the plant form.
- Keep onboarding setup optional. Downloading a model does not enable identification.
- Clarify that an explicit model download uses internet access; plant photos, inference, and model use after download remain on-device.
- Do not add local-file import, ZIP handling, automatic model updates, or model weights to the APK.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `plant-model-management`: download the four official files in-app; validate and activate them atomically.
- `plant-identification-model-loading`: require an installed model before enabling or running identification.
- `plant-classifier`: keep graph, external data, metadata, and labels paired from one installation.
- `model-info-display`: download, replace, and remove models from Model Information.
- `identification-ui`: gate the setting and add-plant identification on model availability; provide download and manual-entry paths.
- `local-privacy-onboarding`: explain explicit model download while preserving local photo processing and inference.
- `fdroid-distribution`: keep APK builds independent from model export and exclude model weights.

## Impact

- Model download and storage, classifier loading, Settings, Model Information, onboarding, and add-plant identification.
- Android network access, localization, user documentation, and focused tests.
