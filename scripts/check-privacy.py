"""Check the built macOS manifest even if Xcode converted it to a binary plist."""
import plistlib
import sys
from pathlib import Path

source = Path(__file__).resolve().parents[1] / "Textream/Textream/PrivacyInfo.xcprivacy"
manifest = plistlib.loads(Path(sys.argv[1]).read_bytes())
if manifest != plistlib.loads(source.read_bytes()):
    sys.exit("The app's privacy manifest differs from the source.")

reasons = {
    entry["NSPrivacyAccessedAPIType"]: set(entry["NSPrivacyAccessedAPITypeReasons"])
    for entry in manifest["NSPrivacyAccessedAPITypes"]
}
for category, expected in (
    ("DiskSpace", {"E174.1", "85F4.1"}),
    ("SystemBootTime", {"35F9.1"}),
    ("UserDefaults", {"CA92.1"}),
):
    if not expected <= reasons.get("NSPrivacyAccessedAPICategory" + category, set()):
        sys.exit("Review missing API reasons for " + category)
