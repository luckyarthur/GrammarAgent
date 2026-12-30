# PocketGrammar Offline for iPhone

Download the complete [GrammarAgent ZIP](https://github.com/luckyarthur/GrammarAgent/archive/refs/heads/main.zip), extract it, and open **PocketGrammarOffline/PocketGrammar.xcodeproj**. Keep the folder together. A regular Git clone also works.

This folder contains the SwiftUI app, the Apple Foundation Models coach, Gemma 3 1B in 4-bit MLX format, the tokenizer, all 12 local Swift packages, MLX native sources and compiled iPhone shaders. **No Git LFS, package fetch, model download, API key or setup script is needed.** Xcode may still need an internet connection for initial device support and code signing.

## Run on your iPhone

1. Use a Mac with Xcode 26.3 or a compatible newer Xcode, the iOS SDK and a physical iPhone running iOS 26 or later. Gemma needs a supported Metal device with enough available memory. Allow space for the checkout, Xcode build products and the model on your phone.
2. Open the Xcode project above. Select the **PocketGrammar** scheme. The separate Package.swift tests the study logic.
3. Under the **PocketGrammar** app target, open **Signing & Capabilities**. Select your own team, including a Personal Team if applicable, and leave automatic signing on. The default identifier uses the selected team. If Xcode reports an identifier conflict, enter a unique one. Select a team for PocketGrammarTests too if running tests on the phone.
4. Connect the unlocked iPhone with a data cable. Select it as the run destination, complete any pairing or Developer Mode prompts, and press **Command–R**. Xcode builds the local packages on the first run. If prompted, review the local MLXHuggingFaceMacros tokenizer macro before enabling it.
5. Open **Grammar MLX → Coach → Gemma → Try an example → Check my sentence**. The first request verifies the weights and loads the model. Try it again after relaunching in airplane mode to check offline operation.

## Choose a coach

- **Gemma** runs locally through MLX. It works independently of Apple Intelligence eligibility. Gemma inference is disabled in the simulator.
- **Apple** uses the on-device system model when iOS grants access. A deviceNotEligible result affects this option.
- **Both** runs the coaches in sequence and shows each result separately. Study and Review also work without either coach.

On first launch, the app selects Gemma if the Apple model is unavailable and the local files are present. Later launches respect your selection. **Coach → Model settings** shows local availability and license information.

## Offline build and troubleshooting

The Xcode phase **Assemble and verify Gemma** reads the numbered pieces in Models/Weights and the metadata in Models/Gemma. It restores the original weights and tokenizer directly into the app bundle and verifies all seven SHA-256 checksums. It never writes model files into the source checkout. The pinned version is recorded in Tools/gemma.json.

- For a missing part or checksum failure, extract a fresh copy of the complete ZIP. Run `python3 Tools/prepare.py --check` from this folder for an optional offline integrity check. This command only reads files.
- The iOS Metal library in Seed/Metal was built from the nine MLX shaders in mlx-swift 0.31.4 with Apple Metal 3.2. The local package skips duplicate compilation. If Xcode asks about the Metal Toolchain, try **Continue without Downloading**. If your Xcode version requires it, install it from **Xcode → Settings → Components**.
- Run `swift test` for study logic or **Command–U** for the app tests. A physical-device response is the end-to-end inference check.

## Model terms and third-party software

Use and redistribution of the Gemma files are subject to the [model license](Models/Gemma/License.md), [Gemma Terms of Use](Models/Gemma/Terms.md) including section 3.2, and [Prohibited Use Policy](Models/Gemma/Prohibited-Use.md). You must comply with the stated use restrictions and applicable law. Keep the [Notice](Models/Gemma/Notice) and the agreement with any redistribution. The model bytes are unchanged from the [MLX community snapshot](https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit/tree/15fed4eafb456c6fcb2a1165f19ac609670ed14b).

[Third-party software notices](Models/Gemma/ThirdPartyNotices.txt) and licenses are included. Vendor/sources.json records the dependency versions, local references and checksums. The manifests use local paths. The swift-crypto and swift-transformers library targets are included without their upstream test fixtures. The optional Xet transport is omitted from swift-huggingface 0.9.0. If updating MLX, rebuild its matching Metal library and update its checksum.

Never commit your personal signing settings, profiles or credentials. Signing.local.xcconfig is optional and excluded from Git.
