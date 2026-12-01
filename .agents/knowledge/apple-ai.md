# Apple-native AI guide

Use this guide to build intelligence without an external LLM service. Apple frameworks still expose native Swift APIs; “no external LLM API” means no third-party or self-hosted network model is required.

## Framework selection

### Foundation Models

Start here for summarization, classification, extraction, rewriting, short question answering, structured output, and lightweight tool use. The framework provides access to Apple's on-device model through `LanguageModelSession`, with streaming, guided generation, and tool calling.

- Introduced for app use in iOS 26; supported hardware, Apple Intelligence settings, language, and runtime availability are required.
- Runs on-device and can work offline when available. No API key, app-hosted model download, or third-party request billing is needed.
- Keep the iOS 17 deployment target and gate the implementation with the correct availability annotations and runtime checks.
- iOS 27 adds improved reasoning and tool calling, image input, context inspection, system OCR/barcode/Spotlight tools, Dynamic Profiles, and Evaluations. Verify each API's individual availability rather than assuming all features belong to iOS 26.
- Keep model output separate from authoritative data. Validate structured results, handle refusal/guardrail/context errors, support cancellation, and preserve a deterministic fallback.

Official references:

- [Foundation Models documentation](https://developer.apple.com/documentation/foundationmodels)
- [Meet the Foundation Models framework](https://developer.apple.com/videos/play/wwdc2025/286/)
- [What's new in Foundation Models](https://developer.apple.com/videos/play/wwdc2026/241/)
- [apple/foundation-models-utilities](https://github.com/apple/foundation-models-utilities): official experimental utilities for context management, skills, and chat integration. Evaluate experimental APIs before shipping them.

### Private Cloud Compute

This is an Apple-hosted model route, not an on-device route. It supports more complex reasoning and a larger context but needs network access and has eligibility, availability, and per-user quota considerations. Do not use it for a strict offline or data-never-leaves-device requirement. Do not add it silently as a fallback for an on-device feature.

Official reference: [Build with the Apple Foundation Model on Private Cloud Compute](https://developer.apple.com/videos/play/wwdc2026/319/).

### Core AI

Use Core AI when the product needs a specific open-source or custom local model rather than Apple's system model. It supports deployment across Apple silicon with Swift runtime APIs and Python conversion/optimization tools.

- Core AI and its app-facing model deployment workflow are SDK 27 capabilities.
- [apple/coreai-models](https://github.com/apple/coreai-models) provides official model export recipes and Swift runtime utilities, including language and segmentation integrations.
- [apple/coreai-optimization](https://github.com/apple/coreai-optimization) provides model compression and optimization tooling.
- Use explicit, recoverable downloads and Background Assets for large optional models. Consider ahead-of-time compilation and first-run specialization. Measure latency, memory, thermal behavior, and model quality on real target devices.
- Core AI language models can integrate with Foundation Models' `LanguageModelSession`; preserve structured-output and tool-calling validation regardless of backend.

Official references: [Meet Core AI](https://developer.apple.com/videos/play/wwdc2026/324/) and [Integrate on-device AI models using Core AI](https://developer.apple.com/videos/play/wwdc2026/326/).

### Core ML and MLX

Core ML remains appropriate for existing custom classification, vision, audio, and other models. Use [apple/coremltools](https://github.com/apple/coremltools) for conversion and validation. Core AI being newer does not require rewriting working Core ML features.

Use [ml-explore/mlx-swift](https://github.com/ml-explore/mlx-swift), [mlx-swift-examples](https://github.com/ml-explore/mlx-swift-examples), and [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) when an MLX-specific LLM/VLM is justified. Prefer Foundation Models or Core AI for the simplest native product path. `llama.cpp` is a powerful alternative but adds C++ bridging, lifecycle, memory, and distribution complexity.

### Speech and Vision

Use `SpeechAnalyzer` and `SpeechTranscriber` for new system transcription on iOS 26 and later. Existing WhisperKit support may still be necessary for older systems, chosen languages, or product-specific behavior; use availability-based routing rather than deleting the fallback.

Official reference: [Bring advanced speech-to-text to your app](https://developer.apple.com/videos/play/wwdc2025/277/).

Use Vision/VisionKit for OCR, barcodes, document scanning, and image analysis before sending extracted content to a generative model. Keep scanning and correction flows usable without generation.

Useful speech repositories when system APIs are insufficient:

- [argmaxinc/argmax-oss-swift](https://github.com/argmaxinc/argmax-oss-swift) for Apple silicon speech AI and WhisperKit.
- [FluidInference/FluidAudio](https://github.com/FluidInference/FluidAudio) for Core ML speech-to-text, text-to-speech, VAD, and diarization.
- [ggml-org/whisper.cpp](https://github.com/ggml-org/whisper.cpp) when a custom cross-platform Whisper backend is worth its integration cost.

### App Intents, Siri, Spotlight, and Visual Intelligence

App Intents is the system integration layer, not a general Siri chat API. Model app content with App Entities, expose atomic actions with App Intents, adopt applicable App Schemas, and use indexing and onscreen entity annotations where appropriate. Support semantic search, natural-language actions, content transfer, and cross-app workflows only with public APIs.

Use the project Skills `app-intents-specialist` and `app-intents-whats-new-27` for implementation. Preserve stable intent type names, entity IDs, enum raw values, and shortcut phrases after release. Intent execution can be retried; make work idempotent and request confirmation before destructive actions.

Official references:

- [Build intelligent Siri experiences with App Schemas](https://developer.apple.com/videos/play/wwdc2026/240/)
- [Best practices for Visual Intelligence integration](https://developer.apple.com/videos/play/wwdc2026/297/)

## Required product behavior

Every intelligence feature must define:

1. The authoritative input and output owner.
2. OS, device, language, settings, network, and model availability requirements.
3. Whether any data leaves the device. Default to no.
4. Loading, cancellation, refusal, safety, context-limit, quota, download, and failure behavior.
5. A genuinely useful non-AI fallback.
6. Validation of model output and protection against prompt injection from imported content.
7. Real-device verification for hardware-dependent features.
8. Evaluation with realistic representative data rather than fabricated quality claims.
