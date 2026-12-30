"""Encode unsigned ID14 UUI1 payload. Existing signed pack authenticates it."""
import json,struct,sys
from pathlib import Path
p=json.loads(Path(sys.argv[1]).read_text())
fields=('rows','row_top','row_height','row_left','row_right','value_left','prev_right','next_left','font','home','back','theme')
if set(p)!=set(fields)|{'tabs','quick'}:raise ValueError('unknown/missing fields')
a=[p[k] for k in fields];tabs=p['tabs'];quick=p['quick']
if len(tabs)!=5 or sorted(tabs)!=list(range(5)) or len(quick)>3:raise ValueError('tabs/quick')
for k in quick:
 if set(k)!={'action','slot','reveal'}:raise ValueError('wrong quick record')
q=[v for item in quick for v in (item['action'],item['slot'],item['reveal'])]
v=a+tabs+[len(quick)]+q+[0]*(9-len(q))+[0]
if len(v)!=28 or any(type(x) is not int or not 0<=x<=65535 for x in v):raise ValueError('invalid field')
Path(sys.argv[2]).write_bytes(b'UUI1'+struct.pack('<HH28H',1,0,*v))
