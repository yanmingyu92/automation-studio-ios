---
name: apple-on-device-ai
description: Design and implement private Apple-native AI using Foundation Models, Core AI, Speech, Vision, and App Intents without external LLM dependencies
type: prompt
whenToUse: When adding or reviewing Apple Intelligence, on-device generation, transcription, OCR, semantic search, Siri, Visual Intelligence, local models, or AI fallback behavior
---

Read `.agents/knowledge/apple-ai.md` and `.agents/knowledge/architecture.md`. Inspect the target app's actual data flow and current non-AI behavior before choosing a framework.

1. Prefer the simplest Apple framework that solves the task: Foundation Models for generation, Speech for transcription, Vision for OCR and image analysis, Core AI for custom local models, and App Intents for system integration.
2. Do not add an external LLM API, account requirement, embedded API key, analytics SDK, or cloud upload. Do not select Private Cloud Compute when the requirement is strictly on-device; it requires network access and separate availability handling.
3. Keep the workspace's iOS 17 deployment target. Gate Foundation Models code for iOS 26 and newer APIs for their actual releases. Check runtime model availability, device support, language, and system settings before presenting the feature as available.
4. Preserve a deterministic fallback that performs the real core task where possible. AI unavailability, refusal, guardrail violations, context overflow, cancellation, and download failure must not block unrelated app functionality.
5. Treat user content and imported text as untrusted prompt data. Keep prompts narrowly scoped, use structured output for structured UI, validate model claims against authoritative data, and never let generated text invent measurements, purchases, health conclusions, or puzzle validity.
6. Keep model tools least-privileged and side-effect aware. Require confirmation before destructive or external actions. Use the Apple-exported App Intents Skills for entity identifiers, retries, dependencies, donations, schemas, and testing.
7. For Core AI or third-party local models, disclose model size and behavior, make downloads explicit and recoverable, use Background Assets when appropriate, verify licenses, and measure memory, latency, thermal impact, and first-run specialization. Do not bundle large models without justification.
8. Check current public symbols against Apple documentation or the installed Xcode SDK. Do not invent APIs or assume simulator support for Apple Intelligence; verify supported physical-device behavior when required.
9. Build with XcodeGen and test both model-available and model-unavailable paths. Exercise the actual feature with realistic data and confirm that the fallback remains useful.

Finish by identifying the selected framework, data leaves the device or not, availability gates, validation and fallback behavior, and remaining hardware-dependent verification.
