# Workspace architecture

## Shared baseline

The repository contains four independent native applications. Each app owns only `Apps/<AppName>` and must remain buildable without an account or backend. Use Swift 6, SwiftUI, async/await, SwiftData where persistence is needed, and StoreKit 2 for real products. The deployment target remains iOS 17 even when newer optional capabilities are added.

Use each app's `project.yml` as the source of truth and generate the Xcode project with the repository's XcodeGen binary. Do not hand-maintain generated project files. Match existing service, model, view, and resource conventions. Do not introduce shared packages, test targets, dependencies, or architectural frameworks merely for consistency across apps.

Core product rules:

- Preserve offline and empty-state usability, cancellation, recovery, export, purchase restoration, Dynamic Type, and VoiceOver.
- Keep health, microphone, photo, document, and server data private by default. No third-party analytics or advertising SDKs.
- External connections and model downloads must be explicit and recoverable. Secrets come from user input or Keychain, never source control.
- Purchases remain unavailable until real App Store Connect products exist.
- Use original code, names, layouts, and assets. Check licenses before reuse and never copy GPL/AGPL application code into closed-source products.

## App-specific boundaries

### FieldReport

Purpose: offline field-inspection voice reports.

Current stack includes SwiftData, local WhisperKit transcription through `argmaxinc/argmax-oss-swift` pinned in `project.yml`, manual notes, and PDF export. Preserve manual reporting and export when transcription or a model is unavailable. Do not replace working WhisperKit behavior merely because a newer API exists; compare accuracy, language coverage, latency, model size, and migration cost first.

Good intelligence additions are structured finding extraction, report summaries, and App Intents for creating or locating inspections. Treat recordings and transcripts as sensitive. Generated findings must be reviewable and must not become authoritative inspection facts without user confirmation.

### BarbellLedger

Purpose: private strength-training log with FitNotes CSV migration and an AI Training Brief.

The existing Training Brief uses Foundation Models with a computed fallback, deterministic targets, prompt-data sanitation, and narrative validation. Preserve that separation: SwiftData and deterministic code own measurements, trends, progression, and targets; the model may only narrate validated facts. Do not infer recovery, injuries, health, nutrition, or outcomes. The computed brief must remain useful when Apple Intelligence is unavailable.

### DocKeeper

Purpose: local document and warranty manager with optional Paperless-ngx sync.

Current stack includes SwiftData, Vision, VisionKit, PDFKit, PhotosUI, and portable export. Good intelligence additions are OCR-assisted field extraction, warranty summaries, semantic document search, and App Entities for document lookup. OCR output and model extraction require confidence/error handling and user correction. Dates and warranty status should be computed from stored fields, not generated. Paperless credentials and synchronization remain optional and explicit.

### Lanternfold

Purpose: ad-free daily logic puzzle game with deterministic on-device puzzle generation and a one-time unlock.

The generator and solver own puzzle validity, difficulty, and win detection. AI may explain rules or provide optional hints, but must not be the sole generator or authority for puzzle solvability. Validate every generated puzzle deterministically. The game must remain playable offline and without Apple Intelligence.

## Dependency and API decisions

Prefer installed Apple frameworks and existing dependencies. Before adding a package, verify its canonical repository, recent release and commit activity, iOS 17 compatibility, Swift 6 behavior, privacy, license, binary size, and maintenance risk. Pin dependency versions using the existing project convention.

Use `#available` and runtime capability checks for optional newer frameworks. Keep new types and implementations isolated so older OS builds continue to compile and run. Do not use private or underscore-prefixed APIs. Confirm current public API signatures against installed SDK documentation or Apple's official documentation.
