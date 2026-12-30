"""Read-only checks for CamWhisper's release metadata, local image and GitHub assets."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
REPO = "suwonyoo/CamWhisper"
WEB = f"https://github.com/{REPO}"
ASSETS = ("CamWhisper.dmg", "CamWhisper.dmg.sha256",
          "CamWhisper-Demo-4K.mp4", "CamWhisper-Demo-4K.en.srt")


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def mac_version(project):
    # The iOS target and the vendored transcription library have independent versions.
    configs = re.findall(r"buildSettings\s*=\s*\{(.*?)\};\s*name = (\w+);", project, re.S)
    versions = {}
    for block, name in configs:
        fields = dict(re.findall(r"^\s*(\w+) = ([^;\n]+);", block, re.M))
        if fields.get("SDKROOT", "macosx") != "macosx":
            continue
        if fields.get("PRODUCT_BUNDLE_IDENTIFIER") == "io.github.suwonyoo.CamWhisper":
            require(name not in versions, f"Duplicate macOS configuration: {name}")
            versions[name] = (fields.get("MARKETING_VERSION"), fields.get("CURRENT_PROJECT_VERSION"))
    require(set(versions) == {"Debug", "Release", "AppStore"} and len(set(versions.values())) == 1,
            f"Check macOS target versions: {versions}")
    version, build = versions["Release"]
    require(re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version or "") and (build or "").isdigit(),
            "Use a three-part version and numeric build number for macOS")
    return version, build


def check_notes(version, changelog, readme, tag=None):
    if tag:
        require(tag == "v" + version, f"Tag {tag} does not match v{version}")
    headings = re.findall(r"^## (.+)$", changelog, re.M)
    require(headings and headings[0] == f"[Unreleased]({WEB}/compare/v{version}...main)",
            "Point Unreleased at the current version's comparison with main")
    versions = []
    for heading in headings[1:]:
        match = re.match(r"\[(\d+\.\d+\.\d+)\]\(([^)]+)\)", heading)
        require(match and match[2] == f"{WEB}/releases/tag/v{match[1]}", f"Check heading: {heading}")
        versions.append(match[1])
    expected = sorted(set(versions), key=lambda v: tuple(map(int, v.split("."))), reverse=True)
    require(versions and versions == expected and versions[0] == version,
            f"List releases once, newest first, starting with {version}")
    for asset in ASSETS:
        link = f"{WEB}/releases/latest/download/{asset}"
        require(link + '"' in readme or link + ")" in readme, f"Missing README link: {link}")


def verify_image(image, version, build):
    digest = hashlib.sha256(image.read_bytes()).hexdigest()
    checksum = image.with_name(image.name + ".sha256").read_text().split()
    require(checksum == [digest, image.name], f"Checksum or filename mismatch for {image.name}")
    subprocess.run([sys.executable, ROOT / "scripts/installer/verify.py", image,
                    "--version", version, "--build", build], check=True)


def gh(*args):
    return json.loads(subprocess.check_output(["gh", *args]))


def check_runs(runs, tag, sha):
    # A manual run cannot mask a failed push check, or vice versa.
    latest = {}
    for run in sorted(runs, key=lambda item: item["id"]):
        if run["head_sha"] != sha or run["head_branch"] not in ("main", tag):
            continue
        if run["event"] in ("push", "workflow_dispatch"):
            latest[run["head_branch"], run["event"]] = run["conclusion"]
    require(latest and all(status == "success" for status in latest.values()),
            f"Check the macOS runs for {tag} at {sha[:8]} before publishing: {latest}")


def check_github(version, build):
    tag = "v" + version
    sha = gh("api", f"repos/{REPO}/commits/{tag}")["sha"]
    runs = gh("api", f"repos/{REPO}/actions/workflows/check.yml/runs?head_sha={sha}&per_page=100")
    check_runs(runs["workflow_runs"], tag, sha)
    release = gh("release", "view", tag, "--repo", REPO, "--json", "assets,tagName,isDraft")
    require(release["tagName"] == tag, "Release tag mismatch")
    assets = {a["name"]: a for a in release["assets"] if a["state"] == "uploaded" and a["size"] > 0}
    require(set(ASSETS) <= set(assets), f"Missing uploads: {sorted(set(ASSETS) - set(assets))}")
    with tempfile.TemporaryDirectory() as tmp:
        patterns = [arg for name in ASSETS for arg in ("--pattern", name)]
        subprocess.run(["gh", "release", "download", tag, "--repo", REPO, "--dir", tmp, *patterns], check=True)
        for name in ASSETS:
            digest = hashlib.sha256((Path(tmp) / name).read_bytes()).hexdigest()
            require(assets[name]["digest"] == "sha256:" + digest, f"GitHub digest mismatch for {name}")
        verify_image(Path(tmp) / ASSETS[0], version, build)
    print(tag, sha[:8], "draft" if release["isDraft"] else "published", "· verified all four assets")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("metadata", "local", "github"), default="metadata", nargs="?")
    args = parser.parse_args()
    version, build = mac_version((ROOT / "Textream/Textream.xcodeproj/project.pbxproj").read_text())
    tag = os.environ.get("GITHUB_REF_NAME") if os.environ.get("GITHUB_REF_TYPE") == "tag" else None
    check_notes(version, (ROOT / "CHANGELOG.md").read_text(), (ROOT / "README.md").read_text(), tag)
    print(f"Release metadata OK · v{version} ({build})", flush=True)
    if args.mode == "local":
        verify_image(ROOT / "build" / f"CamWhisper-{version}-local-universal.dmg", version, build)
    if args.mode == "github":
        check_github(version, build)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Release check failed: {exc}")
