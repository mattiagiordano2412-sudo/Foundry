"""Rebuild the exact release-164 pack from the original release-163 PCK or IPA."""
import hashlib
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile
import build

ROOT = Path(__file__).resolve().parent
EXPECTED = "bc24f17a1ff8f392672db18d57ce8e901e85ae9a9fa95698ffb6f4060b7820cb"
OUT = ROOT / "Unhinged-164.pck"

def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

if len(sys.argv) != 2:
    raise SystemExit("Uso: python3 ricostruisci.py /percorso/gioco-originale-163.pck (oppure IPA 163)")
if OUT.exists():
    if sha(OUT) != EXPECTED:
        raise SystemExit("Esiste già un Unhinged-164.pck diverso: non lo sovrascrivo.")
    print("OK: build 164 esatta già presente", EXPECTED)
    raise SystemExit(0)

source = Path(sys.argv[1]).resolve(strict=True)
with tempfile.TemporaryDirectory(prefix=".unhinged-build-", dir=ROOT) as td:
    tmp = Path(td)
    if zipfile.is_zipfile(source):
        with zipfile.ZipFile(source) as ipa, ipa.open(build.PCK) as packed:
            base = tmp / "163.pck"
            with base.open("xb") as target:
                shutil.copyfileobj(packed, target, 1 << 20)
    else:
        base = source
    observed = sha(base)
    if observed != build.BASE_SHA:
        raise SystemExit(f"Questo PCK non è la base prevista. SHA trovato: {observed}; atteso: {build.BASE_SHA}.")
    if set(build.SCRIPTS.values()) != {"duke_mission.gd","duke_autoload.gd"}:
        raise SystemExit("Mancano gli script originali della build.")
    build.PACK = base
    build.FINAL_PACK = tmp / "164.pck"
    build.merge()
    if sha(build.FINAL_PACK) != EXPECTED:
        raise SystemExit("SHA della 164 diverso: non uso questa ricostruzione.")
    try:
        # Atomic publication without replacing a pre-existing output.
        OUT.hardlink_to(build.FINAL_PACK)
    except FileExistsError:
        raise SystemExit("Il file di destinazione è comparso nel frattempo: non lo sostituisco.")
print("OK: build 164 identica alla IPA rilasciata", EXPECTED)
