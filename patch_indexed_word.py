#!/usr/bin/env python3
"""Narrow independently measured vendor scaled word load/store. No physical I/O."""
from pathlib import Path
import hashlib
p=Path('crates/pi32v2-emu/src/semext.rs');s=p.read_text()
assert hashlib.sha256(s.encode()).hexdigest()=='c64697cb6412d35bf6448c07dda6d9e88c60f769183f025b99ba05352bbe97c2'
n='        .or_else(|| indexed_halfword(hw, m))\n';assert s.count(n)==1
s=s.replace(n,n+'        .or_else(|| indexed_word_scaled(hw, m))\n')
n='fn indexed_halfword(hw: &[u16; 3], m: &mut dyn Machine) -> Option<Flow> {';assert s.count(n)==1
s=s.replace(n,'''// Vendor scaled word accesses. C pointer indexing compiles to these forms.
fn indexed_word_scaled(hw: &[u16; 3], m: &mut dyn Machine) -> Option<Flow> {
    if hw[0] != 0xecd8 { return None; }
    let op = hw[1] & 15;
    if op != 0xa && op != 0xb { return None; }
    let base = gpr_read(m, hw[1] >> 4) as u32;
    let index = gpr_read(m, hw[1] >> 8) as u32;
    let addr = base.wrapping_add(index << 2);
    if op == 0xb {
        let v = gpr_read(m, hw[1] >> 12) & 0xffff_ffff;
        m.mem_write(addr, 4, v);
    } else {
        let v = m.mem_read(addr, 4);
        gpr_write(m, hw[1] >> 12, v);
    }
    Some(Flow::Next)
}

'''+n)
n='pub static DEFECTS: &[Defect] = &[\n';assert s.count(n)==1
s=s.replace(n,n+'''    Defect {
        spec_src: "pi32v2_ins_loadstore.sinc:200",
        witness: "d8 ec 0a 01",
        spec_says: "lw r0, [r0+r1<<2] (semantics parse shift of sum)",
        vendor_says: "r0 = [r0+r1<<2]",
        kind: "compiler pointer indexing requires byte address base + (index << 2); the generated p-code shifts the entire sum.",
    },
    Defect {
        spec_src: "pi32v2_ins_loadstore.sinc:596",
        witness: "d8 ec 0b 21",
        spec_says: "sw r2, [r0+r1<<2] (semantics parse shift of sum)",
        vendor_says: "[r0+r1<<2] = r2",
        kind: "actual C word store requires base + (index << 2), 4 bytes, preserving neighbours.",
    },
''')
p.write_text(s);print(hashlib.sha256(p.read_bytes()).hexdigest())
