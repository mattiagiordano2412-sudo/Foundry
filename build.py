"""Add two Godot scripts and register the native autoload, preserving all other assets."""
import hashlib
import pathlib
import plistlib
import shutil
import struct
import zipfile
from copy import copy
from typing import BinaryIO

D = pathlib.Path(__file__).resolve().parent
BASE = D.parent / "duke-fix-163"
IPA = BASE / "Unhinged-0.11.5-build-163-unsigned.ipa"
PACK = BASE / "unhinged163.pck"
OUT = D / "Unhinged-0.11.6-build-164-unsigned.ipa"
FINAL_PACK = OUT.with_suffix(".pck")
PCK = "Payload/AlphaSandbox.app/AlphaSandbox.pck"
PLIST = "Payload/AlphaSandbox.app/Info.plist"
BASE_SHA = "11a179fdc78e5d274ffeb5ec5a0c316a4d5277e10330a9f08a0d0bd1daef3262"
OLD_IPA_SHA = "1c9253e3d1bb99d6bf59dc23cc584323379f6e1ee1e192c874ecf807b3b571ee"
SCRIPTS = {
    b"scripts/story/duke_first_job.gd": "duke_mission.gd",
    b"scripts/story/duke_first_job_autoload.gd": "duke_autoload.gd",
}

def u32(f: BinaryIO) -> int:
    return struct.unpack("<I", f.read(4))[0]

def word_string(blob: bytes) -> bytes:
    return struct.pack("<I", len(blob)) + blob

def string_variant(value: bytes) -> bytes:
    return struct.pack("<I", 4) + word_string(value) + b"\0" * (-len(value) % 4)

def sha(f: BinaryIO) -> str:
    return hashlib.file_digest(f, "sha256").hexdigest()

def inventory(f: BinaryIO):
    f.seek(0)
    assert f.read(4) == b"GDPC" and u32(f) == 4
    f.seek(24)
    base, toc = struct.unpack("<QQ", f.read(16))
    f.seek(toc)
    entries = {}
    for _ in range(u32(f)):
        p = f.read(u32(f))
        key = p.rstrip(b"\0")
        assert key not in entries and p == key + b"\0" * (-len(key) % 4)
        entries[key] = struct.unpack("<QQ16sI", f.read(36))
    return base, toc, entries

def config_rows(data: bytes):
    from io import BytesIO
    f = BytesIO(data)
    assert f.read(4) == b"ECFG"
    rows = {}
    for _ in range(u32(f)):
        key = f.read(u32(f))
        assert key not in rows
        rows[key] = f.read(u32(f))
    assert f.tell() == len(data)
    return rows

def project_settings(data: bytes) -> bytes:
    rows = config_rows(data)
    assert rows[b"application/config/version"] == string_variant(b"0.11.5")
    assert rows[b"application/run/main_scene"] == string_variant(b"res://scenes/story/story_boot.tscn")
    rows[b"application/config/version"] = string_variant(b"0.11.6")
    key = b"autoload/DukeFirstJob"
    assert key not in rows
    rows[key] = string_variant(b"*res://scripts/story/duke_first_job_autoload.gd")
    return b"ECFG" + struct.pack("<I", len(rows)) + b"".join(word_string(k) + word_string(v) for k, v in rows.items())

def merge() -> None:
    with PACK.open("rb") as f, FINAL_PACK.open("xb") as g:
        assert sha(f) == BASE_SHA
        base, toc, original = inventory(f)
        config = original[b"project.binary"]
        assert config[3] == 0
        f.seek(base + config[0])
        settings = f.read(config[1])
        assert hashlib.md5(settings).digest() == config[2]
        f.seek(0)
        left = toc
        while left > 0:
            chunk = f.read(min(left, 1 << 20))
            assert chunk
            g.write(chunk)
            left -= len(chunk)
        entries = original.copy()
        changed = {b"project.binary": project_settings(settings)}
        for path, script in SCRIPTS.items():
            assert path not in original and path + b".remap" not in original
            changed[path] = (D / "src" / script).read_bytes()
        for path, data in changed.items():
            entries[path] = (g.tell() - base, len(data), hashlib.md5(data).digest(), 0)
            g.write(data)
            g.write(b"\0" * (-g.tell() % 16))
        new_toc = g.tell()
        g.write(struct.pack("<I", len(entries)))
        for key, fields in entries.items():
            g.write(word_string(key + b"\0" * (-len(key) % 4)) + struct.pack("<QQ16sI", *fields))
        g.seek(32)
        g.write(struct.pack("<Q", new_toc))
    with FINAL_PACK.open("rb") as g:
        new_base, _, after = inventory(g)
        assert base == new_base and set(after) == set(original) | SCRIPTS.keys()
        assert {k for k in original if after[k] != original[k]} == {b"project.binary"}
        for k, plain in changed.items():
            off, length, digest, flags = after[k]
            g.seek(new_base + off)
            assert flags == 0 and g.read(length) == plain and hashlib.md5(plain).digest() == digest
        print("PCK:", len(original), "base assets;", len(SCRIPTS), "new scripts; configuration only changed.")
        g.seek(0)
        print("PCK_SHA256", sha(g))

def pack_ipa() -> None:
    with IPA.open("rb") as stream:
        assert sha(stream) == OLD_IPA_SHA
    with zipfile.ZipFile(IPA) as old:
        raw = old.read(PLIST)
        meta = plistlib.loads(raw)
        assert meta["CFBundleShortVersionString"] == "0.11.5" and meta["CFBundleVersion"] == "163.0"
        meta.update(CFBundleShortVersionString="0.11.6", CFBundleVersion="164.0")
        with zipfile.ZipFile(OUT, "x") as new:
            for info in old.infolist():
                item = copy(info)
                if info.filename == PLIST:
                    new.writestr(item, plistlib.dumps(meta, fmt=plistlib.FMT_BINARY if raw.startswith(b"bplist") else plistlib.FMT_XML))
                else:
                    source = FINAL_PACK.open("rb") if info.filename == PCK else old.open(info)
                    with source as inp, new.open(item, "w") as out:
                        shutil.copyfileobj(inp, out, length=1 << 20)
        with zipfile.ZipFile(OUT) as new, new.open(PCK) as in_pack, FINAL_PACK.open("rb") as disk_pack:
            assert new.testzip() is None
            assert plistlib.loads(new.read(PLIST)) == meta
            before = {i.filename: (i.CRC, i.file_size) for i in old.infolist()}
            after = {i.filename: (i.CRC, i.file_size) for i in new.infolist()}
            assert before.keys() == after.keys()
            assert {k for k in before if before[k] != after[k]} == {PCK, PLIST}
            assert sha(in_pack) == sha(disk_pack)
            print("BUNDLE", meta["CFBundleIdentifier"], meta["CFBundleShortVersionString"], meta["CFBundleVersion"])
    with OUT.open("rb") as f:
        print("IPA", OUT.stat().st_size, sha(f))

if __name__ == "__main__":
    import sys
    if sys.argv[1:] == ["pack"]:
        merge()
    elif sys.argv[1:] == ["ipa"]:
        pack_ipa()
    else:
        raise SystemExit("use 'pack' or 'ipa'")
