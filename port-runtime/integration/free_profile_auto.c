#include "free_profile_auto.h"
#include <string.h>
#define MS 1000000ull
/* Localized native DEFAULT_PLAYER observed in fresh owner English game. 
   Unknown localization or any edited/custom name falls back to manual. */
static const uint8_t placeholder[8]={'S','P','I','D','E','Y',' ',' '};
static bool exact_default(uint16_t selected,const uint8_t b[8]){return b&&selected==0&&!memcmp(b,placeholder,8);}
void free_profile_arm(FreeProfileAuto*a,uint64_t now){
 if(a){*a=(FreeProfileAuto){0};a->phase=AUTO_WAIT_PROFILE;a->armed_at=now;}
}
static FreeProfileAction abandon(FreeProfileAuto*a){bool held=a->phase==AUTO_POINTER_HELD;a->phase=AUTO_DONE;return held?AUTO_POINTER_CANCEL:AUTO_NONE;}
FreeProfileAction free_profile_tick(FreeProfileAuto*a,uint64_t now,bool sandbox,bool stable,uint32_t actor,uint16_t selected,const uint8_t b[8],bool idle){
 if(!a||a->phase==AUTO_IDLE||a->phase==AUTO_DONE)return AUTO_NONE;
 if(!sandbox||now<a->armed_at||now-a->armed_at>15000*MS)return abandon(a);
 if(a->phase==AUTO_WAIT_PROFILE){
   if(!stable||!actor||!idle)return AUTO_NONE;
   if(!exact_default(selected,b))return abandon(a);
   a->actor=actor;a->phase=AUTO_KEYS;a->last_action=now;return AUTO_NONE;
 }
 if(!stable||actor!=a->actor||!exact_default(selected,b))return abandon(a);
 if(a->phase==AUTO_POINTER_HELD){
   if(!idle)return now-a->last_action>1000*MS?abandon(a):AUTO_NONE;
   return now-a->last_action>=100*MS?AUTO_POINTER_UP:AUTO_NONE;
 }
 if(!idle||now-a->last_action<200*MS)return AUTO_NONE;
 return AUTO_POINTER_DOWN;
}
void free_profile_action_result(FreeProfileAuto*a,FreeProfileAction action,bool ok,uint64_t now){
 if(!a||action==AUTO_NONE||action==AUTO_POINTER_CANCEL)return;
 if(!ok){a->phase=AUTO_DONE;return;}
 a->last_action=now;
 if(action==AUTO_POINTER_DOWN)a->phase=AUTO_POINTER_HELD;
 else if(action==AUTO_POINTER_UP)a->phase=AUTO_DONE;
 else a->phase=AUTO_DONE;
}
