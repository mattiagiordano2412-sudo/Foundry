"""Read-only original swing observation for contextual opacity only.
No game writes, hitbox changes, input restriction, or guessed hero activity."""
def one(s,a,b):
 assert s.count(a)==1,(a,s.count(a))
 return s.replace(a,b)
def fps(s):
 a='extern bool usm_touch_take_menu(void);'
 s=one(s,a,'''#include "hero_motion.h"
static int usm_actual_swing_observe(void){
    if(!usm_hero_span(0x95c770u,4))return -1;
    uint32_t world=LD32(0x95c770u);if(!usm_hero_span(world,0x234))return -1;
    uint32_t hero=LD32(world+0x230u);if(!usm_hero_span(hero,0x90))return -1;
    uint32_t info=LD32(hero+0x8cu);if(!usm_hero_span(info,0x424))return -1;
    uint32_t vt=LD32(info);if(vt!=0x87ead8u||!usm_hero_span(vt+0x44u,4))return -1;
    return usm_motion_classify(vt,LD32(vt+0x44u),LD32(info+0x420u),LD32(info+0x0cu));
}
'''+a)
 a='    usm_pad_hero_slot(slot);'
 s=one(s,a,a+'''
    /* Actual original motion, not whether the user happens to hold a raw trigger. */
    extern bool usm_loading_active(void),usm_tutorial_pointer_active(void),usm_direct_menu_active(void);
    bool motion_scene=normal_world_render&&usm_pad_context_mode()==USM_TOUCH_WORLD&&
      !LD8(0x96ff99u)&&!LD8(0x96ff9au)&&!usm_pad_menu_is_open()&&
      !usm_loading_active()&&!usm_tutorial_pointer_active()&&!usm_direct_menu_active();
    usm_pad_observe_swing(motion_scene?usm_actual_swing_observe():-1);
''')
 return s
def pad_h(s):
 a='int usm_pad_hero_slot_get(void);'
 return one(s,a,a+'\n/* Read-only original traversal state; affects visual emphasis only. */\nvoid usm_pad_observe_swing(int state);\nbool usm_pad_actual_swing(void);')
def pad_c(s):
 a='static int hero_slot=-1;'
 s=one(s,a,'#include "hero_motion.h"\n'+a+'\nstatic int swing_state=-1;static uint64_t swing_seen;')
 a='static void clear_edges_locked(void){'
 s=one(s,a,a+'swing_state=-1;swing_seen=0;')
 a='int usm_pad_hero_slot_get(void){pthread_mutex_lock(&lock);int s=hero_slot;pthread_mutex_unlock(&lock);return s;}'
 return one(s,a,a+'''
void usm_pad_observe_swing(int state){
 pthread_mutex_lock(&lock);
 if(touch_mode==USM_TOUCH_WORLD&&!menu_open&&(state==0||state==1)){swing_state=state;swing_seen=clock_ns();}
 else{swing_state=-1;swing_seen=0;}
 pthread_mutex_unlock(&lock);
}
bool usm_pad_actual_swing(void){
 pthread_mutex_lock(&lock);
 bool actual=touch_mode==USM_TOUCH_WORLD&&!menu_open&&swing_state==1&&usm_motion_fresh(clock_ns(),swing_seen);
 pthread_mutex_unlock(&lock);return actual;
}
''')
def touch(s):
 a='BOOL menuShown,directUI,loadingUI,modalUI,startUI,cameraFromSwing;'
 s=one(s,a,'BOOL menuShown,directUI,loadingUI,modalUI,startUI,cameraFromSwing,actualSwing;')
 a=' uint32_t p=usm_pad_prompt_at(now);'
 s=one(s,a,''' BOOL actual=!m&&!loading&&!modal&&!start&&c==USM_TOUCH_WORLD&&usm_pad_actual_swing();
 if(actual!=actualSwing){actualSwing=actual;[self setNeedsDisplay];}
'''+a)
 a='  BOOL world=contextMode==USM_TOUCH_WORLD,swinging=NO;\n  if(world)for(USMTouchToken*v in tokens.objectEnumerator)if(v.role==RoleButton&&v.action==USM_SWING){swinging=YES;break;}'
 return one(s,a,'  BOOL world=contextMode==USM_TOUCH_WORLD,swinging=world&&actualSwing;')
