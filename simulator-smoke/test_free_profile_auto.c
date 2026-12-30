#include "free_profile_auto.h"
#include <assert.h>
#include <string.h>
#include <stdio.h>
#define M 1000000ull
int main(void){
 FreeProfileAuto a={0};uint8_t b[8]={'S','P','I','D','E','Y',' ',' '};
 free_profile_arm(&a,100*M);assert(free_profile_tick(&a,101*M,false,true,1,0,b,true)==AUTO_NONE&&a.phase==AUTO_DONE);
 free_profile_arm(&a,200*M);assert(free_profile_tick(&a,201*M,true,false,0,0,b,true)==AUTO_NONE);
 assert(free_profile_tick(&a,202*M,true,true,1,0,b,true)==AUTO_NONE);
 assert(free_profile_tick(&a,300*M,true,true,1,0,b,true)==AUTO_NONE);
 assert(free_profile_tick(&a,403*M,true,true,1,0,b,true)==AUTO_POINTER_DOWN);free_profile_action_result(&a,AUTO_POINTER_DOWN,true,403*M);
 assert(free_profile_tick(&a,480*M,true,true,1,0,b,true)==AUTO_NONE);
 assert(free_profile_tick(&a,510*M,true,true,1,0,b,false)==AUTO_NONE);
 assert(free_profile_tick(&a,520*M,true,true,1,0,b,true)==AUTO_POINTER_UP);free_profile_action_result(&a,AUTO_POINTER_UP,true,520*M);assert(a.phase==AUTO_DONE);
 free_profile_arm(&a,1000*M);assert(free_profile_tick(&a,1001*M,true,true,1,1,b,true)==AUTO_NONE&&a.phase==AUTO_DONE);
 b[0]='X';free_profile_arm(&a,2000*M);assert(free_profile_tick(&a,2100*M,true,true,2,0,b,true)==AUTO_NONE&&a.phase==AUTO_DONE);
 memset(b,0,8);free_profile_arm(&a,2200*M);assert(free_profile_tick(&a,2210*M,true,true,1,0,b,true)==AUTO_NONE&&a.phase==AUTO_DONE);
 memcpy(b,"SPIDEY  ",8);free_profile_arm(&a,2400*M);free_profile_tick(&a,2410*M,true,true,1,0,b,true);assert(free_profile_tick(&a,2620*M,true,true,2,0,b,true)==AUTO_NONE&&a.phase==AUTO_DONE);
 a=(FreeProfileAuto){.phase=AUTO_POINTER_HELD,.actor=4,.armed_at=100*M,.last_action=300*M};assert(free_profile_tick(&a,400*M,true,true,9,0,b,true)==AUTO_POINTER_CANCEL);
 a=(FreeProfileAuto){.phase=AUTO_POINTER_HELD,.actor=4,.armed_at=100*M,.last_action=300*M};assert(free_profile_tick(&a,400*M,false,true,4,0,b,true)==AUTO_POINTER_CANCEL);
 puts("Free profile auto: exact original DEFAULT_PLAYER, native confirm, campaign/custom name/unknown locale/edit/actor/context cancellation PASS");
}
