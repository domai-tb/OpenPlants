# Tasks

## 1. Keep model files outside the app package

- [x] 1.1 Change `scripts/run_export.sh` to write generated ONNX files outside Flutter assets; verify the script syntax and output path.
- [x] 1.2 Restrict `pubspec.yaml` to the small migration labels asset; build the APK without model export and verify it contains no ONNX graph or sidecar.
- [x] 1.3 Remove model export and model-artifact upload from `.github/workflows/release-preflight.yml`; verify tagged APK checksum and provenance steps remain.
- [x] 1.4 Update user documentation to describe the in-app Hugging Face download, its four runtime files, and local inference; verify the URL and filenames.

## 2. Download, validate, and install the model package

- [x] 2.1 Replace local-file selection with an explicit HTTPS download from the official Hugging Face repository; resolve one repository revision for all four files and test the source URLs.
- [x] 2.2 Stream all four files into staging, report progress, support cancellation, and test network errors, cleanup, and preservation of an existing installation.
- [x] 2.3 Route downloaded staging files through existing size, metadata, label, and ONNX validation; test valid current metadata and incompatible or corrupt downloads.
- [x] 2.4 Activate a validated download through the existing atomic package pointer; test cancellation, failed replacement, interrupted activation, and preservation of the old model.
- [x] 2.5 Compute the deterministic package fingerprint from downloaded file contents; test repeatability and content changes.
- [x] 2.6 Migrate only legacy caches with verified identities and digests; keep the allowlist empty when no artifacts can be verified.
- [x] 2.7 Replace the legacy-cache file-import fallback with an in-app download action and remove model-file-picker paths; test missing and unverifiable legacy-cache states.

## 3. Gate identification and expose downloads

- [x] 3.1 Keep identification default-off and prevent enabling it without a valid installed model; test Settings behavior and persisted state.
- [x] 3.2 Replace Model Information browser/import actions with Download model, progress, cancellation, retryable errors, replacement, and removal; test status refresh and failure preservation.
- [x] 3.3 Change onboarding setup to a skippable model download that never enables identification automatically; test success, skip, cancellation, and failure.
- [x] 3.4 Show Download model in Settings and missing-model states; check installation before add-plant camera or inference, offer manual entry, and preserve form state; test each path.
- [x] 3.5 Update English and German download, missing-model, progress, error, and privacy strings; regenerate localization and verify generated files.

## 4. Verify integration

- [x] 4.1 Run focused download, validator, package-store, classifier, and Model Information tests; verify failed downloads preserve the installed package and settings.
- [x] 4.2 Verify no-model, download, enabled, disabled, replacement, removal, and add-plant manual-entry states; verify photos and inference stay local.
- [x] 4.3 Run strict OpenSpec validation, `fvm flutter analyze`, relevant focused tests, and a release APK build; inspect the APK for excluded ONNX weights.
