# Privacy in CamWhisper for Mac

CamWhisper uses your microphone for speech recognition. It draws cues near the camera without reading the camera feed. **Speech recognition and AI suggestions are separate settings.** Choosing an on-device suggestion model alone does not keep microphone audio on your Mac.

## Keep a conversation on this Mac

1. In **Settings → Speech**, choose **Local Model** and install a speech model. Downloading a model contacts the hosting service, which can see your IP address and requested file.
2. Choose **Prepared terms** or, on a supported Mac, **Apple Intelligence**. Leave browser sharing and Director mode off.
3. For sensitive calls, use a headset and **Hold Space to talk**. Releasing Space or switching apps stops input in that mode. Get permission before transcribing other people.

## Where data goes

| Feature | Data and destination |
| --- | --- |
| Apple Speech, the default | Apple may process microphone audio remotely. CamWhisper does not require [on-device recognition](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition). |
| Local Model | The downloaded speech model transcribes on the Mac. The app checks free space before downloading and displays the available space if it is insufficient. The disk-space value stays on the Mac. The catalog and optional repository search use [Hugging Face](https://huggingface.co/). |
| Prepared terms, the default | The app filters your list locally. It does not call an AI model or translate the definitions you enter. |
| Apple Intelligence | The app uses the system's on-device [Foundation Models](https://developer.apple.com/documentation/foundationmodels) session for suggestions and optional review. |
| Ollama | The app sends text to `127.0.0.1:11434`. The server can use [cloud inference](https://docs.ollama.com/cloud). For local use, verify your model and [disable cloud features](https://docs.ollama.com/faq). |
| ChatGPT or OpenAI API | The app sends text to OpenAI. It requests `store: false`. [Provider logging and retention policies](https://developers.openai.com/api/docs/guides/your-data) still apply. |
| Claude | The app sends text to Anthropic using your API key. |

CamWhisper asks for confirmation before a conversation that uses Ollama or a cloud provider. Sign-in and model discovery contact the provider separately. **A cue request can be sent while you are speaking, even if no cue appears.** Cancellation cannot recall a request that already reached the provider. Provider fees and policies may apply.

### What a model receives

Each suggestion request can include the following text, plus the model instructions, language choices and generation settings.

- Up to 480 characters from the latest recognition result.
- The first 1,200 characters of session notes and 600 characters of vocabulary.
- Up to three matching document passages of 600 characters each. The app extracts text locally. Only the selected passages are included in the request. Keyword matches can include unrelated or sensitive material. Remove sensitive sections before attaching a file.

The app asks for terms and meanings together. Changing the meaning language alone does not submit content. A manual review, or automatic review if you enable it, uses the last 3,000 transcript characters for Apple Intelligence and up to 32,000 for other AI providers. Automatic review is off by default.

### What stays on your Mac

Conversation mode does not write a recording file. Echo reduction cannot identify a speaker and may pick up other voices. Finishing a session clears its notes, attached text and vocabulary from the conversation. The transcript, shown terms and review remain in memory until you discard them or quit. Files you export remain where you saved them.

Preferences, model files and a sign-in installation identifier can persist locally. API keys and sign-in tokens use macOS Keychain. **Forget credentials** removes the local entry. Revoke provider access separately. [ChatGPT sign-in](https://developers.openai.com/cookbook/articles/sign-in-with-chatgpt) opens a browser and briefly listens for the authorization callback on the Mac's loopback interface.

## macOS privacy manifest

The [manifest](Textream/Textream/PrivacyInfo.xcprivacy) accounts for optional provider use. Conversation text can be associated with your provider account. Sign-in can link an account ID and installation ID to that account. The manifest lists those categories for app functionality, with no tracking. These declarations describe possible use across configurations. They do not mean a local-only session sends that information. The speech recognition setting separately determines how audio is handled.

## Prompter and screen sharing

The separate script editor can remember the last document path and macOS recent documents. Browser sharing and Director mode start off each time CamWhisper launches. If enabled, they use local HTTP and WebSocket connections without transport encryption or client authentication. Anyone who can reach those ports may see the prompter script, latest recognized text, microphone status and levels. **Use only on a trusted network.**

Director mode also lets clients propose a script and edit or stop an approved reading. Starting a reading from Director, a URL or macOS Services requires local approval. Disable sharing after use. The app remembers port choices.

Screen-sharing exclusion is a request to macOS. Test the actual meeting or capture tool with sample text before relying on it.

[Report a security concern](SECURITY.md) · [How cues are selected](docs/how-it-works.md)
