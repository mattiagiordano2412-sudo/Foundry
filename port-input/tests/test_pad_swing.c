#include "pad.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 usm_pad_reset();usm_pad_context_scene(false,false);assert(!usm_pad_actual_swing());
 usm_pad_button(1,USM_SWING,true);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);assert(usm_pad_actual_swing());
 usm_pad_observe_swing(-1);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);usm_pad_context_scene(true,false);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);assert(!usm_pad_actual_swing());
 usm_pad_context_scene(false,false);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);usm_pad_menu_set_open(true);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);usm_pad_menu_set_open(false);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);usm_pad_context_movie(true);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);usm_pad_context_movie(false);assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(1);usm_pad_reset();assert(!usm_pad_actual_swing());
 usm_pad_observe_swing(0);assert(!usm_pad_actual_swing());
 puts("13 pad live-context reset checks PASS");
}
