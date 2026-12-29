#!/usr/bin/env python3
"""Vendor positive immediate doubleword loads/stores; compiler witness verified."""
from pathlib import Path
import hashlib
p=Path('crates/pi32v2-emu/src/semext.rs');s=p.read_text();assert hashlib.sha256(s.encode()).hexdigest()=='5a35ccca346dc0a4292ef507fdb06fa19c9046fbf8d2e0ec55b4b63aadaa81b1'
n='        .or_else(|| indexed_word_scaled(hw, m))\n';assert s.count(n)==1;s=s.replace(n,n+'        .or_else(|| immediate_doubleword(hw, m))\n')
n='fn indexed_halfword(hw: &[u16; 3], m: &mut dyn Machine) -> Option<Flow> {';assert s.count(n)==1
s=s.replace(n,'''// Vendor positive offset register-pair memory operands only, 0..1020.
fn immediate_doubleword(hw: &[u16; 3], m: &mut dyn Machine) -> Option<Flow> {
    if hw[0] & 0xfffc != 0xec50 || hw[1] & 2 != 0 || (hw[1] >> 12) & 1 != 0 { return None; }
    let reg = hw[1] >> 12;
    let base = gpr_read(m, hw[1] >> 4) as u32;
    let off = (((hw[0] & 3) as u32) << 8) | ((((hw[1] >> 8) & 15) as u32) << 4) | ((hw[1] & 12) as u32);
    let addr = base.wrapping_add(off);
    if hw[1] & 1 != 0 {
        let lo = gpr_read(m, reg) & 0xffff_ffff;
        let hi = gpr_read(m, reg + 1) & 0xffff_ffff;
        m.mem_write(addr, 8, lo | (hi << 32));
    } else {
        let v = m.mem_read(addr, 8);
        gpr_write(m, reg, v & 0xffff_ffff);
        gpr_write(m, reg + 1, v >> 32);
    }
    Some(Flow::Next)
}

'''+n)
n='pub static DEFECTS: &[Defect] = &[\n';assert s.count(n)==1
s=s.replace(n,n+'''    Defect {
        spec_src: "pi32v2_ins_loadstore.sinc:109",
        witness: "51 ec 08 09",
        spec_says: "ldw r0_r1, [r0 + 0x10908]",
        vendor_says: "r1_r0 = d[r0+408]",
        kind: "compiler U64 array indexing proves 408-byte offset rather than the specification's widened immediate; preserve both words.",
    },
    Defect {
        spec_src: "pi32v2_ins_loadstore.sinc:470",
        witness: "51 ec 09 29",
        spec_says: "sdw r2_r3, [r0 + 0x10098]",
        vendor_says: "d[r0+408] = r3_r2",
        kind: "compiler U64 array store proves positive 408-byte offset and exactly eight bytes at base+offset.",
    },
''')
p.write_text(s);print(hashlib.sha256(p.read_bytes()).hexdigest())
