#include "pad.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>
static uint64_t now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (uint64_t)t.tv_sec*1000000000+t.tv_nsec;}
int main(void){
 usm_pad_context_scene(false,false);usm_pad_context_movie(false);usm_pad_reset();usm_pad_button(1,USM_SWING,true);usm_pad_buttons(2,(1u<<USM_ZIP)|(1u<<USM_SWING),true);USMPad p=usm_pad_snapshot();assert((p.buttons&((1ull<<6)|(1ull<<7)))==((1ull<<6)|(1ull<<7)));usm_pad_release(2);p=usm_pad_snapshot();assert((p.buttons&(1ull<<7))&&!(p.buttons&(1ull<<6)));usm_pad_cancel(1);usm_pad_reset();usm_pad_buttons(3,(1u<<USM_ZIP)|(1u<<USM_SWING),true);usm_pad_release(3);p=usm_pad_guest_snapshot(now(),true);assert((p.buttons&((1ull<<6)|(1ull<<7)))==((1ull<<6)|(1ull<<7)));usm_pad_guest_frame();p=usm_pad_guest_snapshot(now(),true);assert(!(p.buttons&((1ull<<6)|(1ull<<7))));puts("Dedicated Web Zip atomic original L+R, quick tap, independent held swing, release PASS");}
