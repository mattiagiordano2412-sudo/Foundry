"""Replace only the two Duke module scripts in a verified build 164 PCK."""
from hashlib import file_digest, md5
from pathlib import Path
import struct
import sys
from build import inventory, word_string

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "Unhinged-164.pck"
EXPECTED = "bc24f17a1ff8f392672db18d57ce8e901e85ae9a9fa95698ffb6f4060b7820cb"
SCRIPTS = {
    b"scripts/story/duke_first_job.gd": ROOT / "src/duke_mission.gd",
    b"scripts/story/duke_first_job_autoload.gd": ROOT / "src/duke_autoload.gd",
}

def bytes_at(f, base, entry):
    pos, n, digest, flags = entry
    assert flags == 0
    f.seek(base + pos)
    data = f.read(n)
    assert len(data) == n and md5(data).digest() == digest
    return data

def main():
    if len(sys.argv) != 2:
        raise SystemExit("python3 repack.py NUOVO.pck")
    target = Path(sys.argv[1])
    with BASE.open("rb") as f:
        assert file_digest(f,"sha256").hexdigest() == EXPECTED, "Not the original 164 pack"
        base, toc, original = inventory(f)
        assert SCRIPTS.keys() <= original.keys()
        changed = {}
        for key, file in SCRIPTS.items():
            src = file.read_bytes()
            if src != bytes_at(f, base, original[key]):
                changed[key] = src
        if not changed:
            print("No changes: use the original Unhinged-164.pck.")
            return
        f.seek(0)
        entries = original.copy()
        with target.open("xb") as g:
            left = toc
            while left:
                chunk = f.read(min(left, 1 << 20))
                if not chunk:
                    raise RuntimeError("Unexpected EOF")
                g.write(chunk)
                left -= len(chunk)
            for key, data in changed.items():
                entries[key] = (g.tell() - base, len(data), md5(data).digest(), 0)
                g.write(data)
                g.write(b"\0" * (-g.tell() % 16))
            new_toc = g.tell()
            g.write(struct.pack("<I", len(entries)))
            for key, entry in entries.items():
                g.write(word_string(key + b"\0" * (-len(key) % 4)) + struct.pack("<QQ16sI", *entry))
            g.seek(32)
            g.write(struct.pack("<Q", new_toc))
    with target.open("rb") as f:
        out_base, _, after = inventory(f)
        assert out_base == base and after.keys() == original.keys()
        assert {k for k in after if after[k] != original[k]} == changed.keys()
        for key, data in changed.items():
            assert bytes_at(f, base, after[key]) == data
        f.seek(0)
        print(file_digest(f, "sha256").hexdigest(), target)
if __name__ == "__main__":
    main()
