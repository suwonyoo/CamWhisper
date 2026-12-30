"""Check a locally built CamWhisper disk image without relying on the build folder at runtime."""
import argparse
from pathlib import Path
import os
import plistlib
import subprocess
import tempfile
import sys

root = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument("image", type=Path)
parser.add_argument("--launch", action="store_true", help="Test our own build in a desktop session")
parser.add_argument("--version", help="Expected macOS marketing version")
parser.add_argument("--build", help="Expected macOS build number")
options = parser.parse_args()


def run(*command, **kwargs):
    subprocess.run(command, check=True, **kwargs)


def require(test, message):
    if not test:
        raise SystemExit(message)


def inspect(app):
    run("codesign", "--verify", "--strict", "--deep", "--all-architectures", app)
    contents = app / "Contents"
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == "io.github.suwonyoo.CamWhisper", "Unexpected bundle ID")
    if options.version:
        require(info["CFBundleShortVersionString"] == options.version, "Wrong app version in disk image")
    if options.build:
        require(info["CFBundleVersion"] == options.build, "Wrong build number in disk image")
    require(info["LSMinimumSystemVersion"] == "15.0", "Check the minimum version in README")
    run(sys.executable, root / "scripts/check-privacy.py", contents / "Resources/PrivacyInfo.xcprivacy")
    require((contents / "Resources/CamWhisper-MIT.txt").read_bytes() == (root / "LICENSE").read_bytes(),
            "Missing or stale license")
    framework = "CTranscribe.framework/Versions/Current/CTranscribe"
    executable = contents / "MacOS/CamWhisper"
    data = executable.read_bytes()
    for marker in (b"/Users/", b"/private/var/folders/", b"/Applications/Xcode", b"/opt/homebrew/"):
        require(marker not in data, f"Build path in the app executable: {marker!r}")
    for binary in [executable, contents / "Frameworks" / framework]:
        for arch in ["arm64", "x86_64"]:
            run("lipo", binary, "-verify_arch", arch)
            libraries = subprocess.check_output(["otool", "-arch", arch, "-L", binary], text=True)
            for line in libraries.splitlines()[1:]:
                lib = line.strip().split(" (compatibility version", 1)[0]
                require(lib.startswith(("/System/Library/", "/usr/lib/")) or lib == "@rpath/" + framework,
                        f"Unexpected runtime dependency on {arch}: {lib}")
    print("Verified CamWhisper", info["CFBundleShortVersionString"], "for Apple silicon and Intel", flush=True)
    return executable


(root / "build").mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(prefix="CamWhisper-install-", dir=root / "build") as folder:
    parent = Path(folder)
    mount = parent / "image"
    mount.mkdir()
    image = options.image.resolve(strict=True)
    run("hdiutil", "verify", "-quiet", image)
    run("hdiutil", "attach", "-quiet", "-readonly", "-nobrowse", "-mountpoint", mount, image)
    try:
        visible = {item.name for item in mount.iterdir() if not item.name.startswith(".")}
        require(visible == {"CamWhisper.app", "Applications"}, f"Unexpected installer contents: {visible}")
        require(os.readlink(mount / "Applications") == "/Applications", "Wrong Applications shortcut")
        require(not (mount / "CamWhisper.app").is_symlink(), "The app must be bundled")
        app = parent / "Applications/CamWhisper.app"
        app.parent.mkdir()
        run("ditto", mount / "CamWhisper.app", app)
    finally:
        run("hdiutil", "detach", "-quiet", mount)
    executable = inspect(app)
    if options.launch:
        # Only for our own local builds. Exercise the release window without starting a session.
        env = {k: v for k, v in os.environ.items() if k not in {"DEVELOPER_DIR", "SDKROOT", "TOOLCHAINS"}
               and not k.startswith("DYLD_")}
        env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        run(executable, "--check-launch", cwd=parent, env=env, timeout=30)
