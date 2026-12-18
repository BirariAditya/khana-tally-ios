# Khana Tally

An iPhone calorie diary with two Siri actions and an independent Windows preview. This is a local development build. Nothing is published to Apple.

## Try it on Windows

1. Double-click **Start Khana Tally.cmd** in this folder. It uses Node.js 22 or later and Windows PowerShell. There are no npm packages to install.
2. Press Enter to use the 28 listed foods offline, or paste an [OpenAI API key](https://platform.openai.com/api-keys) into the masked prompt on your PC. Keep it out of chat, Git and your phone. If OPENAI_API_KEY is already set, the launcher uses it. API usage can cost money.
3. Choose **N** for Windows alone. Choose **Y** only to connect the installed iPhone app on a trusted home network. Keep the helper running. The Windows app opens at [127.0.0.1:43126](http://127.0.0.1:43126/). Refresh any already-open tab after switching modes.
4. Try “Add an apple and two slices of bread.” Then ask “What is my calorie total for today?” Use the mic in a compatible browser, type, or use Windows + H in the input. Voice recognition can require network and browser permissions. The Windows mic uses browser speech services. Siri is available in the iPhone app.
5. Stop the helper with Ctrl+C in its window. To restart or change keys, close the running GPT helper first. For offline-only use you can also open preview.html directly, with a separate browser log.

Use the same browser and address each time. The browser keeps entries in local storage and the native app uses an on-device file. They do not sync. Erase local entries from the privacy panel at any time.

## iPhone

This app targets iOS 17 or later. For a Windows device test, open **Actions → iPhone device package → Run workflow** on your own GitHub copy. Download the **iPhone-unsigned** artifact after the job succeeds. Unzip the outer download once to get the IPA. This workflow builds for a physical iPhone and checks for the Siri metadata and offline food list. It does not sign or distribute the build.

An unsigned IPA needs Apple provisioning before it can run. A third-party Windows tool such as [Sideloadly](https://sideloadly.io/) can sign a personal build with an Apple account. Review the tool's requirements and account access before using it. Follow its Windows setup, connect the unlocked iPhone by USB, trust your own computer, select the device, then drag in the IPA and sign locally. A free account requires refreshing the app every seven days. Keep passwords and codes out of GitHub, shell commands and chat. Apple also offers [TestFlight](https://developer.apple.com/testflight/) for signed beta builds through the Apple Developer Program.

Open KhanaTally.xcodeproj with Xcode on a Mac, or generate it with XcodeGen from project.yml. Select the KhanaTally scheme and a simulator. To install on a real iPhone, select your Apple development team in Signing & Capabilities, choose an available bundle ID, select your paired iPhone and run. A simulator zip cannot be installed on an iPhone. [Apple device setup](https://developer.apple.com/documentation/xcode/running-your-app-in-simulator-or-on-a-device)

Open the app once. With Siri enabled, try the following in English.

- “Hey Siri, log food in Khana Tally.” When asked, say “Two rotis and a katori of dal.”
- “Hey Siri, what is my calorie total for today in Khana Tally?”

Siri can ask to unlock your phone or approve a shortcut. If a phrase is hard to recognise, look for **Log food** or **Today's calorie total** under Khana Tally in Shortcuts. A personal shortcut can supply dictated text to the Food parameter. Siri transcribes speech under your Apple settings. Some Hindi words and Devanagari input are supported, but Siri recognition depends on the device language.

Breakfast starts at 05:00, lunch at 12:00, snacks at 16:00, dinner at 19:00 and snacks resume at 23:00. The app uses the device's local clock when you submit the meal. No backdating. The total counts entries since local midnight. Earlier entries remain on the device until erased. Remove mistakes and repeat the corrected meal.

### Optional GPT pairing

Run the Windows launcher with a key, choose Y, and keep both devices on the same trusted Wi-Fi. On iPhone, open settings from the sliders button, paste the session code matching your Wi-Fi adapter, then tap **Connect and enable GPT**. Allow local network access. If the first request times out during permission setup, retry. A new helper session requires a new code. Disconnect first to replace it. Both clocks should be set automatically. Allow the helper on private networks only if your Windows firewall asks. Do not forward ports to the internet.

The key stays on Windows. The phone stores a random session secret in Keychain. The helper accepts encrypted, authenticated requests on private IPv4 addresses on TCP 43127. It rejects replays and stale requests. The current meal text and standard portions go to the OpenAI Responses API with store disabled. The diary, timestamps and daily totals are not sent to OpenAI. [API data controls](https://developers.openai.com/api/docs/guides/your-data)

GPT is used first when configured. It can be wrong. The app sums individual item estimates, and uses the offline list if the helper or API is unreachable. Unknown or ambiguous meals are rejected without saving a partial entry. “Breaks” specifically asks you to clarify. Try “one paneer roll” to check for a GPT-labelled entry. If GPT is unavailable, check the key, API billing, model access and network. The default model is gpt-4.1-mini. OPENAI_MODEL can select another Responses model with structured outputs.

## Verification

Run `node --test helper/tests.cjs` on Windows. The iPhone simulator workflow builds on a Mac. Its isolated loopback helper uses simulated model output and no API key. Real Siri voice recognition, local Wi-Fi permissions and a live paid model request require separate checks. See [sources](SOURCES.md) for portion assumptions.
