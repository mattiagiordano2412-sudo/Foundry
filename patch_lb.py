#!/usr/bin/env python3
"""Narrow correction to open-source pi32v2 v0.4.0 decoder.
Official compiler disassembly independently confirms high nibble shift=4.
No OEM firmware/ROM modifications. License: Blue Oak 1.0.0, upstream source:
https://github.com/ParkWardRR/pi32v2-toolchain-macos/tree/v0.4.0
"""
import pathlib,json,hashlib
p=pathlib.Path('crates/pi32v2-isa/isa/pi32v2.isa.json')
s=p.read_text();d=json.loads(s)
hits=[f for f in d['forms'] if f.get('src')=={'file':'pi32v2_ins_loadstore.sinc','line':435}]
assert len(hits)==1;f=hits[0];assert f['mnemonic']=='lb'
a=f['actions'][0];assert a['target']=='imm16'
side=a['expr']['Binary']['lhs']['Binary'];assert side=={'op':'Shl','lhs':{'Var':'imm2427'},'rhs':{'Int':8}}
assert a['expr']['Binary']['rhs']=={'Var':'imm1619'}
side['rhs']['Int']=4
i=s.index('"line": 435')
start=s.rindex('"mnemonic": "lb"',0,i)
txt=s[start:i]
k='"Var": "imm2427"'; assert txt.count(k)==1
pos=txt.index(k);offset=txt.index('"Int": 8',pos);assert txt[pos:offset].count('"rhs"')==1
corrected=s[:start+offset]+txt[offset:].replace('"Int": 8','"Int": 4',1)+s[i:]
assert len(s)==len(corrected) and sum(x!=y for x,y in zip(s,corrected))==1
assert json.loads(corrected)==d
p.write_text(corrected)
print('Exactly one byte changed; JSON semantics match narrowly scoped form patch.')
print('old_sha256',hashlib.sha256(s.encode()).hexdigest())
print('new_sha256',hashlib.sha256(corrected.encode()).hexdigest())
