# Pocket Grammar · Apple model check

This version uses Apple’s Foundation Models framework for the grammar coach. It needs no external Swift packages, app-managed model files or API keys. Study and Review use the built-in lesson data and answer key, even when the system model is unavailable.

## Run on iPhone

1. Open **PocketGrammarApple.xcodeproj** using Xcode 26.3 or a compatible newer release. If Xcode asks you to choose a team, select the **PocketGrammar** target, open **Signing & Capabilities** and select your existing team. For a new installation, choose a bundle ID your team can sign. For an update, keep the same team and bundle ID to retain progress.
2. Connect and unlock the iPhone. Choose **PocketGrammarApple** and your physical phone, then press **Command–R**.
3. Tap **Coach → ⓘ → Refresh status**. The updated screen shows **System result** and **Last checked**. The app also refreshes when it becomes active and observes model availability changes.

## Check direct Apple model access

| System result | What to do |
| --- | --- |
| available | Tap **Run model test**. The app asks the on-device model to correct a fixed sample sentence. A reply verifies real generation. Return to **Coach** to check your own sentence. |
| deviceNotEligible | iOS is withholding direct access. Check device and Siri language, free space, and regional availability. iOS does not identify the precise cause. Siri and the Qwen extension can work separately. |
| modelNotReady | Keep the iPhone on Wi-Fi and power while system assets are prepared, then refresh. |
| appleIntelligenceNotEnabled | Check Apple Intelligence & Siri in Settings. |

For a mainland China iPhone on iOS 27.3, [Apple’s China setup guide](https://support.apple.com/zh-cn/127035) lists 7 GB of storage and English or Simplified Chinese. Keep device and Siri language matched. See [Apple’s model availability guide](https://developer.apple.com/documentation/foundationmodels/detecting-available-apple-foundation-models) for the runtime checks.

## Proofread while the model is unavailable

When iOS reports support for Writing Tools, **Coach → Try an example → Open Writing Tools** opens a separate editor. Choose **Proofread (校对)** from the system menu. If the menu does not open automatically, tap the selected sentence and choose **Writing Tools (写作工具)**. Review the edits and tap **Use text**, or choose **Cancel** to keep the original. The iOS support flag does not guarantee that the feature is enabled.

This editor does not create a Foundation Models reply or a grammar explanation. The system controls its own tools and any extensions you choose to use. Pocket Grammar never sends text to a third-party endpoint. When direct model access returns, **Check my sentence** uses the original on-device tutor.

## Verification

Run **swift test** for the lesson, prompt, progress and availability decision tests. Use **Command–U** in Xcode for the iOS tests, including reason mapping and refresh transitions. To verify on-device inference use **Run model test**. Tests based on simulated status values cannot verify the iPhone’s eligibility.
