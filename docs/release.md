# Release checklist

GitHub publishes source archives automatically. CamWhisper offers two packaging paths. Label ad hoc builds as previews and disclose the first-launch restriction next to the download. Use Developer ID and Apple notarization for normal Gatekeeper approval.

## Prepare a version

Group related changes into a release. Use a patch version for fixes and a minor version for features. Documentation and demo edits can stay on main until the next app release.

1. Update the version and increment the build number in all three macOS app configurations. Leave the iOS and library versions alone.
2. Move the relevant [Unreleased](../CHANGELOG.md) entries under a new linked version heading. Point the Unreleased comparison at the new tag. Run `make release-check`.
3. Keep release preparation in one commit, such as `chore(release): prepare v1.0.1`. Wait for the metadata and macOS checks on that exact commit. If the Mac build was skipped, run `gh workflow run check.yml --ref main` while main points at it.

## Source

- Run `make preflight` from a full clone on macOS with Xcode and Gitleaks. It checks tracked paths, scans history and the application source, runs the test suite, and packages the universal local DMG. Run `make smoke` on a Mac with a window server.
- Inspect all branches and tags, commit identities, issues, third-party terms, [privacy notes](../PRIVACY.md), names and branding. Confirm the README matches the build. Automated scans do not constitute a full audit.
- Check onboarding, local speech, microphone permission denial and recovery, screen sharing, hold-to-talk, two languages, export and model errors. Verify actual accounts with consent before advertising integrations. Test a real call with headphones and speakers.
- GitHub Actions runs read-only checks on main and pull requests. Check [private vulnerability reporting](https://docs.github.com/en/code-security/security-advisories/working-with-repository-security-advisories/configuring-private-vulnerability-reporting-for-a-repository) and review repository rules, including required checks, in the public repository.

## Privacy checks for binary distribution

- Compare the shipped [macOS manifest](../Textream/Textream/PrivacyInfo.xcprivacy) with the selected speech, sign-in and suggestion providers and the dependencies in the exact build. Check that model download free-space checks and errors stay local.
- Before App Store submission, verify retention, identity linkage, audio processing and any changes to third-party services against [Apple’s disclosure guidance](https://developer.apple.com/app-store/app-privacy-details/) and the [required-reason API list](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype). Review the Xcode privacy report. Do not infer the App Store answers from the local-only configuration.
- Verify browser and Director sharing are off on a fresh launch and after upgrading with old sharing flags. With synthetic text and a trusted network, test external consent, cancellation, and stopping a shared session.

## Mac preview

Run these commands on a Mac with Xcode, Gitleaks, Python 3.11+ and a desktop session. The installer tools stay in the ignored build folder.

```sh
python3 -m venv build/image-tools
build/image-tools/bin/python -m pip install dmgbuild==2.0.0 ds-store==1.3.4 mac-alias==2.2.4
make preview
```

This runs the source checks, builds a universal release and creates a Finder window with the app and an Applications shortcut. The verifier mounts the image read-only, copies the app, ejects the volume, checks the bundle and both CPU architectures, then runs the app’s launch check without opening a microphone. This verifies local execution only. It cannot establish developer identity or Apple approval.

Use only `build/preview/CamWhisper.dmg` and its matching `.sha256` for an explicitly labeled preview. Keep the local test DMG private. Include the first-launch warning in the README and release notes. Never disable Gatekeeper or remove quarantine as part of installation.

## Notarized distribution

1. Update the macOS project version and changelog. Verify the source tree is clean.
2. Use a Developer ID Application certificate and an existing notarytool Keychain profile. Follow [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution). Keep secrets out of Git and logs.
3. Set `SIGNING_IDENTITY` to the exact identity name and `NOTARY_PROFILE` to the profile name. Run `make distribution` when authorized to submit to Apple. It signs, notarizes, staples and verifies the image locally without publishing it to GitHub.
4. Download and launch the result on clean Apple silicon and Intel Macs. Verify the microphone prompt, recognition, privacy wording, package signature, checksum, bundled notices and first-run behavior.
5. For a new release, stage the notarized image under the stable asset name `CamWhisper.dmg` and regenerate the matching checksum using that filename. Update the README and release notes for that specific build. Confirm the public links work when signed out.

## Publish on GitHub

1. From the clean, tested commit, create an annotated tag with `git tag -a vX.Y.Z -m "CamWhisper vX.Y.Z"`. Push only that tag with `git push origin vX.Y.Z` and check its metadata run.
2. Draft a release for the existing tag. Summarize user-visible changes and installation requirements. Attach `CamWhisper.dmg`, `CamWhisper.dmg.sha256`, `CamWhisper-Demo-4K.mp4` and `CamWhisper-Demo-4K.en.srt`.
3. Run `make verify-release` on macOS with GitHub CLI access to the draft. It checks the tagged commit’s macOS runs, downloads the four assets, compares digests and inspects the app without launching it. It does not publish anything.
4. Publish the verified release as Latest. Run `make verify-release` again and open the README download links while signed out. For a corrected build, use a new version. Never move a published tag or overwrite its downloads.
