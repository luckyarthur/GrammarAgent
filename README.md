# Pocket Grammar

An iPhone app for practicing English grammar with two on-device coaches. The course and review queue work immediately. The writing coach uses Apple’s system language model, Gemma 3 1B through MLX Swift, or both in sequence.

## Run the app

1. Unzip the folder and open **PocketGrammar.xcodeproj** in Xcode. The standalone Package.swift only builds the study core and its tests.
2. Let Xcode resolve the Swift packages. The project targets iOS 26.0 and Swift 6. The dependency versions were chosen with Xcode 26.3 in mind. Use an Xcode release that supports your iPhone’s iOS version. The first build needs internet access and can take several minutes.
3. Select the **PocketGrammar** app target. Under **Signing & Capabilities**, choose your development team and give the app a unique bundle identifier. For device tests, also set the team on **PocketGrammarTests**.
4. Choose the **PocketGrammar** scheme and your physical iPhone, then press **Command–R**. If Xcode asks about a package macro, review the MLX package and its tokenizer macro before enabling it. If Xcode reports a missing Metal toolchain, install that component from Xcode settings.
5. Open **Study** and try the first lesson. The built-in questions and review flow can also be explored in a simulator. This project disables Gemma in the simulator.

## Try the two models

- **Apple** uses SystemLanguageModel.default. On iOS 26 this needs a compatible iPhone with Apple Intelligence enabled, a supported language and region, and the system model downloaded. Check the status in the sliders menu on Study. If it is still preparing, wait and tap **Refresh status**.
- **Gemma** does not need Apple Intelligence. In **Coach → Model settings**, tap **Download · 772 MB** and confirm. Use Wi-Fi, keep the app in the foreground and leave enough disk space and RAM for inference. Download size is approximate. The installer fetches the weights and JSON files from a pinned Hugging Face revision and verifies the weights before installation. Cancelled downloads restart from the beginning.
- **Both** sends the same task to Apple and then Gemma. Successful replies appear separately. An unavailable provider shows an error without discarding a successful reply from the other. Times include any model loading for that request.

In **Coach**, choose **Try an example**, then **Check my sentence**. A reasonable edit for “I have sent the new build yesterday” is “I sent the new build yesterday.” The finished time points to the simple past. Model wording and accuracy can vary.

## Study flow

- **Study** has 12 short lessons from A1 to B2. Each has an example, three multiple-choice questions and two typed questions. Tap a speaker to hear a sentence with the system voice.
- **Check answer** scores against the bundled key and saves the attempt immediately. Text entry accepts case differences, repeated spaces, straight or curly apostrophes, common sentence-ending punctuation and listed alternatives. A course entry counts as tried after one attempt.
- **Ask the coach** sends the attempted answer, accepted solution and explanation to the selected on-device coach. Generated text never affects the score. A new session isolates each task.
- **Review** keeps mistakes until a correct retry. Bookmarks stay until you remove them. Daily activity counts attempts, including retries. The weekly display fills at five attempts per day. Resetting study history requires confirmation.

## Source map

| Path | Responsibility |
| --- | --- |
| App/PocketGrammarApp.swift | Tabs, shared state, background and memory events |
| App/Study | Course, lesson, practice, review and progress storage |
| App/Coach | Writing and exercise feedback, model setup, cancellation and comparison |
| App/Models/AppleTutor.swift | Apple Foundation Models with guided Swift output |
| App/Models/GemmaTutor.swift | Local MLX loading, weight reuse and per-request chat sessions |
| App/Models/GemmaFiles.swift | Model installation, integrity checks and deletion |
| Sources/StudyCore | Course JSON, scoring, prompts and response handling |
| Tests | Swift Testing suites for the core and app-specific behavior |

## Toolchain and model

The Xcode project pins [mlx-swift-lm 3.31.4](https://github.com/ml-explore/mlx-swift-lm/releases/tag/3.31.4), [mlx-swift 0.31.4](https://github.com/ml-explore/mlx-swift/releases/tag/0.31.4) and [swift-transformers 1.3.0](https://github.com/huggingface/swift-transformers/releases/tag/1.3.0). MLXHuggingFace provides the tokenizer adapter. Model files are installed separately so that a cold start after installation can use the local directory.

- [Pinned Gemma repository](https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit/tree/15fed4eafb456c6fcb2a1165f19ac609670ed14b)
- [Gemma terms](https://ai.google.dev/gemma/terms)
- [Apple on-device model documentation](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)

The archive contains source and study content. It includes no model weights, developer credentials, third-party binaries or signed application. Review the model terms and package licenses before distribution.

## Storage and privacy

The app’s network requests fetch the model files. It has no hosted inference endpoint, account or analytics. Study totals, completion by exercise, daily counts, bookmarks and the coach choice are stored in UserDefaults. Drafts and generated notes are held in memory. iOS manages the Apple model. The app keeps downloaded Gemma files in Application Support, excluded from backup. **Release from memory** drops the MLX container and clears its unused cache. **Remove downloaded model** also deletes the local model files.

## Verify on a Mac

Press **Command–U** with the PocketGrammar scheme selected for the full test target. To run just the seven core tests without resolving any MLX dependencies, open Terminal in the unzipped PocketGrammar directory and run `swift test` with a Swift 6 toolchain.

| Device check | Expected result |
| --- | --- |
| Miss a question and end practice, then reopen the app | Review contains the missed question and Study resumes with unattempted items. |
| Bookmark a missed question and retry correctly | It leaves Missed and remains in Saved. |
| Tap Both with only one installed model | The available coach replies and the other reports its setup status. |
| Cancel a model download | A partial installation is never offered as ready. |
| Download Gemma, run one edit, release memory and enable airplane mode | A new edit reloads from the local folder. Test again after relaunch. |
| Run Both with both models ready | Two separate replies appear. Check the labels and elapsed times. |
| Stop a generation and retry | Another request can start after cleanup. No partial text is scored. |
| Remove the Gemma download | The Apple coach and course remain available subject to normal system availability. |

The source was prepared on Linux. Swift syntax, project references, assets and course data were checked there. Xcode compilation, package resolution, Swift test execution, audio, layout and real-device inference still need Mac and iPhone validation.
