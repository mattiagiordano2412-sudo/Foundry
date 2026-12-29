#!/usr/bin/env python3
"""Public emulator: narrowly qualify prefix6 MOV + unmarked [sp] word store.
Official compiler witness distinguishes old register value (13) from 313.
No MMIO, OEM data, or other packet semantics added."""
from pathlib import Path
import hashlib
p=Path('crates/pi32v2-emu/src/lib.rs')
s=p.read_text()
assert hashlib.sha256(s.encode()).hexdigest()=='822324099b0a9c918fa1a247287af1aa2452a8cf9c4887c84e57b125b526d6c5'
a='''            if slot.len != 2 || slot.group.parallel || (sh & 0xe088) != 0x4008 || load_dst == mov_src || load_dst == mov_dst {
                return Err(Trap::NoSemantics { addr: insn.addr, text: insn.text() });
            }'''
b='''            let load_ok = (sh & 0xe088) == 0x4008 && load_dst != mov_src && load_dst != mov_dst;
            // Word store to SP+0 observes the old register value and has no GPR write.
            let stack_store_ok = (sh & 0xfff0) == 0x2080;
            if slot.len != 2 || slot.group.parallel || !(load_ok || stack_store_ok) {
                return Err(Trap::Unimplemented { addr: insn.addr, form: "unqualified parallel MOV successor/dependency" });
            }'''
assert s.count(a)==1
p.write_text(s.replace(a,b,1))
print(hashlib.sha256(p.read_bytes()).hexdigest())
