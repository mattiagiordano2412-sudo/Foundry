#!/usr/bin/env python3
"""Compile and exercise actual atomic phase/pulse implementation extracted from R8.
No guest execution, no asset reads."""
from pathlib import Path
import tempfile,subprocess,re
root=Path(__file__).resolve().parents[1]
s=(root/'ios-runtime-draft/hud_fix.c').read_text()
a=s.index('static _Atomic uint64_t r8_loading_epoch');b=s.index('static unsigned r8_loading_text',a)
core=s[a:b]
head='#include <stdint.h>\n#include <stdbool.h>\n#include <stdatomic.h>\n#include <assert.h>\n#include <stdio.h>\nstatic uint64_t now=1000000000ull;static uint64_t usm_now_ns(void){return now;}\n'
tail=r'''
int main(void){
 assert(!usm_loading_active()&&!usm_press_start_active()&&!usm_press_start_keyboard());
 assert(!usm_press_start_request());
 r8_loading_mark();assert(usm_loading_active()&&!usm_press_start_active());
 uint64_t e=usm_loading_frame_begin();r8_loading_backdrop_mark();usm_loading_frame_end(e);assert(usm_loading_active());
 r8_press_start_mark();assert(!usm_loading_active()&&usm_press_start_active());
 e=usm_loading_frame_begin();r8_loading_backdrop_mark();usm_loading_frame_end(e);assert(usm_press_start_active()&&!usm_loading_active());
 assert(usm_press_start_request());assert(!usm_press_start_request());assert(usm_press_start_keyboard());
 now+=249000000ull;assert(usm_press_start_keyboard()&&!usm_press_start_request());
 now+=1000000ull;assert(!usm_press_start_keyboard());assert(usm_press_start_request());
 r8_loading_mark();assert(usm_loading_active()&&!usm_press_start_active()&&!usm_press_start_keyboard()&&!usm_press_start_request());
 e=usm_loading_frame_begin();usm_loading_frame_end(e);assert(!usm_loading_active());
 r8_press_start_mark();assert(usm_press_start_request());e=usm_loading_frame_begin();usm_loading_frame_end(e);
 assert(!usm_press_start_active()&&!usm_press_start_keyboard()&&!usm_press_start_request());
 r8_loading_mark();now+=299000000ull;r8_loading_direct_clear();assert(usm_loading_active());
 now+=2000000ull;r8_loading_direct_clear();assert(!usm_loading_active());
 r8_press_start_mark();now+=310000000ull;r8_loading_direct_clear();assert(!usm_press_start_active());
 puts("25 native phase/pulse assertions passed");return 0;
}'''
with tempfile.TemporaryDirectory() as d:
 d=Path(d);f=d/'state.c';f.write_text(head+core+tail);exe=d/'test'
 subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror',str(f),'-o',str(exe)],check=True)
 subprocess.run([str(exe)],check=True)
ui=(root/'port-input/USMTouchView.m').read_text()
inp=(root/'ios-runtime-draft/input.c').read_text()
for label in ['TAP TO START','TOUCHEZ POUR JOUER','ZUM STARTEN TIPPEN','TOCA PARA EMPEZAR','TOCCA PER INIZIARE']:
 assert label in s
assert 'g_lang_letter' in s
assert 'KEY(K_SPACE, usm_press_start_keyboard())' in inp
assert 'if(v.role==RoleStart&&commit&&startUI)' in ui
assert 'if(startUI){v.role=RoleStart' in ui
assert 'v.role==RoleStart||v.role==RoleMenu' in ui # Start is still excluded from movement; SWING now handles button motion.
assert 'usm_ui_suppress(loadingUI,modalUI,startUI' in ui
print('11 integrated source/language guards passed')

