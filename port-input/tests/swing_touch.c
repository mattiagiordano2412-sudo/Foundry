#include "pad.h"
#include "swing_drag.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#define R (1ull<<7)
#define NS(x) ((uint64_t)(x)*1000000ull)
static USMPad frame(uint64_t t){usm_pad_guest_frame();return usm_pad_guest_snapshot_ex(t,true,true);}
int main(void){
 float x,y; assert(!usm_swing_drag_delta(6,8,false,false,&x,&y)&&!x&&!y);assert(!usm_swing_drag_delta(12,0,false,false,&x,&y));assert(usm_swing_drag_delta(20,0,false,false,&x,&y)&&fabsf(x-8)<.001f&&!y);assert(usm_swing_drag_delta(9,12,false,false,&x,&y)&&fabsf(x-1.8f)<.001f&&fabsf(y-2.4f)<.001f);assert(usm_swing_drag_delta(2,-3,true,false,&x,&y)&&x==2&&y==-3);assert(!usm_swing_drag_delta(100,0,false,true,&x,&y));assert(!usm_swing_drag_delta(NAN,0,false,false,&x,&y));
 usm_pad_context_scene(false,false);usm_pad_context_movie(false);usm_pad_menu_set_open(false);usm_pad_reset();
 uint64_t t=NS(1000);usm_pad_button(7,USM_SWING,true);usm_pad_stick(8,0,.7f,.5f);USMPad p=frame(t);assert(p.buttons&R&&p.lx>0&&p.ly>0&&!p.rx);
 usm_pad_camera_begin(7);usm_pad_camera_delta(7,8,0,t+NS(16));p=frame(t+NS(16));assert(p.buttons&R&&p.lx>0&&p.rx>0);
 usm_pad_camera_end(7,false);usm_pad_camera_begin(9);usm_pad_camera_delta(9,-8,0,t+NS(32));p=frame(t+NS(32));assert(p.buttons&R&&p.rx<0);
 usm_pad_release(7);usm_pad_camera_delta(9,-5,0,t+NS(48));p=frame(t+NS(48));assert(!(p.buttons&R)&&p.rx<0&&p.lx>0);
 usm_pad_camera_end(9,false);usm_pad_release(8);p=frame(t+NS(64));assert(!p.buttons&&!p.rx&&!p.lx);
 usm_pad_button(7,USM_SWING,true);usm_pad_camera_begin(7);usm_pad_camera_delta(7,8,0,t+NS(80));assert(frame(t+NS(80)).buttons&R);usm_pad_cancel(7);p=usm_pad_guest_snapshot_ex(t+NS(81),true,true);assert(!(p.buttons&R)&&!p.rx);
 usm_pad_button(7,USM_SWING,true);usm_pad_camera_begin(7);usm_pad_camera_delta(7,8,0,t+NS(96));usm_pad_context_movie(true);p=frame(t+NS(96));assert(!(p.buttons&R)&&!p.rx);usm_pad_context_movie(false);
 puts("swing thumb threshold, same-owner hold/look, independent movement, dedicated look priority, release/cancel/transition PASS");return 0;
}
