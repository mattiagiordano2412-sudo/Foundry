from pathlib import Path
import hashlib,json,sys
root=Path(__file__).resolve().parent.parent;over=root/'r11-overrides';phase=sys.argv[1];assert phase in ('pre','post')
for x in json.loads((over/'manifest.json').read_text()):
 if x['phase']!=phase:continue
 p=over/phase/x['path'];data=p.read_bytes();assert hashlib.sha256(data).hexdigest()==x['sha256'];q=root/x['path'];q.parent.mkdir(parents=True,exist_ok=True);q.write_bytes(data)
print('R11 exact source overlays:',phase)
