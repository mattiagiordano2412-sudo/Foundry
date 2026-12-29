#!/usr/bin/env python3
"""Only a MOV parallel with proven independent short word load; same old-state read semantics as prior LB.Z."""
from pathlib import Path
import hashlib
p=Path('crates/pi32v2-emu/src/lib.rs');s=p.read_text();assert hashlib.sha256(s.encode()).hexdigest()=='d7031abc868e86c784852c4888ff7d895c1ee623e4fddc37b2a4f94e79447df6'
n='''            // Group 2 short LB.Z immediate. Reversing execution is sound
            // only if the load cannot overwrite MOV source or destination.
            let load_ok = (sh & 0xe088) == 0x4008 && load_dst != mov_src && load_dst != mov_dst;'''
assert s.count(n)==1;s=s.replace(n,'''            // Group 2 LB.Z or group 3 LW short immediate. Reversing execution
            // reads old base register (possibly MOV destination), sound only
            // when load destination is independent of both MOV registers.
            let load_ok = ((sh & 0xe088) == 0x4008 || (sh & 0xe088) == 0x6000) && load_dst != mov_src && load_dst != mov_dst;''')
p.write_text(s);print(hashlib.sha256(p.read_bytes()).hexdigest())
