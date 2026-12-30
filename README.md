# GrammarAgent

Pocket Grammar is a SwiftUI app for practicing English grammar on iPhone. Study short lessons, review missed questions, and ask an on-device coach to correct a sentence or explain an answer. Study and Review work even when no model is available.

## Choose a project

| Project | [PocketGrammarApple](PocketGrammarApple/README.md) | [PocketGrammarOffline](PocketGrammarOffline/README.md) |
| --- | --- | --- |
| Choose this for | Apple Foundation Models and system Writing Tools | Local Gemma, Apple Foundation Models, or a comparison of both |
| When Apple’s model is unavailable | Writing Tools may still offer proofreading | Gemma can still generate corrections and explanations |
| Included model | Uses the iOS system model | Bundles Gemma 3 1B (4-bit) and MLX |
| Open in Xcode | `PocketGrammarApple/PocketGrammarApple.xcodeproj` | `PocketGrammarOffline/PocketGrammar.xcodeproj` |
| Xcode scheme | `PocketGrammarApple` | `PocketGrammar` |
| App on iPhone | **Pocket Grammar** | **Grammar MLX** |

If iOS reports `deviceNotEligible`, open **PocketGrammarOffline** and select **Gemma** in the Coach tab. Gemma runs independently of Apple Intelligence on a physical iPhone with Metal support and enough available memory. The simulator can run the lessons but cannot run Gemma.

## Download

[Download both projects as a ZIP](https://github.com/luckyarthur/GrammarAgent/archive/refs/heads/main.zip) (about 650 MiB). Extract it and keep each project folder intact. The offline folder includes the model, tokenizer, local Swift packages, and compiled iPhone shaders. Xcode assembles and verifies the model during the build. No separate model download, API key, or Git LFS setup is required.

<details>
<summary>Download only the Apple project with Git and skip the Gemma files</summary>

```sh
git clone --depth 1 --filter=blob:none --sparse https://github.com/luckyarthur/GrammarAgent.git
cd GrammarAgent
git sparse-checkout set PocketGrammarApple
```

</details>

## Run on your iPhone

Use a Mac with Xcode 26.3 or a compatible newer version and an iPhone running iOS 26 or later. Initial signing and device setup may need internet access.

1. Open the `.xcodeproj` listed above and select its scheme. The separate `Package.swift` is for testing the study logic.
2. Sign in under **Xcode → Settings → Apple Accounts**. A free Apple Account can use a [Personal Team](https://developer.apple.com/help/account/basics/about-your-developer-account) for testing on your own iPhone.
3. Select the blue project icon in Xcode’s navigator. Under **Targets**, choose **PocketGrammar → Signing & Capabilities**. Enable **Automatically manage signing** and select your team. If the bundle identifier is taken, enter a unique one. Keep personal signing details out of Git.
4. Connect your unlocked iPhone with a USB data cable. Complete pairing and trust prompts. If prompted, enable [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) under **Settings → Privacy & Security** on the iPhone, restart, and confirm.
5. Choose your iPhone as the run destination and press **⌘R**. For the offline build, if Xcode prompts for the Metal Toolchain, try **Continue without Downloading** first. See [offline build troubleshooting](PocketGrammarOffline/README.md#offline-build-and-troubleshooting) if the build stops.

## Verify the coach

**Gemma** — Open **Grammar MLX → Coach → Model settings**. Under **Gemma 3 · MLX**, look for **Included in this app**. Return to Coach and select **Gemma → Try an example → Check my sentence**. A generated reply confirms inference. Model settings should now show **Loaded in memory**. To test offline use, close the app, disable Wi-Fi and cellular data, then reopen it and check a new sentence.

**Apple** — Open **Pocket Grammar → Coach → ⓘ → Refresh status**. If the result is `available`, tap **Run model test** and look for a reply. For other results, see the [Apple model status guide](PocketGrammarApple/README.md#check-direct-apple-model-access).

Before redistributing the offline project, review the [Gemma terms and third-party licenses](PocketGrammarOffline/README.md#model-terms-and-third-party-software).
