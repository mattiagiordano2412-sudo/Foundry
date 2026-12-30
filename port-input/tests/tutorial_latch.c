#include <assert.h>
#include <stdio.h>
#include <time.h>
#include "pad.h"
#include "touch_context.h"
#define A(i) (1u<<(i))
static uint64_t now(void){struct timespec t;assert(!clock_gettime(CLOCK_MONOTONIC,&t));return (uint64_t)t.tv_sec*1000000000ull+t.tv_nsec;}
static void modal(uint32_t m){usm_pad_context_scene(true,false);uint64_t t=now();usm_pad_tutorial_seen(t,true);usm_pad_note_tutorial_prompt(m,t);}
static void world(void){usm_pad_context_scene(false,false);}
int main(void){
 assert(usm_touch_tutorial_quoted_mask("PRESS AND HOLD \"JUMP\" TO JUMP")==A(USM_JUMP));
 assert(usm_touch_tutorial_quoted_mask("PRESS \"PUNCH\" TO PUNCH!")==A(USM_PUNCH));
 assert(usm_touch_tutorial_quoted_mask("ALTERNATE \"ZIP\" AND \"SWING\"")==(A(USM_ZIP)|A(USM_SWING)));
 assert(usm_touch_tutorial_quoted_mask("PRESS ZIP AND SWING")==0);
 assert(usm_touch_tutorial_quoted_mask("\"ZIP / SWING\"")==USM_PROMPT_PAIRED);
 assert(usm_touch_tutorial_quoted_mask("\"WEBZIP\"")==USM_PROMPT_PAIRED);
 assert(usm_touch_tutorial_quoted_mask("\"ZIPPER\"")==0);
 usm_pad_reset();world();usm_pad_context_scene(true,false);usm_pad_note_tutorial_prompt(A(USM_ZIP),now());world();assert(!usm_pad_prompt_at(now()));
 usm_pad_reset();modal(A(USM_ZIP));usm_pad_note_tutorial_prompt(A(USM_SWING),now());assert(!usm_pad_prompt_at(now()));world();
 assert(usm_pad_prompt_at(now())==(A(USM_ZIP)|A(USM_SWING)));
 assert(!usm_pad_guest_snapshot(0,true).buttons); /* never fabricates actual input */
 assert(usm_pad_prompt_at(now()+4999000000ull)==(A(USM_ZIP)|A(USM_SWING)));
 assert(!usm_pad_prompt_at(now()+6000000001ull));
 modal(A(USM_ZIP));usm_pad_tutorial_seen(now(),true);usm_pad_note_tutorial_prompt(A(USM_JUMP),now());world();assert(usm_pad_prompt_at(now())==A(USM_JUMP));
 modal(A(USM_PUNCH));usm_pad_tutorial_forget();world();assert(!usm_pad_prompt_at(now()));
 modal(A(USM_KICK));usm_pad_context_movie(true);usm_pad_context_movie(false);world();assert(!usm_pad_prompt_at(now()));
 modal(A(USM_JUMP));usm_pad_reset();world();assert(!usm_pad_prompt_at(now()));
 modal(A(USM_JUMP));usm_pad_menu_set_open(true);usm_pad_menu_set_open(false);world();assert(!usm_pad_prompt_at(now()));
 modal(A(USM_SWING));world();usm_pad_context_scene(true,false);world();assert(!usm_pad_prompt_at(now()));
 modal(USM_PROMPT_PAIRED);world();assert(usm_pad_prompt_at(now())==USM_PROMPT_PAIRED);
 assert(!usm_pad_guest_snapshot(0,true).buttons);
 usm_pad_tutorial_forget();assert(!usm_pad_prompt_at(now()));
 modal(A(USM_JUMP));world();usm_pad_note_prompt(A(USM_ACTION),now());assert(usm_pad_prompt_at(now())==(A(USM_JUMP)|A(USM_ACTION)));
 assert(usm_pad_prompt_at(now()+700000000ull)==A(USM_JUMP));
 puts("Tutorial latch: exact quoted split lines, real modal guard, 6s carry, isolation, expiry, no synthetic input PASS");
}
