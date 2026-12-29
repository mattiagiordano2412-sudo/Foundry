#!/usr/bin/env python3
"""Document the measured store defect in existing upstream exhaustive suite.
No test suppression; upstream requires every semantic change to be listed."""
from pathlib import Path
import hashlib
p=Path('crates/pi32v2-emu/src/semext.rs');s=p.read_text()
assert hashlib.sha256(s.encode()).hexdigest()=='a29e68ac57f4516f83921a0a18b721391cd5a7fff603aa60167752e940a4c169'
a='pub static DEFECTS: &[Defect] = &[\n'
assert s.count(a)==1
entry='''    Defect {
        spec_src: "pi32v2_ins_loadstore.sinc:275",
        witness: "d0 ed 83 10",
        spec_says: "lh.z r1, [r8++=0x3]",
        vendor_says: "h[r8++=2] = r1",
        kind: "selector bit zero is set: vendor stores a halfword at the old base, then increments by the even immediate. The spec reads a halfword at base plus the selector-bearing immediate and does not increment.",
    },
'''
p.write_text(s.replace(a,a+entry,1));print(hashlib.sha256(p.read_bytes()).hexdigest())
