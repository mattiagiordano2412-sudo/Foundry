"""Consolidate identical model-pack resources in the iOS staging copy."""
from hashlib import md5
from pathlib import Path
import re

PACKS = {
    "assets/island/infill/city": "assets/island_packs/downtown",
    "assets/island/infill/nature": "assets/island_packs/nature",
}
GODOT_TEXT = {".gd", ".tscn", ".tres", ".gdshader", ".godot"}
UID = re.compile(r'^uid="(uid://[^"]+)"$', re.M)
IMPORT_PATH = re.compile(r"^(?:uid|path(?:\.\w+)?|source_file|dest_files)=", re.M)


def options(text):
    return [line for line in text.splitlines() if not IMPORT_PATH.match(line)]


def consolidate(staging: Path):
    replacements = {}
    uids = {}
    duplicated_bytes = 0
    duplicates = 0
    for old_name, new_name in PACKS.items():
        old_folder = staging / old_name
        new_folder = staging / new_name
        for old in sorted(old_folder.iterdir()):
            if old.suffix not in {".gltf", ".bin", ".png"}:
                continue  # Preserve credits and any non-model files.
            new = new_folder / old.name
            old_res = "res://" + old.relative_to(staging).as_posix()
            new_res = "res://" + new.relative_to(staging).as_posix()
            old_meta = Path(str(old) + ".import")
            new_meta = Path(str(new) + ".import")
            if new.exists():
                if old.read_bytes() != new.read_bytes():
                    raise ValueError(f"Different content at {old_res} and {new_res}")
                if old_meta.exists() != new_meta.exists():
                    raise ValueError(f"Different import metadata at {old_res} and {new_res}")
                if old_meta.exists():
                    src_meta = old_meta.read_text()
                    dst_meta = new_meta.read_text()
                    if options(src_meta) != options(dst_meta):
                        raise ValueError(f"Different import options at {old_res} and {new_res}")
                    old_uid, new_uid = UID.search(src_meta), UID.search(dst_meta)
                    if old_uid and new_uid:
                        uids[old_uid[1]] = new_uid[1]
                    old_meta.unlink()
                duplicated_bytes += old.stat().st_size
                duplicates += 1
                old.unlink()
            else:
                old.rename(new)
                if old_meta.exists():
                    content = old_meta.read_text()
                    content = content.replace(old_res, new_res)
                    content = content.replace(
                        md5(old_res.encode()).hexdigest(), md5(new_res.encode()).hexdigest()
                    )
                    new_meta.write_text(content)
                    old_meta.unlink()
            replacements[old_res] = new_res

    for source in staging.rglob("*"):
        if source.suffix not in GODOT_TEXT or not source.is_file():
            continue
        text = source.read_text()
        updated = text
        for old, new in replacements.items():
            updated = updated.replace(f'"{old}"', f'"{new}"')
        for old, new in uids.items():
            updated = updated.replace(f'"{old}"', f'"{new}"')
        if source == staging / "scripts/island/infill_models.gd":
            # SOURCES concatenates these entries with res://assets/island/infill.
            updated = updated.replace('"/city/', '"/../../island_packs/downtown/')
            updated = updated.replace('"/nature/', '"/../../island_packs/nature/')
        if updated != text:
            source.write_text(updated)

    print(f"iOS dedup: {duplicates} identical resources; {duplicated_bytes} source bytes shared", flush=True)
