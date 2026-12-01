# Evaluated iOS engineering repositories

Use this list for discovery and targeted reference, not as an instruction to add dependencies. Stars are only a discovery signal and change over time. Before reuse, query the canonical repository for current release activity, maintenance, iOS 17 compatibility, Swift 6 behavior, license, privacy, and package size.

## Discovery and production examples

- [vsouza/awesome-ios](https://github.com/vsouza/awesome-ios): broad iOS ecosystem index.
- [dkhamsing/open-source-ios-apps](https://github.com/dkhamsing/open-source-ios-apps): open-source application index.
- [nalexn/clean-architecture-swiftui](https://github.com/nalexn/clean-architecture-swiftui): SwiftUI architecture, SwiftData, networking, dependency injection, and testing example.
- [Ranchero-Software/NetNewsWire](https://github.com/Ranchero-Software/NetNewsWire): mature local-data and Apple-platform application, MIT.
- [mozilla-mobile/firefox-ios](https://github.com/mozilla-mobile/firefox-ios): large production browser, MPL-2.0.
- [kickstarter/ios-oss](https://github.com/kickstarter/ios-oss): large application architecture and testing reference, Apache-2.0.
- [wikimedia/wikipedia-ios](https://github.com/wikimedia/wikipedia-ios): content, reading, and offline behavior, MIT.
- [signalapp/Signal-iOS](https://github.com/signalapp/Signal-iOS) and [Dimillian/IceCubesApp](https://github.com/Dimillian/IceCubesApp): useful references but AGPL-3.0; do not copy their code into closed-source products.

## General libraries

- [Alamofire/Alamofire](https://github.com/Alamofire/Alamofire): advanced networking when `URLSession` is insufficient.
- [onevcat/Kingfisher](https://github.com/onevcat/Kingfisher): image download and caching when native behavior is insufficient.
- [airbnb/lottie-ios](https://github.com/airbnb/lottie-ios): After Effects/Lottie animation playback.
- [ChartsOrg/Charts](https://github.com/ChartsOrg/Charts): advanced charts; prefer native Swift Charts for straightforward needs.
- [SnapKit/SnapKit](https://github.com/SnapKit/SnapKit): UIKit Auto Layout only; not needed for pure SwiftUI.
- [pointfreeco/swift-composable-architecture](https://github.com/pointfreeco/swift-composable-architecture): substantial architecture and testing system; adopt only for demonstrated complexity, not by default.
- [fastlane/fastlane](https://github.com/fastlane/fastlane): build and release automation when existing scripts are insufficient.

## UI and interaction

- [SwiftUIX/SwiftUIX](https://github.com/SwiftUIX/SwiftUIX): broad SwiftUI supplements; evaluate individual needs and API stability.
- [siteline/swiftui-introspect](https://github.com/siteline/swiftui-introspect): access underlying UIKit/AppKit controls when necessary; OS-version sensitive.
- [Juanpe/SkeletonView](https://github.com/Juanpe/SkeletonView): skeleton loading UI.
- [exyte/PopupView](https://github.com/exyte/PopupView): SwiftUI toasts and popups.
- [exyte/Chat](https://github.com/exyte/Chat): customizable SwiftUI chat UI.
- [rechsteiner/Parchment](https://github.com/rechsteiner/Parchment): paged content with customizable menus.
- [amosgyamfi/open-swiftui-animations](https://github.com/amosgyamfi/open-swiftui-animations): animation techniques and reference implementations.

## Apple AI and local inference

The authoritative current choices and official repositories are documented in `apple-ai.md`. Important links include:

- [apple/coreai-models](https://github.com/apple/coreai-models)
- [apple/foundation-models-utilities](https://github.com/apple/foundation-models-utilities)
- [apple/coremltools](https://github.com/apple/coremltools)
- [ml-explore/mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm)
- [huggingface/swift-transformers](https://github.com/huggingface/swift-transformers): tokenization and model utilities, not a complete product-level inference solution by itself.
- [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp): custom local inference with additional bridging and lifecycle cost.
- [argmaxinc/argmax-oss-swift](https://github.com/argmaxinc/argmax-oss-swift): existing FieldReport speech dependency.
- [FluidInference/FluidAudio](https://github.com/FluidInference/FluidAudio): broader local speech capabilities.

Do not treat a repository's demo UI, generated claims, benchmark, or popularity as evidence that it fits these apps. Verify the actual package and the product scenario end to end.
