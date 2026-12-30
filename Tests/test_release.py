"""Offline release checks. No network requests or real disk images."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from scripts import release


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.project = (release.ROOT / "Textream/Textream.xcodeproj/project.pbxproj").read_text()
        self.version, self.build = release.mac_version(self.project)
        self.log = (release.ROOT / "CHANGELOG.md").read_text()
        self.readme = (release.ROOT / "README.md").read_text()

    def test_ignores_ios_version(self):
        mac, marker, _ = self.project.partition("IPHONEOS_DEPLOYMENT_TARGET")
        self.assertTrue(marker)
        self.assertEqual(release.mac_version(mac), (self.version, self.build))

    def test_checks_each_workflow_on_tagged_commit(self):
        push = dict(id=1, head_sha="abc", event="push", head_branch="main", conclusion="failure")
        manual = dict(push, id=2, event="workflow_dispatch", head_branch="v1", conclusion="success")
        retry = dict(push, id=3, conclusion="success")
        for runs in ([], [dict(retry, head_sha="other")], [push, manual], [dict(push, conclusion=None)]):
            with self.subTest(runs=runs), self.assertRaisesRegex(ValueError, "macOS runs"):
                release.check_runs(runs, "v1", "abc")
        release.check_runs([retry, manual, push], "v1", "abc")

    def test_inconsistent_mac_configurations(self):
        for key, value in [("MARKETING_VERSION", self.version), ("CURRENT_PROJECT_VERSION", self.build)]:
            key = key + " = "
            with self.subTest(key=key), self.assertRaises(ValueError):
                release.mac_version(self.project.replace(key + value + ";", key + "99999;", 1))

    def test_wrong_tag(self):
        with self.assertRaisesRegex(ValueError, "Tag"):
            release.check_notes(self.version, self.log, self.readme, "v999.0.1")

    def test_stale_release_link(self):
        log = self.log.replace("/releases/tag/v" + self.version, "/releases/tag/v999.0.0", 1)
        with self.assertRaisesRegex(ValueError, "heading"):
            release.check_notes(self.version, log, self.readme)

    def test_pinned_checksum_with_rolling_download(self):
        readme = self.readme.replace("latest/download/CamWhisper.dmg.sha256",
                                     "download/v999.0.0/CamWhisper.dmg.sha256")
        with self.assertRaisesRegex(ValueError, "checksum|sha256"):
            release.check_notes(self.version, self.log, readme)

    @patch("scripts.release.subprocess.run")
    def test_rejects_stale_image_before_mount(self, run):
        with tempfile.TemporaryDirectory() as directory:
            image = Path(directory) / "CamWhisper.dmg"
            image.write_bytes(b"not a disk image")
            image.with_suffix(".dmg.sha256").write_text("0" * 64 + "  CamWhisper.dmg\n")
            with self.assertRaisesRegex(ValueError, "Checksum"):
                release.verify_image(image, self.version, self.build)
            run.assert_not_called()
