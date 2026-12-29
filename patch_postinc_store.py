#!/usr/bin/env python3
"""Narrow vendor-mode halfword postincrement store semantics; independently
verified official assembler fields and actual C fixture. No device I/O."""
from pathlib import Path
import hashlib
p=Path('crates/pi32v2-emu/src/semext.rs');s=p.read_text()
assert hashlib.sha256(s.encode()).hexdigest()=='fdfa14a392d64e654b0930f6a1d5945c338759c868f34cf2d48a4fb2b149c83a'
a='        .or_else(|| indexed_halfword(hw, m))'
assert s.count(a)==1
s=s.replace(a,a+'\n        .or_else(|| postinc_halfword_store(hw, m))',1)
n='fn indexed_halfword(hw: &[u16; 3], m: &mut dyn Machine) -> Option<Flow> {'
assert s.count(n)==1
f='''// Vendor toolchain: group7 0xedd0 with selector bit0 set is
// h[rB++=even immediate] = rA, not unsigned halfword load.
fn postinc_halfword_store(hw: &[u16; 3], m: &mut dyn Machine) -> Option<Flow> {
    if hw[0] != 0xedd0 || hw[1] & 1 == 0 { return None; }
    let b = hw[1] >> 4;
    let addr = gpr_read(m, b) as u32;
    let value = gpr_read(m, hw[1] >> 12) & 0xffff;
    let inc = (((hw[1] >> 8) & 15) << 4) | (hw[1] & 0x0e);
    m.mem_write(addr, 2, value);
    gpr_write(m, b, addr.wrapping_add(inc as u32) as u64);
    Some(Flow::Next)
}

'''
p.write_text(s.replace(n,f+n,1));print(hashlib.sha256(p.read_bytes()).hexdigest())
