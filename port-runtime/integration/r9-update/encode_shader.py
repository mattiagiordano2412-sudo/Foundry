"""Create unsigned ID12 payload only; normal existing signed pack signs it."""
from pathlib import Path
import argparse,struct
p=argparse.ArgumentParser()
p.add_argument('out');p.add_argument('--post-file');p.add_argument('--framegen-file')
a=p.parse_args()
r=[]
for i,path in enumerate((a.post_file,a.framegen_file),1):
 if path:
  b=Path(path).read_bytes()
  if not 0<len(b)<=4096:raise SystemExit('body length exceeds 4096 bytes')
  b.decode('ascii')
  r.append(struct.pack('<II',i,len(b))+b)
if not r:raise SystemExit('at least one role required')
Path(a.out).write_bytes(b'USMSHD12'+struct.pack('<II',1,len(r))+b''.join(r))
