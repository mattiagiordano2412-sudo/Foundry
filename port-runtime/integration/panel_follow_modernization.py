"""Second exact interactive-panel scope, layered on panel_modernization.
Conditional on verified real host replay; no game data embedded.
"""
from panel_modernization import one,hud as first_hud,d3d as first_d3d
def hud(s):
 s=first_hud(s)
 a='void f_77afe0(Ctx*c){'
 b='''/* Actual mini hint draw, independent of geometry reflow measurement. */
static uint32_t panel_mini_actor,panel_mini_mask;
static uint64_t panel_mini_epoch,panel_punchkick_seen;
static void panel_mini_quad(Ctx*c){
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu||LD32(sp+16)!=0x60d1e7u)return;
 uint32_t a=LD32(sp+12);if(!r8_mini_valid(a)||LD32(a+0xb0)!=1||c->esi!=LD32(a+0xa0))return;
 if(a!=panel_mini_actor)panel_punchkick_seen=0;
 panel_mini_actor=a;panel_mini_epoch=usm_now_ns();panel_mini_mask=0;
}
static void panel_mini_text(Ctx*c,uint32_t sp){
 uint64_t now=usm_now_ns(),t=panel_mini_epoch;uint32_t a=panel_mini_actor;
 if(!t||now<t||now-t>=180000000ull||!r8_mini_valid(a)||LD32(a+0xb0)!=1||!title_mem(sp,0x100)||LD32(sp)!=0x617bd8u)return;
 bool chain=false;for(unsigned i=36;i<0x100;i+=4)if(LD32(sp+i)==0x60d435u){chain=true;break;}if(!chain)return;
 uint32_t p=LD32(sp+8);char body[513];unsigned n=0;bool end=false;
 for(;n<sizeof body-1;n++){if(p>UINT32_MAX-n||!title_mem(p+n,1))break;body[n]=(char)LD8(p+n);if(!body[n]){end=true;break;}}
 if(!end||!n)return;
 uint32_t mask=usm_touch_prompt_mask(body)|usm_touch_tutorial_quoted_mask(body);
 panel_mini_mask|=mask;uint32_t pair=(1u<<USM_PUNCH)|(1u<<USM_KICK);
 if(panel_mini_mask&~pair)panel_punchkick_seen=0;
 else if(panel_mini_mask==pair)panel_punchkick_seen=now;
}
bool usm_panel_recent_punchkick(void){uint64_t t=panel_punchkick_seen,n=usm_now_ns();return t&&n>=t&&n-t<=650000000ull;}
'''+a+'\n panel_mini_quad(c);'
 s=one(s,a,b)
 a='void f_779c40(Ctx*c){'
 return one(s,a,a+'\n panel_mini_text(c,c->esp);')
def d3d(s):
 s=first_d3d(s)
 s=one(s,'uint32_t vt=LD32(owner);if(vt!=0x8aa32cu||!panel_default_camera(parent,LD32(0x96f7d4),LD32(actor+0x44),LD32(actor+0x13c)))return 0;',
         'uint32_t vt=LD32(owner);if(vt!=0x8aa32cu)return 0;')
 a='int usm_panel_expand(uint32_t ret,'
 s=one(s,a,'''static bool panel_span(uint32_t p,uint32_t n){
 extern int usm_heap_contains(const void*);
 return p&&n&&p<=0x7fffffffu-n&&usm_heap_contains((const void*)RC_P(p))&&usm_heap_contains((const void*)RC_P(p+n-1));
}
static uint32_t panel_owner_saved,panel_hero_saved,panel_mission_saved;static uint64_t panel_opened;
'''+a)
 a=' bool dead=usm_panel_dead_tutorial_mark();\n return panel_scope_ok('
 s=one(s,a,''' bool dead=usm_panel_dead_tutorial_mark();
 extern bool usm_panel_recent_punchkick(void);
 uint32_t world=LD32(0x95c770),mgr=LD32(0x968518);
 uint32_t hero=panel_span(world,0x234)?LD32(world+0x230):0;
 uint32_t info=panel_span(hero,0x90)?LD32(hero+0x8c):0;
 int type=panel_span(info,0x424)?(int)LD32(info+0x420):-1;
 bool mgr_ok=panel_span(mgr,0x44);uint32_t mission=mgr_ok?LD32(mgr+0x40):0;bool mission_loading=!mgr_ok||LD32(mgr+0x3c)!=0;
 uint64_t now=armTicksToNs(armGetSystemTick());
 bool world_live=usm_pad_context_mode()==USM_TOUCH_WORLD&&!usm_pad_menu_is_open()&&!usm_loading_active()&&!LD8(0x96ff99)&&!LD8(0x96ff9a)&&type==3&&mission&&!mission_loading;
 if(panel_session_retire(now,panel_opened,hero,panel_hero_saved,mission,panel_mission_saved,type))
   {panel_opened=0;panel_owner_saved=panel_hero_saved=panel_mission_saved=0;}

 bool first=world_live&&panel_default_camera(parent,LD32(0x96f7d4),LD32(actor+0x44),LD32(actor+0x13c))&&panel_scope_ok(''')
 a=' (usm_direct_menu_active()||usm_tutorial_pointer_active())&&!dead,dead,LD8(0x96ff99)||LD8(0x96ff9a),usm_pad_hero_slot_get()>=0,x,y,r,b);\n}'
 return one(s,a,a[:-1]+'''
 if(first){panel_opened=now;panel_owner_saved=owner;panel_hero_saved=hero;panel_mission_saved=mission;}
 bool follow=world_live&&panel_default_camera(parent,LD32(0x96f7d4),LD32(actor+0x44),LD32(actor+0x13c))&&LD32(owner+0x2c)==0&&LD8(owner+0x48)==24&&LD8(actor+0x141)==1&&!LD8(actor+0x142)&&
 !usm_direct_menu_active()&&!usm_tutorial_pointer_active()&&panel_follow_rect(x,y,r,b)&&
 panel_follow_context(now,panel_opened,owner,panel_owner_saved,mission,panel_mission_saved,hero,panel_hero_saved,usm_panel_recent_punchkick());
 return first||follow;
}''')
