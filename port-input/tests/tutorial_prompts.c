#include "../tutorial_prompts.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 char out[1024];
 assert(usm_touch_prompt_rewrite("PRESS ~crossTO CONTINUE",out,sizeof out)&&!strcmp(out,"PRESS JUMP TO CONTINUE"));
 assert(usm_touch_prompt_rewrite("hold ~r2, tap ~l2 + ~cross",out,sizeof out)&&!strcmp(out,"hold SWING, tap ZIP + JUMP"));
 assert(usm_touch_prompt_rewrite("~circle ~square ~triangle",out,sizeof out)&&!strcmp(out,"ACTION PUNCH KICK"));
 assert(usm_touch_prompt_rewrite("LEFT ANALOG STICK / R3 BUTTON / SELECT BUTTON",out,sizeof out)&&!strcmp(out,"MOVE CONTROL / CENTER CAMERA / MAP"));
 assert(usm_touch_prompt_rewrite("LEVETTA ANALOGICA DESTRA %s \\n ~registered2",out,sizeof out)&&!strcmp(out,"CONTROLLO VISUALE %s \\n ~registered2"));
 assert(!usm_touch_prompt_rewrite("unchanged text %s ~registered2",out,sizeof out)&&!strcmp(out,"unchanged text %s ~registered2"));
 assert(!usm_touch_prompt_rewrite("~circle",out,3));
 assert(usm_touch_prompt_rewrite("~both_lr ~updown",out,sizeof out)&&!strcmp(out,"ZIP / SWING MOVE UP/DOWN"));
 puts("Touch prompts: button tokens, movement, camera, map, Italian labels, format preservation and bounded output PASS");
}

