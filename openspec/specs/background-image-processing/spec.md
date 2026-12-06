# background-image-processing Specification

## Purpose

Keep the interface responsive while the app decodes, transforms, encodes, and analyses camera and gallery images entirely on the device.

## Requirements

### Requirement: Heavy image work runs off the UI isolate

The system SHALL perform image decoding, EXIF orientation baking, resizing, JPEG encoding, and per-frame brightness computation on a background isolate. Work on the UI isolate SHALL be limited to reading the source bytes, handing them to the background task, and receiving the result. Errors and results SHALL be identical to the same operation performed without the background isolate.

#### Scenario: Plant identification keeps the interface responsive

- **WHEN** the user starts plant identification and preprocessing and inference take several seconds
- **THEN** the interface continues to render and respond to input until the result or error arrives

#### Scenario: Photo timeline save keeps the interface responsive

- **WHEN** the user saves a large photo to a plant's growth timeline
- **THEN** the saving indicator keeps animating and navigation remains responsive until the photo is stored

#### Scenario: Live light estimation skips work instead of blocking

- **WHEN** camera frames arrive faster than brightness computation completes
- **THEN** the system drops frames rather than blocking the interface, and the displayed light level remains the most recent completed estimate

#### Scenario: Background processing preserves failures

- **WHEN** image decoding or encoding fails on the background isolate
- **THEN** the same failure is reported to the caller as when the operation ran on the UI isolate, and the user sees the existing error state

#### Scenario: Background processing preserves results

- **WHEN** the same image bytes are processed on the background isolate and on the UI isolate
- **THEN** the resulting tensor, encoded bytes, or brightness value is identical
