import hashlib, os, shutil, subprocess, sys, tempfile
from pathlib import Path
pck = Path(sys.argv[1]).resolve(strict=True)
with pck.open("rb") as f:
    digest = hashlib.file_digest(f, "sha256").hexdigest()
assert digest == "11a179fdc78e5d274ffeb5ec5a0c316a4d5277e10330a9f08a0d0bd1daef3262", f"PCK non corrispondente alla 163: {digest}"
godot = shutil.which(os.environ.get("GODOT", "godot")) or shutil.which("godot4")
if godot is None:
    raise SystemExit("Installare Godot 4.7.2, oppure indicarne il percorso con GODOT.")
with tempfile.TemporaryDirectory(prefix="duke163-") as home:
    env = os.environ.copy()
    for key in ("DATA", "CACHE", "CONFIG"):
        val = Path(home, key.lower())
        val.mkdir()
        env["XDG_" + key + "_HOME"] = str(val)
    result = subprocess.run([godot, "--headless", "--fixed-fps", "60", "--main-pack", str(pck), "--script", str(Path(__file__).with_name("duke-workbench.gd")), "--", "--island-mobile", "--empty"], env=env, timeout=100)
    sys.exit(result.returncode)
