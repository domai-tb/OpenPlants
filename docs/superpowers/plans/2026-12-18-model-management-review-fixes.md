# Model Management Review Fixes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix three confirmed review findings in model validation, session initialization, and Model Information layout.

**Architecture:** Reject oversized JSON files before reading them, share in-progress ONNX session creation across concurrent requests, and give long Model Information values a width-safe layout.

**Tech Stack:** Flutter, Dart, `flutter_test`, `flutter_onnxruntime`.

**Spec:** `openspec/specs/plant-model-management/spec.md`

## Global Constraints

- Import the four model files as one package and preserve the active installation on failure.
- Keep inference local and do not bundle ONNX model weights in the app.
- Do not change identification settings during import, replacement, or removal.
- Do not run the full test suite; run only tests covering changed files.

## Review Focus

- Metadata larger than 64 KiB must fail before JSON decoding during import and when reading an existing installation.
- Labels larger than 2 MiB must fail before JSON decoding during import and when loading an existing installation.
- Concurrent first session requests must create and retain one session; test concurrent loading and disposal.
- A 64-character fingerprint must display without overflow at 320 logical pixels; test a narrow viewport.

---

### Task 1: Bound model JSON reads

**Files:**
- Modify: `lib/pages/plant_identification/classifier/plant_model_validator.dart`
- Test: `test/plant_model_validator_test.dart`

**Interfaces:**
- Consumes: `PlantModelValidator.validate(Directory)`
- Produces: Oversized metadata and label files fail with a `FormatException` naming the file.

- [x] Write `rejects oversized metadata before decoding` and `rejects oversized labels before decoding` tests.
- [x] Run `fvm flutter test --dart-define=platform=vm test/plant_model_validator_test.dart` and confirm both fail for the missing size guard.
- [x] Reject `onnx_export_info.json` above 64 KiB and `labels.json` above 2 MiB before reading either file.
- [x] Rerun the same test file and confirm all tests pass.

### Task 2: Share first ONNX session creation

**Files:**
- Modify: `lib/pages/plant_identification/classifier/plant_classifier.dart`
- Test: `test/plant_classifier_test.dart`

**Interfaces:**
- Consumes: `PlantClassifier.session`
- Produces: Concurrent first requests await the same session creation.

- [x] Write `concurrent first requests create and close one session`.
- [x] Run `fvm flutter test --dart-define=platform=vm test/plant_classifier_test.dart` and confirm the new test exposes duplicate session creation.
- [x] Share the in-progress session-creation future and clear it after success or failure.
- [x] Rerun the same test file and confirm all tests pass.

### Task 3: Prevent narrow-screen fingerprint overflow

**Files:**
- Modify: `lib/pages/model_info/model_info_page.dart`
- Create: `test/model_info_page_test.dart`

**Interfaces:**
- Consumes: `ModelInfoPage` through `AppScope.services.modelInfo.getModelInfo()`
- Produces: The full fingerprint remains visible without layout overflow at 320 logical pixels.

- [x] Write `wraps package fingerprint without overflow at narrow widths`.
- [x] Run `fvm flutter test --dart-define=platform=vm test/model_info_page_test.dart` and confirm the current layout overflows.
- [x] Reflow `_InfoTile` label and value vertically, allowing long values to wrap.
- [x] Rerun the same test file and confirm it passes without layout exceptions.

### Task 4: Bound Model Information metadata reads

**Files:**
- Modify: `lib/pages/plant_identification/classifier/plant_model_validator.dart`
- Modify: `lib/pages/model_info/model_info_datasource.dart`
- Test: `test/plant_model_validator_test.dart`
- Test: `test/model_info_datasource_test.dart`

**Interfaces:**
- Consumes: `ModelInfoDatasource.loadModelMeta()`
- Produces: `static Future<dynamic> readJsonFile(File file, {required int maxBytes})`, `static const int maxMetadataBytes = 64 * 1024`, and `static const int maxLabelsBytes = 2 * 1024 * 1024`.

- [x] Write `rejects oversized metadata from an existing installation`.
- [x] Run `fvm flutter test --dart-define=platform=vm test/model_info_datasource_test.dart` and confirm the new test fails.
- [x] Add the shared bounded JSON reader and route validator and Model Information metadata reads through it.
- [x] Rerun `fvm flutter test --dart-define=platform=vm test/plant_model_validator_test.dart test/model_info_datasource_test.dart` and confirm all tests pass.

### Task 5: Bound active label reads

**Files:**
- Modify: `lib/pages/plant_identification/classifier/labels_loader.dart`
- Test: `test/labels_loader_test.dart`

**Interfaces:**
- Consumes: `PlantModelValidator.readJsonFile(File, {required int maxBytes})` from Task 4
- Produces: Existing installations with oversized labels fail before JSON decoding.

- [x] Write `rejects oversized labels from an existing installation`.
- [x] Run `fvm flutter test --dart-define=platform=vm test/labels_loader_test.dart` and confirm the new test fails.
- [x] Route label decoding through the shared size-limited model JSON reader.
- [x] Rerun the same test file and confirm all tests pass.
