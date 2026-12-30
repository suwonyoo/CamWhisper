# Contributing

To use CamWhisper, [install the Mac preview](README.md#install). Only contributors building from source need Xcode.

## Build from source

Use macOS 15 or later and full Xcode with the macOS SDK. Apple Intelligence requires Xcode 26 or later and a compatible Mac with Apple Intelligence enabled on macOS 26 or newer.

**Downloaded the [source ZIP](https://github.com/suwonyoo/CamWhisper/releases/latest)?** Extract it, open Terminal in the folder containing `Makefile`, and run `make run`.

To build the latest changes from the main branch, run these commands in Terminal.

```sh
git clone https://github.com/suwonyoo/CamWhisper.git
cd CamWhisper
make run
```

The first build downloads the pinned speech framework, signs the app locally and opens it. Press **⇧⌘K** to preview the overlay without using the microphone. If Xcode is installed elsewhere, set `DEVELOPER_DIR` to its `Contents/Developer` path.

## Send a change

Keep changes focused and use synthetic transcripts. Describe the user-visible problem and what you tested. For a UI change, include a screenshot without personal information.

Run `make check`. With a macOS desktop session, run `make smoke` to check that a separate debug build opens a window without recording. Run `make dmg` to verify packaging. Neither Apple distribution credentials nor a paid model are required for these checks.

Do not commit keys, profiles, model weights, generated builds or session data. Keep the Textream credit and MIT notice. Include third-party terms for new dependencies. Contributions are offered under the project MIT license unless separately documented.

## Commits and pull requests

Keep each commit focused on one change. Use a short English subject that names the result. Use the same style for the pull request title so it reads well after a squash merge.

- `fix(cues): clear suggestions when speech resumes`
- `feat(captions): add a larger text size`
- `docs: explain first launch on macOS`

Explain the reason in the commit body when it would help a future maintainer. Group fixups before merging. Keep formatting, release preparation and unrelated features separate.

For a change people will notice, add a short entry under [Unreleased](CHANGELOG.md). Documentation and demo edits can ship on the main branch without a new app version. See the [release checklist](docs/release.md).

See [the security policy](SECURITY.md) for private reports.
