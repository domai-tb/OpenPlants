# Design

## Context

See `proposal.md` for motivation. The official Hugging Face repository publishes `model.onnx`, `model.onnx.data`, `labels.json`, and `onnx_export_info.json` as separate files. The app already validates these files, stores immutable package directories, activates them through a durable pointer, and keeps classifier sessions tied to one active package.

The current UI opens the repository in a browser and imports files through a picker. The classifier and UI also need a clear precondition for an enabled setting when a valid package is absent.

## Goals / Non-Goals

**Goals:**

- Download the four official runtime files only after a user action.
- Reuse existing validation, fingerprinting, package activation, and recovery behavior.
- Preserve the current installation when download, validation, cancellation, or activation fails.
- Prevent settings and add-plant flows from starting identification without a valid model.
- Disclose the one network operation while keeping photos and inference local.

**Non-Goals:**

- No local model-file picker, archive import, automatic updates, background downloads, login, or alternate model source.
- No model-weight bundling or exporter requirement in the APK build.
- No claim that HTTPS, contract validation, or a content fingerprint proves model publisher authenticity.

## Decisions

### 1. Download one consistent repository snapshot

On explicit Download model action, resolve the official Hugging Face repository's current revision once, then fetch all four required files from that same revision over HTTPS. Do not mix files resolved from separate repository revisions. Expose progress and cancellation; do not download on startup or update an installed package automatically.

Alternative: download each file from a mutable branch independently. That is simpler, but an upstream update during transfer could combine mismatched graph, external data, metadata, or labels.

### 2. Reuse staged validation and atomic activation

Stream each response into the existing app-private staging area under its canonical filename. Enforce the existing package-size and JSON limits, then run metadata, label, and ONNX contract validation before activation. Compute the package fingerprint from the downloaded contents.

Activate only after all four files validate and an ONNX session can be created. On network error, cancellation, validation failure, or interruption, clean uncommitted staging state and keep the previous active pointer and package. Reuse existing replacement/session coordination.

Alternative: activate files as each response completes. That risks exposing partial or mismatched installations and is rejected.

### 3. Gate enablement and add-plant identification

Settings permits enabling identification only when a valid package exists. If absent, keep the setting off and show Download model. A successful download does not enable identification automatically.

Before add-plant camera or inference starts, check both the persisted setting and active package. If the package is missing, show Download model and manual entry while preserving form state. Removing a model does not rewrite the setting; classifier and UI gates still prevent identification without a valid package.

### 4. Keep model transfer separate from private user data

The app contacts Hugging Face only after the user requests model download. Do not include photos, plant records, or settings in download requests. Keep image preprocessing and inference on-device. Update onboarding privacy text to disclose the optional model transfer and avoid claiming that no external endpoint is contacted.

### 5. Retain installed packages and metadata behavior

Existing valid user-installed packages remain usable without downloading again. Keep source-revision handling and deterministic fingerprints when repository metadata omits a source revision. Do not treat the fingerprint as authenticity verification.

## Risks / Trade-offs

- **Large download and temporary storage needs** → show progress, allow cancellation, enforce the existing 1 GiB package limit, and preserve the old package until activation commits.
- **Network failure or upstream repository change** → resolve one revision per package and preserve the active installation on every failed attempt.
- **Direct download does not prove publisher authenticity** → use the official HTTPS repository, validate the ONNX contract, and describe fingerprints only as content identifiers.
- **No model after removal while setting remains enabled** → leave the preference unchanged, but gate the Settings UI, camera, and inference on installed-package status.

## Migration Plan

1. Keep existing valid app-private model packages and their active pointer; no user needs to download again.
2. Replace browser/manual-import actions with explicit in-app download actions in Model Information, onboarding, Settings, and missing-model flows.
3. Keep the existing validator and atomic store as the only path from downloaded bytes to an active package.
4. Remove the model file-picker flow and update privacy copy and documentation.
5. Rollback by reverting the app change. Existing installed packages remain on-device and are not deleted.
