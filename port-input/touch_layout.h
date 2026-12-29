#pragma once
#include "pad.h"
#include <stddef.h>
/* Pure rectangle geometry: UIKit and the host tests share the exact hit targets.
   x/y/w/h are the safe landscape viewport in points, not drawable pixels. */
enum {USM_UI_BANK=USM_ACTION_COUNT,USM_UI_TOOLS,USM_UI_MAX_KEYS=12};
typedef struct {int action;float x,y,w,h;} USMUIKey;
static inline float usm_ui_clamp(float x,float a,float b){return x<a?a:x>b?b:x;}
static inline void usm_ui_add(USMUIKey *keys,size_t *n,int a,float cx,float cy,float d){
 if(*n<USM_UI_MAX_KEYS)keys[(*n)++]=(USMUIKey){a,cx-d*.5f,cy-d*.5f,d,d};
}
static inline bool usm_ui_required(uint32_t mask,int action){return (mask&(1u<<action))!=0;}
/* Pure visual policy: all six live actions keep the exact same visible hitboxes.
 * Trusted temporary prompts and held swing reduce distraction, never disable input. */
static inline float usm_ui_opacity(int action,bool active,uint32_t prompt,bool escaping,bool swinging){
 if(active)return 1.f;
 if(action>=USM_PAUSE)return escaping?.42f:.55f;
 if(prompt&(1u<<action))return .96f;
 if(escaping)return (action==USM_ZIP||action==USM_SWING)?.76f:.44f;
 if(swinging)return (action==USM_SWING||action==USM_JUMP||action==USM_ZIP)?.82f:.49f;
 if(prompt)return .52f;
 return .72f;
}
static inline bool usm_ui_suppress(bool loading,bool modal,bool start,bool native,bool direct,bool tools){
 return loading||modal||start||(native&&direct&&!tools);
}
static inline size_t usm_ui_layout(USMUIKey *keys,float l,float t,float w,float h,USMTouchMode mode,bool bank,bool tools,uint32_t prompt){
 if(!keys||w<380||h<220)return 0;
 size_t n=0;float r=l+w,b=t+h,center=l+w*.5f;
 float s=usm_ui_clamp(h*.15f,48,58),step=s+8,edge=s*.5f+8;
 float rx=r-edge,by=b-edge;
 if(mode==USM_TOUCH_CINEMATIC){
  /* PAUSE is the actual tested Bink skip action; no emulator control grid. */
  keys[n++]=(USMUIKey){USM_PAUSE,r-106,b-56,98,48};
  return n;
 }
 usm_ui_add(keys,&n,USM_PAUSE,center+30,t+28,48);
 usm_ui_add(keys,&n,USM_UI_TOOLS,center-30,t+28,48);
 if(mode==USM_TOUCH_NATIVE_MENU){
  /* Direct menu pointer is primary. Explicit fallback drawer preserves old profile,
     editor and modal inputs where touch/keyboard support is still unverified. */
  usm_ui_add(keys,&n,USM_ACTION,rx-step,by,s);
  usm_ui_add(keys,&n,USM_JUMP,rx,by,s);
  if(tools){
   usm_ui_add(keys,&n,USM_MAP,l+28,t+28,48);
   usm_ui_add(keys,&n,USM_OPTIONS,l+84,t+28,48);
   usm_ui_add(keys,&n,USM_PUNCH,rx-step,by-step,s);
   usm_ui_add(keys,&n,USM_KICK,rx,by-step,s);
   usm_ui_add(keys,&n,USM_ZIP,rx-step,by-2*step,s);
   usm_ui_add(keys,&n,USM_SWING,rx,by-2*step,s);
  }
  return n;
 }
 if(tools){
  usm_ui_add(keys,&n,USM_MAP,center-60,t+86,48);
  if(mode==USM_TOUCH_WORLD)usm_ui_add(keys,&n,USM_CENTER,center,t+86,48);
  usm_ui_add(keys,&n,USM_OPTIONS,center+60,t+86,48);
 }
 /* Six independent actions, no banks or arrow. Unknown game state must
    leave inputs accessible; trusted prompt telemetry highlights needed ones. */
 (void)bank;(void)prompt;
 usm_ui_add(keys,&n,USM_JUMP,rx,by,s);
 usm_ui_add(keys,&n,USM_ACTION,rx-step,by,s);
 usm_ui_add(keys,&n,USM_PUNCH,rx-step,by-step,s);
 usm_ui_add(keys,&n,USM_KICK,rx,by-step,s);
 usm_ui_add(keys,&n,USM_ZIP,rx-step,by-2*step,s);
 usm_ui_add(keys,&n,USM_SWING,rx,by-2*step,s);
 return n;
}


