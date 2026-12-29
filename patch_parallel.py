#!/usr/bin/env python3
"""Narrow public emulator prefix6 MOV + unmarked LB.Z slot fix.
See public upstream SLEIGH parainst wrapper delayslot(1) and independent official compiler C fixture.
Do not infer other parallel packet semantics; reject dependency hazards."""
import pathlib,hashlib
p=pathlib.Path('crates/pi32v2-emu/src/lib.rs');s=p.read_text()
anchor='        // The carry has to be computed from the operands as they are *now*:'
assert s.count(anchor)==1
addition='''        // The upstream parainst wrapper has delayslot(1). The generic
        // generated form body omits it. Only the independently compiler-
        // corroborated prefix6 MOV + short unmarked LB.Z pair is handled.
        let hw0 = insn.halfwords()[0];
        if insn.group.parallel && insn.group.index == 0 && insn.len == 2 && (hw0 & 0x1f00) == 0x1600 {
            let slot = self.fetch(next)?;
            let sh = slot.halfwords()[0];
            let mov_src = (hw0 >> 4) & 15;
            let mov_dst = hw0 & 15;
            let load_dst = sh & 7;
            // Group 2 short LB.Z immediate. Reversing execution is sound
            // only if the load cannot overwrite MOV source or destination.
            if slot.len != 2 || slot.group.parallel || (sh & 0xe088) != 0x4008 || load_dst == mov_src || load_dst == mov_dst {
                return Err(Trap::NoSemantics { addr: insn.addr, text: insn.text() });
            }
            self.delay_slot(1);
            if self.pending.is_some() {
                return self.finish(&insn, Flow::Next, next);
            }
        }
'''
s2=s.replace(anchor,addition+anchor,1)
assert s2.replace(addition,'',1)==s
p.write_text(s2)
print('Narrow prefix6 MOV/LB.Z wrapper patch applied')
print('old_sha256',hashlib.sha256(s.encode()).hexdigest())
print('new_sha256',hashlib.sha256(s2.encode()).hexdigest())
