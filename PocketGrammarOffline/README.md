# Pocket Grammar · Offline MLX and Apple Foundation Models

Choose Apple Foundation Models, Gemma 3 1B via MLX, or Both in Coach. Gemma can run independently of Apple Intelligence on a supported physical iPhone. It loads Gemma directly from the signed app bundle. iOS manages Apple's system model separately.

**Run the setup before opening Xcode.** This directory includes the iOS app and three cached Swift source archives. It still needs the transitive Swift dependencies, MLX C and C++ sources, and seven Gemma files. The Mac that prepares it needs network access once. A completed folder can then be copied to an offline Mac.

## 1. Prepare the folder once

Use a Mac with Python 3.9 or later, curl and a full installation of Xcode with Swift 6.2, such as Xcode 26.3. Allow several GB for sources, the model, and Xcode build products. From the root of your GrammarAgent checkout, run the following commands in Terminal.

~~~sh
cd PocketGrammarOffline
python3 Tools/prepare.py --fetch
python3 Tools/prepare.py --check
~~~

Wait for **Local inputs verified**. The first command downloads missing materials, verifies them, and prepares local paths. The second command checks the folder without downloading anything. Both commands return a nonzero exit code if either part is incomplete. The check does not compile the app.

If GitHub or Hugging Face is blocked on your development Mac, prepare the folder on another connected Mac and copy the complete folder back. Keep the files in `Vendor/` and `Models/Gemma/`. The temporary `.cache/` directory can be left behind. Run `python3 Tools/prepare.py --check` again after the transfer. A USB drive or AirDrop works without Git LFS.

### When you already have a Gemma download

Use the [exact model snapshot](https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit/tree/15fed4eafb456c6fcb2a1165f19ac609670ed14b). The directory must directly contain the seven files listed in `Tools/gemma.json`. Replace the example path below. The model import uses local files only.

~~~sh
python3 Tools/prepare.py --fetch --only model --model-dir "$HOME/Downloads/my-gemma-snapshot"
python3 Tools/prepare.py --fetch --only packages
python3 Tools/prepare.py --check
~~~

### When a connection fails

- Rerun `--fetch` after connectivity returns. Completed downloads are cached. The weights download attempts to resume if the server supports byte ranges.
- If curl reports a proxy connection error, check the proxy settings in your Terminal session. Test access to [GitHub archives](https://codeload.github.com/apple/swift-numerics/tar.gz/1.0.2) and the [model config](https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit/resolve/15fed4eafb456c6fcb2a1165f19ac609670ed14b/config.json) from the setup Mac.
- If a GitHub archive repeatedly fails, use the URL printed by the script and place the downloaded tarball in `.cache/archives/` under the corresponding `name-version.tar.gz` or `name-commit.tar.gz` filename. For example, the first missing package is `swift-numerics-1.0.2.tar.gz`. Rerun `--fetch`.
- Setup preserves existing files in `Models/Gemma` and checks an existing `Vendor` folder. If the check finds damage, back up the affected file or move the generated Vendor directory aside before retrying. A Git LFS pointer needs `git lfs pull` in its repository.

## 2. Build for the iPhone

1. In **Xcode → Settings → Components**, install **Metal Toolchain** if missing. The setup script does not install Xcode components. Use Xcode with device support for your iOS version.
2. Open `PocketGrammar.xcodeproj`. Choose the **PocketGrammar** scheme. The standalone `Package.swift` is for StudyCore tests only.
3. In the **PocketGrammar** app target under **Signing & Capabilities**, choose your team and a unique bundle ID. This copy uses a separate development bundle ID to keep it independent of the original app. Select a team on **PocketGrammarTests** too if running device tests.
4. Select your paired physical iPhone, unlock it and press **Command–R**. If Xcode prompts about a tokenizer macro, review the vendored MLX code before enabling it.
5. In **Coach**, choose **Gemma** and send a sentence. The first request verifies the weights and loads the model. Try again after relaunching in airplane mode. **Release from memory** leaves the bundled model intact. To change the weights, rebuild the app.

Apple still requires an available system model. In Both mode the coaches run in sequence. A failure from one coach leaves the other reply visible. The simulator can exercise the course and UI. Gemma inference is disabled there.

## 3. Optional Git storage

You can use the completed folder locally without Git. For GitHub, the [weights alone are about 733 MB](https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit/blob/main/model.safetensors). GitHub [blocks ordinary files larger than 100 MiB](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github). Install [Git LFS](https://docs.github.com/en/repositories/working-with-files/managing-large-files/installing-git-large-file-storage) before staging the weights. With Homebrew, run `brew install git-lfs` if needed.

Run these optional commands from `PocketGrammarOffline/` in a checkout where you intend to store the model. The weights already have a Git LFS rule in `.gitattributes`.

~~~sh
python3 Tools/prepare.py --check
git rev-parse --show-toplevel
git lfs install --local
git add .gitattributes .gitignore README.md Package.swift PocketGrammar.xcodeproj App Sources Tests Tools Seed Vendor Models/Gemma
git lfs ls-files
git status --short
~~~

Confirm that `Models/Gemma/model.safetensors` appears in `git lfs ls-files`, all intended source files are present, and no unrelated or personal files are staged. Then you can commit locally.

~~~sh
git commit -m "Use local Swift packages and bundle the verified Gemma model"
~~~

A Git LFS checkout needs the actual model object once. If you need the project on a disconnected machine, transfer the verified folder with its full weight file. A clone containing only the pointer cannot run Gemma.

**Before sharing the model or a bundled app**, review the [Gemma Terms of Use](https://gemma.ai/resources/terms/) including sections 3.1 and 3.2 and the licenses in the source archives. The included `Models/Gemma/Notice` supplies the model notice. Distribution to others also requires the agreement, enforceable use restrictions and appropriate notices for changes. This project does not supply an end-user license agreement. No publication or Git push is part of setup.

## Implementation and verification

- `Seed/` contains mlx-swift 0.31.4, mlx-swift-lm 3.31.4 and swift-transformers 1.3.0 from the original project's pins. `Tools/seeds.json` records their commits and SHA-256 values. The original licenses are included in the source archives.
- `Tools/prepare.py` fetches GitHub source archives over HTTP/1.1, reads dependencies with `swift package dump-package`, and sets effective dependencies to [local package paths](https://docs.swift.org/main/documentation/packagedescription/package/dependency/package%28path%3A%29/). It uses the standard Hugging Face manifests without the optional Xet transport. It also fills the two MLX submodule directories from the pinned commits. The generated `Vendor/sources.json` records versions, archive hashes and local source checksums. Review new third-party code before building or redistributing it.
- `Models/Gemma` is a folder resource. The app reads it without an in-app model download. Setup checks JSON format and the pinned SHA-256 for `model.safetensors`. The app checks that hash again before first inference.
- Run `swift test` to test the study logic without MLX, or **Command–U** in Xcode after setup for the app tests. Verify a full build and real-device inference separately. The project was tested with the cached direct packages, a simulator source type-check, study tests and checks for missing and corrupt model data. Live dependency resolution, device linking and inference remain unverified.
