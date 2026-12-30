# Attribution and redistribution

| Component | Terms and source |
| --- | --- |
| [Textream at 8f01e1b](https://github.com/f/textream/tree/8f01e1b5d7581f04767b417faa760d10dc9562dd) | Copyright (c) 2026 Fatih Kadir Akin. [MIT](LICENSE). Original concept credited to Semih Kışlar. |
| [transcribe.cpp v0.2.3](https://github.com/handy-computer/transcribe.cpp/tree/v0.2.3) | [Swift bindings](Textream/Vendor/TranscribeCpp/LICENSE) and [native code](Textream/Vendor/TranscribeCpp/LICENSE.transcribe.cpp). The [bundled notices](Textream/Textream/Resources/TranscribeCpp-Licenses.txt) also cover ggml and miniz. |
| OpenDyslexic 3 | Abbie Gonzalez. [SIL Open Font License 1.1, including reserved name](Textream/Textream/Fonts/OpenDyslexic-OFL.txt). [iOS copy](Textream/TextreamiOS/Resources/Fonts/OpenDyslexic-OFL.txt). |
| [IBM Plex Sans KR](https://github.com/IBM/plex/tree/master/packages/plex-sans-kr) | Copyright © 2017 IBM Corp. Regular and SemiBold, [SIL OFL 1.1](Textream/Textream/Fonts/Plex-OFL.txt). |
| [Carbon icons](https://www.npmjs.com/package/@carbon/icons/v/11.94.0) | IBM Corp. The macOS app bundles 17 unmodified SVG files from @carbon/icons 11.94.0. The app sets their size and tint at display time. [Apache-2.0](Textream/Textream/Resources/Carbon-Apache.txt). |
| [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) | SIL OFL 1.1. Used to create outlined lettering in the artwork. No font file for this typeface is bundled. |

The root MIT notice names both the original author and CamWhisper contributors. Retain it and the third-party notices when redistributing covered components. The macOS build script checks copies in the application bundle. The About window’s Licenses button reveals them in Finder. The upstream [Textream license](https://github.com/f/textream/blob/8f01e1b5d7581f04767b417faa760d10dc9562dd/LICENSE) is MIT. Carbon’s [Apache license](https://www.apache.org/licenses/LICENSE-2.0) and the [SIL Open Font License](https://openfontlicense.org/open-font-license-official-text/) apply to the respective components.

## Demo and artwork

The demo combines programmatically animated illustrations with CamWhisper interface captures, synthetic narration, generated music and sound effects. The examples use sample text and contain no recordings from real calls. Definitions and timing were edited for clarity. The separate MP4 is promotional media. The software license does not grant rights to third-party names, logos or trademarks shown in the interface.

## Before distribution

- Review the actual archive and license files after dependency changes. Repeat the checks for each target you ship.
- The [speech catalog](Textream/Textream/Resources/SpeechModelCatalog.json) contains metadata for optional downloads. Model weights have separate terms, including Apache-2.0, MIT, CC BY 4.0 and OpenMDW-1.1 entries. Verify the precise version, attribution and redistribution requirements before bundling any weights. No model weights are included in the source release or the macOS app bundle.
- Verify naming rights, signing, privacy disclosures and third-party branding for the target markets. The source license does not establish trademark clearance.
