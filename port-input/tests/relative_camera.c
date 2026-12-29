#include "pad.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>
static uint64_t now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (uint64_t)t.tv_sec*1000000000ull+t.tv_nsec;}
int main(void){uint64_t t=now();usm_pad_camera_begin(99);usm_pad_camera_delta(99,1,1,t);USMPad p=usm_pad_guest_snapshot(t,true);assert(p.rx>3500&&p.ry>3500);assert(usm_pad_guest_snapshot(t,true).rx==p.rx);usm_pad_guest_frame();assert(usm_pad_guest_snapshot(t,true).rx==0);usm_pad_guest_frame();for(int i=0;i<10;i++)usm_pad_camera_delta(99,1,-1,t);p=usm_pad_guest_snapshot(t,true);assert(p.rx>12000&&p.ry< -12000);usm_pad_guest_frame();usm_pad_camera_delta(99,-1,0,t);usm_pad_camera_end(99,true);p=usm_pad_guest_snapshot(t,true);assert(p.rx< -3500);usm_pad_guest_frame();usm_pad_camera_begin(77);usm_pad_camera_delta(77,10,0,t);usm_pad_cancel(77);assert(usm_pad_guest_snapshot(t,true).rx==0);usm_pad_guest_frame();usm_pad_camera_begin(77);usm_pad_camera_delta(77,10,0,t);usm_pad_context_movie(true);assert(!usm_pad_guest_snapshot(t,true).rx);puts("Relative look microdrags, repeat reads, release and cancellation pass");}
