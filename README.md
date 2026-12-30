<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/title-dark.png">
    <img src="branding/title-light.png" width="320" alt="CamWhisper">
  </picture>
</p>

<p align="center"><strong>Find the word you’re reaching for without looking away from the camera.</strong></p>

<p align="center">
  <strong><a href="https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper.dmg">Download for Mac ↓</a></strong>
  &nbsp; · &nbsp; macOS 15+ &nbsp; · &nbsp; Apple silicon and Intel
</p>

<p align="center">
  <sub>Preview · No Xcode required · This build is not notarized by Apple. <a href="#install">First launch</a></sub>
</p>

<p align="center">
  <a href="https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper-Demo-4K.mp4">4K demo · 35s</a>
  &nbsp; · &nbsp; <a href="https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper-Demo-4K.en.srt">English subtitles</a>
  &nbsp; · &nbsp; <a href="#try-it">Try it</a>
  &nbsp; · &nbsp; <a href="#how-it-works">How it works</a>
  &nbsp; · &nbsp; <a href="PRIVACY.md">Privacy</a>
</p>

[![The speaker pauses on “the ability to bounce back”. CamWhisper suggests resilience and shows “recover quickly” underneath.](docs/preview.png)](https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper-Demo-4K.mp4)

CamWhisper transcribes your speech and shows up to four words or short phrases beside your Mac’s camera when you pause. Start speaking again and the suggestions disappear.

## Install

1. [Download CamWhisper.dmg](https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper.dmg) and open it.
2. Drag **CamWhisper** to **Applications**, then eject the disk image.
3. Open **CamWhisper** from **Applications**.

No Xcode, Terminal or developer account is needed. Allow **Microphone** and **Speech Recognition** when prompted for a live session.

<details>
<summary><strong>First launch · What if macOS can’t verify CamWhisper?</strong></summary>

This preview has an ad hoc signature and no Apple notarization. If you see a developer verification warning, check that you downloaded the app from [this release page](https://github.com/suwonyoo/CamWhisper/releases/latest). A [SHA-256 checksum](https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper.dmg.sha256) is available for the disk image.

Only continue if you trust the source and the file is intact.

1. Dismiss the warning after trying to open CamWhisper from **Applications**.
2. Open **System Settings → Privacy & Security**. Scroll to **Security**.
3. If **Open Anyway** appears next to CamWhisper, click it, authenticate if asked and confirm **Open**.

Stop if macOS reports damage or malware. Keep Gatekeeper enabled. [Apple’s first-launch guidance](https://support.apple.com/en-us/102445)

</details>

## Try it

Press **⇧⌘K** to preview the layout without a microphone or account.

1. **Choose your languages.** Speech defaults to English (US). Set **Meaning language** to English for plain definitions, pick another language, or choose **Off**.
2. **Pick a mode under Suggestions.**
   - **AI model** — Add an optional note like *Our first launch failed. We tried again.* You can also attach a file.
   - **Prepared terms** (default) — Enter `resilience | recover quickly` in **Vocabulary** for an English example. Leave it empty for captions only.
3. **Start a session.** Say *“the ability to bounce back…”* and pause for two seconds. Press **⇧⌘J** to request a cue immediately.

<details>
<summary>See the session window and model options</summary>

![Session notes, model, speech, meanings and microphone controls](docs/session-notes.png)

- **On-device suggestions** use Apple Intelligence on a compatible Mac with macOS 26 or later.
- **Other providers** include Ollama, eligible ChatGPT accounts, OpenAI API and Claude. Ollama can route requests to cloud models.
- **Prepared terms** use your list in order, including any definitions you supply.

Adjust the pause, cue count and suggested word language in **Settings → Suggestions**. Meanings are available in Arabic, Chinese, English, French, German, Hindi, Italian, Japanese, Korean, Portuguese, Spanish and Vietnamese.

</details>

**Privacy** · Apple Speech may send audio to Apple. AI requests can include transcript text, notes and document excerpts before a cue appears. [See what leaves your Mac and how to keep processing local](PRIVACY.md).

## How it works

We tried *“the ability to bounce back…”* twice with Apple Intelligence. With notes about a failed launch, **resilience** came first. With notes about a rubber ball, **elasticity** came first. Neither word was in our notes.

[![Two Apple Intelligence examples. The model uses the latest speech and notes to rank words. CamWhisper skips words already spoken and recent suggestions, then shows up to four after a pause.](docs/selection.png)](docs/how-it-works.md)

The model ranks words using recent speech, notes and matching passages from your files. CamWhisper keeps that order and removes duplicates and phrases found in the last 480 characters of speech. Automatic suggestions also skip cues shown in the last 12 seconds. [Explore the selection logic and tests](docs/how-it-works.md).

---

[Changelog](CHANGELOG.md) · [MIT](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md) · [Build from source](CONTRIBUTING.md#build-from-source) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

Based on [Textream](https://github.com/f/textream/tree/8f01e1b5d7581f04767b417faa760d10dc9562dd) by Fatih Kadir Akin. Original concept by Semih Kışlar.
