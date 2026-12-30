"""Validate the locally sourced, authenticated private crest pack before exporting."""
import base64
import hashlib
import json
import pathlib
import struct

root = pathlib.Path(__file__).resolve().parents[1]
target = root / "assets/edo_private/crests.json"
raw = target.read_bytes()
manifest = json.loads((root / "tools/edo_private_crest_pack_manifest.json").read_text())
sources = json.loads((root / "tools/edo_private_crest_sources.json").read_text())
if len(raw) > 6 * 1024 * 1024 or hashlib.sha256(raw).hexdigest() != manifest["pack_sha256"]:
    raise SystemExit("Private crest pack size/hash mismatch")
data = json.loads(raw)
if data.get("version") != 1 or set(data["crests"]) != set(sources) or len(sources) != 13:
    raise SystemExit("Private crest coverage/version mismatch")
for key, entry in data["crests"].items():
    blob = base64.b64decode(entry["png_base64"], validate=True)
    digest = hashlib.sha256(blob).hexdigest()
    if (entry["source_url"] != sources[key]["source"]
            or digest != entry["sha256"] or digest != manifest["png_sha256"][key]
            or len(blob) > 600 * 1024
            or blob[:8] != b"\x89PNG\r\n\x1a\n" or blob[12:16] != b"IHDR"):
        raise SystemExit(f"Wrong content/provenance for {key}")
    width, height = struct.unpack(">II", blob[16:24])
    if not 1 <= width <= 512 or not 1 <= height <= 512:
        raise SystemExit(f"Wrong dimensions for {key}")
print("EDO_PRIVATE_CRESTS", len(data["crests"]), "verified original sources; authenticated offline pack")
