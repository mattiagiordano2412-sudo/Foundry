#pragma once
#include "pad.h"
#include <stddef.h>
#include "layout_profile.h"
#include "control_policy.h"
#include "design_model.h"
_Static_assert(USM_MAP==7&&USM_CENTER==8&&USM_OPTIONS==9,"signed UI action ABI");
#ifdef USM_LOGIC_MODULES
#include "logic_bridge.h"
#endif
/* Pure rectangle geometry: UIKit and the host tests share the exact hit targets.
   x/y/w/h are the safe landscape viewport in points, not drawable pixels. */
enum {USM_UI_BANK=USM_ACTION_COUNT,USM_UI_TOOLS,USM_UI_WEBZIP,USM_UI_MAX_KEYS=12};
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
/* Project the verified semantic prompt onto the actual visible button. Raw
 * L2 is Web/Feed; the combined Webzip is never lit by raw L2 alone. */
static inline uint32_t usm_ui_prompt_for_key(int key,unsigned live,uint32_t prompt,bool hold){
 bool spider=(live&8u)!=0; /* USM_UI_LIVE_SPIDER below */
 if(spider&&hold&&key==USM_JUMP&&(prompt&(1u<<USM_SWING)))prompt|=1u<<USM_JUMP;
 if(key==USM_UI_WEBZIP){prompt&=~(1u<<USM_ZIP);if(prompt&USM_PROMPT_PAIRED)prompt|=1u<<USM_ZIP;}
 else if(!spider&&(prompt&USM_PROMPT_PAIRED))prompt|=(1u<<USM_ZIP)|(1u<<USM_SWING);
 return prompt;
}
static inline bool usm_ui_suppress(bool loading,bool modal,bool start,bool native,bool direct,bool tools){
 return loading||modal||start||(native&&direct&&!tools);
}
/* True, observed contexts only. Unknown/default preserves all six actions. */
enum {USM_UI_LIVE_SWING=1u,USM_UI_LIVE_ESCAPE=2u,USM_UI_LIVE_COMBAT=4u,USM_UI_LIVE_SPIDER=8u};
static inline bool usm_ui_show_world(int a,unsigned live,bool tools,uint32_t prompt){
 if(a<0||a>=6)return false;
 if(live&USM_UI_LIVE_ESCAPE){
   /* Raw R2 can survive an original or wrapped prompt. With hold-to-swing,
      the actionable target is Jump even while the escape HUD hides the rest. */
   if((live&USM_UI_LIVE_SPIDER)&&mc_active().hold_swing&&a==USM_JUMP&&(prompt&(1u<<USM_SWING)))return true;
   return tools||(prompt&(1u<<a))||((prompt&USM_PROMPT_PAIRED)&&a==USM_ZIP);
 }
 if(live&USM_UI_LIVE_SPIDER){
   if(a==USM_SWING)return !mc_active().hold_swing; // hold Jump when configured
   if(a==USM_JUMP||a==USM_ZIP||a==USM_ACTION)return true;
   return tools||(live&USM_UI_LIVE_COMBAT)||(prompt&(1u<<a));
 }
 if(tools)return true;
 if((prompt&USM_PROMPT_PAIRED)&&(a==USM_ZIP||a==USM_SWING))return true;
 if(prompt&(1u<<a))return true;
 if((live&USM_UI_LIVE_SWING)&&!(live&USM_UI_LIVE_COMBAT)&&(a==USM_PUNCH||a==USM_KICK))return (prompt&((1u<<USM_PUNCH)|(1u<<USM_KICK)))!=0;
 return true;
}
static inline void usm_ui_add_layout_slot(USMUIKey*keys,size_t*n,int action,unsigned slot,float rx,float by,float step,float d,const USMLayoutProfile*p){
 const USMLayoutAction*a=&p->slot[slot];usm_ui_add(keys,n,action,rx-usm_layout_col(a->x)*step,by-(a->y==1000?step:0.f),d);
}
static inline size_t usm_ui_layout_context_profile(USMUIKey *keys,float l,float t,float w,float h,USMTouchMode mode,bool bank,bool tools,uint32_t prompt,unsigned live,const USMLayoutProfile*profile){
 if(!usm_layout_profile_valid(profile))profile=NULL;
 if(!keys||w<380||h<220)return 0;
 size_t n=0;float r=l+w,b=t+h,center=l+w*.5f;
 float s=usm_ui_clamp(h*.145f,44,55),step=s+8,edge=s*.5f+10;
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
 /* Fixed 3×2 cluster: traversal lower, combat/interaction upper. The native
    radar is now moved to top right. No invisible hitboxes or bank switches.
    Only positively observed swing/escape suppress optional actions; actual
    prompt bits always win and unknown context remains fully controllable. */
 (void)bank;
 const int actions[6]={USM_JUMP,USM_SWING,USM_ZIP,USM_PUNCH,USM_KICK,USM_ACTION};
 for(unsigned i=0;i<6;i++){
   int slot=actions[i];bool visible=usm_ui_show_world(slot,live,tools,prompt);
   if(!visible&&profile&&!(live&USM_UI_LIVE_ESCAPE)&&(profile->slot[slot].reveal&live))visible=true;
#ifdef USM_LOGIC_MODULES
   visible=usm_logic_live_context(slot,live,visible,tools||(prompt&(1u<<slot))||(live&USM_UI_LIVE_ESCAPE));
#endif
   if(live&USM_UI_LIVE_SPIDER){
    USMControlPolicy cp=mc_active();
#ifdef USM_UPDATE_ENABLED
    const USMControlPolicy*selected=usm_patch_control_policy();
    if(mc_valid(selected)&&!tools&&!(live&USM_UI_LIVE_ESCAPE)){
      uint32_t force=prompt;if(prompt&USM_PROMPT_PAIRED)force|=MC_ZIP;
      visible=(mc_mask(selected,true,true,live&USM_UI_LIVE_SWING,live&USM_UI_LIVE_COMBAT,false,MC_ALL,force)&(1u<<slot))!=0;
    }
#endif
    if(cp.hold_swing&&slot==USM_SWING)visible=false;
   }
   if((live&USM_UI_LIVE_SPIDER)&&!(live&USM_UI_LIVE_ESCAPE)&&slot==USM_ZIP)visible=true;
   if(!visible)continue;
   int a=slot;if(a==USM_ZIP&&(live&USM_UI_LIVE_SPIDER))a=USM_UI_WEBZIP;
   if(profile)usm_ui_add_layout_slot(keys,&n,a,(unsigned)slot,rx,by,step,s,profile);
   else usm_ui_add(keys,&n,a,rx-(i%3)*step,by-(i/3)*step,s);
 }
 /* Dedicated web zip presses both original triggers. Raw L2 remains available
    separately when original prompt/combat/tool context needs web-shot/feed. */
 bool raw_zip_reveal=profile&&(profile->slot[6].reveal&live);
 if((live&USM_UI_LIVE_SPIDER)&&(tools||((prompt&(1u<<USM_ZIP))!=0)||(live&USM_UI_LIVE_COMBAT)||raw_zip_reveal)&&(!(live&USM_UI_LIVE_ESCAPE)||tools||(prompt&(1u<<USM_ZIP)))){
   if(profile)usm_ui_add_layout_slot(keys,&n,USM_ZIP,6,rx,by,step,s,profile);
   else usm_ui_add(keys,&n,USM_ZIP,rx-3*step,by-step,s);
 }
 return n;
}
static inline size_t usm_ui_layout_context(USMUIKey *keys,float l,float t,float w,float h,USMTouchMode mode,bool bank,bool tools,uint32_t prompt,unsigned live){
#ifdef USM_UPDATE_ENABLED
 size_t n=usm_ui_layout_context_profile(keys,l,t,w,h,mode,bank,tools,prompt,live,usm_patch_layout());
 const USMUIDesign*p=usm_patch_ui_design();
 if(usm_ui_design_valid(p)&&mode==USM_TOUCH_WORLD&&!tools&&w>=380&&h>=220){
   for(unsigned i=0;i<p->quick_count;i++){
     const USMQuickAction*a=&p->quick[i];if(!usm_ui_quick_visible(a,live,tools))continue;
     UIDesignRect box=usm_ui_quick_rect(l,t,w,a->slot);bool ok=box.x>=l&&box.y>=t&&box.x+box.w<=l+w&&box.y+box.h<=t+h;
     for(size_t j=0;j<n&&ok;j++){const USMUIKey*k=&keys[j];if(k->action==a->action||(box.x<k->x+k->w+4&&box.x+box.w+4>k->x&&box.y<k->y+k->h+4&&box.y+box.h+4>k->y))ok=false;}
     if(ok)usm_ui_add(keys,&n,a->action,box.x+24,box.y+24,48);
   }
 }
 return n;
#else
 return usm_ui_layout_context_profile(keys,l,t,w,h,mode,bank,tools,prompt,live,NULL);
#endif
}
static inline size_t usm_ui_layout(USMUIKey *keys,float l,float t,float w,float h,USMTouchMode mode,bool bank,bool tools,uint32_t prompt){
 return usm_ui_layout_context(keys,l,t,w,h,mode,bank,tools,prompt,0);
}

