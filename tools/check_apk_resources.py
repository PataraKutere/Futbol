#!/usr/bin/env python3
"""Check what was actually exported, not merely preset configuration."""
from pathlib import Path
import sys
import zipfile

apk = Path(sys.argv[1])
with zipfile.ZipFile(apk) as z:
    entries = set(z.namelist())
    redundant = ("edo_icon_background.svg", "edo_icon_foreground.svg",
                 "edo_bg_432.png", "edo_fg_432.png")
    unexpected = sorted(n for n in entries if
        n.startswith(("assets/docs/", "assets/tests/", "assets/tools/", "assets/build/")) or
        (n.startswith("assets/") and any(x in n for x in redundant)))
    assert not unexpected, "Non-runtime resources in APK: " + str(unexpected)
    required = {
        "assets/project.binary", "assets/assets/edo_private/crests.json",
        "assets/data/story_events.json",
        "assets/assets/branding/edo_main_192.png",
        "lib/arm64-v8a/libgodot_android.so",
        "res/mipmap/icon.webp", "res/mipmap/icon_background.webp",
        "res/mipmap/icon_foreground.webp",
    }
    required.update("assets/" + s + ".tscn.remap" for s in
                    ("entry", "creator", "career", "training", "main", "lan_lobby", "lan_match"))
    assert all(not n.startswith(("lib/armeabi-v7a/", "lib/x86/", "lib/x86_64/")) for n in entries), "Non-ARM64 libraries in APK"
    assert required <= entries, "Required runtime/icon resources absent: " + str(required - entries)
    for resource in ("menu_stadium.webp", "athlete.glb", "athlete_detail.glb", "crowd.ogg", "broadcast_primitives.svg"):
        assert any(n.startswith("assets/.godot/imported/" + resource + "-") for n in entries), resource
    packed = sum(e.compress_size for e in z.infolist() if e.filename.startswith("assets/"))
    print(f"EDO_APK_RESOURCE_CLEANUP passed: {len(entries)} ZIP entries, {packed} compressed resource bytes; no docs/tests/tools/build or redundant icon source files")
