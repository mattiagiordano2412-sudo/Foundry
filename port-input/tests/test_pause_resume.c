#include "pad.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>
static uint64_t now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (uint64_t)t.tv_sec*1000000000+t.tv_nsec;}
static void seen(uint64_t a){usm_pad_pause_resume_seen(a,now());}
static int pulse(void){usm_pad_guest_frame();return !!(usm_pad_guest_snapshot(now(),true).buttons&(1ull<<10));}
int main(void){
 usm_pad_context_scene(true,false);seen(1);
 assert(usm_pad_native_pointer_begin(1,.5,.92,1));
 assert(usm_pad_native_pointer_finish(1,.5,.92,true,2));
 assert(pulse());assert(!pulse());assert(!pulse());
 seen(1);assert(usm_pad_native_pointer_begin(2,.5,.92,1));assert(usm_pad_native_pointer_finish(2,.5,.92,false,2));assert(!pulse());
 seen(1);assert(usm_pad_native_pointer_begin(3,.5,.92,1));assert(usm_pad_native_pointer_move(3,.5,.6,1));assert(usm_pad_native_pointer_move(3,.5,.92,2));assert(usm_pad_native_pointer_finish(3,.5,.92,true,3));assert(!pulse());
 seen(1);assert(usm_pad_native_pointer_begin(4,.5,.92,1));usm_pad_pause_resume_clear();assert(!usm_pad_native_pointer_finish(4,.5,.92,true,2));assert(!pulse());
 seen(1);assert(usm_pad_native_pointer_begin(5,.5,.92,1));seen(2);assert(!usm_pad_native_pointer_finish(5,.5,.92,true,2));assert(!pulse());
 seen(1);assert(usm_pad_native_pointer_begin(6,.5,.92,1));usm_pad_context_scene(false,false);assert(!usm_pad_native_pointer_finish(6,.5,.92,true,2));assert(!pulse());
 usm_pad_context_scene(true,false);seen(1);assert(usm_pad_native_pointer_begin(7,.5,.92,1));usm_pad_cancel(7);assert(!usm_pad_native_pointer_finish(7,.5,.92,true,2));assert(!pulse());
 seen(1);assert(usm_pad_native_pointer_begin(8,.5,.5,1));assert(usm_pad_native_pointer_finish(8,.5,.5,true,2));assert(!pulse());
 usm_pad_reset();usm_pad_context_scene(true,false);seen(1);assert(usm_pad_native_pointer_begin(9,.5,.92,1));assert(!usm_pad_native_pointer_begin(10,.5,.92,1));assert(usm_pad_native_pointer_finish(9,.5,.92,true,2));assert(pulse());assert(!pulse());
 puts("PASS native footer one bounded pause edge; cancellation, outside move, actor change, context, reset, owner exclusivity");
}
