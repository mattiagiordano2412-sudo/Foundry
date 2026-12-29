#include <assert.h>
#include <stdio.h>
#include <stdint.h>
#include "pad.h"
#define B(n) (UINT64_C(1)<<(n))
#define A(n) (UINT32_C(1)<<(n))
static uint64_t sample(void){return usm_pad_guest_snapshot(0,true).buttons;}
static void tick(void){usm_pad_guest_frame();}
static void tap(uint64_t owner,USMAction a){usm_pad_button(owner,a,true);usm_pad_release(owner);}
int main(void){
 usm_pad_reset();tap(1,USM_JUMP);
 assert(!usm_pad_snapshot().buttons);assert(usm_pad_guest_snapshot(0,false).buttons==B(1));assert(sample()==B(1));assert(sample()==B(1));tick();assert(!sample());
 usm_pad_reset();tap(2,USM_PUNCH);tap(3,USM_PUNCH);
 assert(sample()==B(3));tick();assert(!sample());tick();assert(sample()==B(3));tick();assert(!sample());
 usm_pad_reset();tap(4,USM_ZIP);tap(5,USM_SWING);tap(6,USM_ZIP);
 assert(sample()==B(6));tick();assert(sample()==B(7));tick();assert(sample()==B(6));tick();assert(!sample());
 usm_pad_reset();usm_pad_buttons(7,A(USM_ZIP)|A(USM_SWING),true);usm_pad_release(7);
 assert(sample()==(B(6)|B(7)));tick();assert(!sample());
 usm_pad_reset();usm_pad_button(8,USM_JUMP,true);usm_pad_button(9,USM_JUMP,true);usm_pad_cancel(8);
 assert(sample()==B(1));tick();assert(sample()==B(1));usm_pad_cancel(9);assert(!sample());
 usm_pad_reset();tap(10,USM_KICK);usm_pad_cancel(10);assert(!sample());
 usm_pad_reset();tap(11,USM_KICK);assert(sample()==B(2));usm_pad_cancel(11);assert(!sample());
 usm_pad_reset();tap(12,USM_KICK);usm_pad_context_scene(true,false);assert(!sample());assert(usm_pad_action_allowed(USM_TOUCH_NATIVE_MENU,USM_KICK));assert(usm_pad_action_allowed(USM_TOUCH_NATIVE_MENU,USM_ZIP));
 usm_pad_context_scene(false,false);tap(13,USM_PUNCH);usm_pad_context_movie(true);assert(!sample());usm_pad_context_movie(false);
 tap(14,USM_PUNCH);usm_pad_menu_set_open(true);assert(!sample());usm_pad_menu_set_open(false);
 tap(15,USM_PUNCH);assert(!usm_pad_guest_snapshot(UINT64_MAX,true).buttons);
 usm_pad_reset();for(int i=0;i<20;i++)tap(100+i,USM_PUNCH);
 for(int i=0;i<4;i++){assert(sample()==B(3));tick();assert(!sample());tick();}assert(!sample());
 usm_pad_hero_slot(4);assert(usm_pad_hero_slot_get()==4);usm_pad_hero_slot(99);assert(usm_pad_hero_slot_get()==-1);usm_pad_hero_slot(0);usm_pad_reset();assert(usm_pad_hero_slot_get()==-1);
 puts("edge delivery: bounded queue, stable frame snapshot, repeat separation, atomic chord, alternating triggers, cancellation/multi-owner, context/expiry/hero telemetry passed");
}
