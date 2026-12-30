# Settings consumed by dmgbuild. End users need only the disk image.
app = defines["app"]
format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
background = defines["background"]
icon = app + "/Contents/Resources/AppIcon.icns"
window_rect = ((180, 140), (640, 338))
icon_locations = {"CamWhisper.app": (157, 181), "Applications": (483, 181)}
icon_size = 100
text_size = 14
