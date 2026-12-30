"""Optional free-roam profile automation variant. Apply only after guard flow integrated."""
def once(s,a,b):
 if s.count(a)!=1:raise ValueError((a[:100],s.count(a)))
 return s.replace(a,b,1)
def hud(s):
 s=once(s,'extern bool usm_mode_can_enter(void),usm_mode_enter(void),usm_mode_restore(void);','extern bool usm_mode_can_enter(void),usm_mode_enter(void),usm_mode_restore(void);\nextern void usm_free_profile_arm(void);')
 s=once(s,'if(usm_mode_enter())vlog("[FREE] sandbox selected; dispatching original New Game\\n");','if(usm_mode_enter()){usm_free_profile_arm();vlog("[FREE] sandbox selected; dispatching original New Game\\n");}')
 s=once(s,'#include "profile_keyboard.h"','#include "profile_keyboard.h"\n#include "free_profile_auto.h"')
 a='/* Title row Options enters native 5a6d70.'
 b='''/* Optional UX: accept only the localized native DEFAULT_PLAYER observed
   in a newly armed sandbox, with unchanged selected glyph and exact original
   name bytes. Feed verified original OK rectangle as a real native tap. */
static FreeProfileAuto free_profile;
#define FREE_PROFILE_OWNER UINT64_C(0x4652454550524f46)
void usm_free_profile_arm(void){if(usm_free_mode_active())free_profile_arm(&free_profile,usm_now_ns());}
void usm_free_profile_tick(void){
 if(free_profile.phase==AUTO_IDLE||free_profile.phase==AUTO_DONE)return;
 uint64_t now=usm_now_ns();bool active=usm_free_mode_active(),stable=active&&profile_game_context();
 uint8_t bytes[8]={0};uint16_t sel=UINT16_MAX;uint32_t actor=0;
 if(stable){uint32_t p=LD32(profile_actor+0xec);if(!title_mem(p,8)||LD32(profile_actor+0xe8)!=8u)stable=false;else{actor=profile_actor;sel=LD16(actor+0x138);for(unsigned i=0;i<8;i++)bytes[i]=LD8(p+i);}}
 pthread_mutex_lock(&profile_key_lock);bool key_idle=profile_keys.count==0;pthread_mutex_unlock(&profile_key_lock);
 USMNativeMsg pending;bool idle=key_idle&&!usm_pad_native_pointer_peek(&pending,0,0,0,false);
 FreeProfileAction action=free_profile_tick(&free_profile,now,active,stable,actor,sel,bytes,idle);
 if(action==AUTO_NONE)return;
 bool ok=false;uint32_t ms=(uint32_t)(now/1000000ull);
 if(action==AUTO_POINTER_CANCEL){
   usm_pad_native_pointer_finish(FREE_PROFILE_OWNER,.5f,374.f/480.f,false,ms);
 }else{
   int32_t x=320,y=374;
   bool hit=active&&stable&&usm_profile_map_cursor(&x,&y)&&x>=0&&y>=0;
   if(action==AUTO_POINTER_DOWN&&hit){ok=usm_pad_native_pointer_begin(FREE_PROFILE_OWNER,.5f,374.f/480.f,ms);if(ok)vlog("[FREE] exact original DEFAULT_PLAYER verified; native OK down queued\\n");}
   else if(action==AUTO_POINTER_UP){
      ok=usm_pad_native_pointer_finish(FREE_PROFILE_OWNER,.5f,374.f/480.f,hit,ms)&&hit;
      if(ok)vlog("[FREE] exact original DEFAULT_PLAYER verified; native OK up queued\\n");
   }
 }
 free_profile_action_result(&free_profile,action,ok,now);
}
'''
 return once(s,a,b+a)
def user32(s):
 return once(s,'usm_free_title_tick();','usm_free_title_tick();extern void usm_free_profile_tick(void);usm_free_profile_tick();')
def friendly_exit(s):
 a='void usm_exit_process(void){terminate_thread("Game session ended. Restart the app before launching again.");}'
 b='''void usm_exit_process(void){
    /* Native Exit Game ends the guest. The process cannot safely reinitialize
       it; give a clear reopen instruction, not a fake restart or fatal error. */
    terminate_thread(usm_free_mode_active()?"Free Roam ended.":"Game session ended. Restart the app before launching again.");
}'''
 return once(once(s,a,b),'#include "android_platform.h"','#include "android_platform.h"\n#include "freeroam_session_mode.h"')
