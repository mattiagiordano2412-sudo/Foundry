"""Frame-bounded mobile edge delivery and HUD slot telemetry, exact source transform."""
def transform(s):
 def exact(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a))
  s=s.replace(a,b)
 exact('#include "usm_android.h"','#include "usm_android.h"\n#include "pad.h"')
 exact('static void pad_state(uint32_t out, uint32_t cb) {\n    poll();','''static void pad_state(uint32_t out, uint32_t cb) {
    poll();
    USMPad edge=usm_pad_guest_snapshot(usm_now_ns(),!options_menu_is_open()&&cb>=58);
    u64 guest_buttons=options_menu_is_open()?0:edge.buttons;''')
 exact('(map[i] && (g_buttons & map[i])) ? 0x80 : 0);','(map[i] && (guest_buttons & map[i])) ? 0x80 : 0);')
 exact('} else if (dev_kind(c) == DEV_PAD) {\n        poll();','''} else if (dev_kind(c) == DEV_PAD) {
        poll();
        USMPad edge=usm_pad_guest_snapshot(usm_now_ns(),!options_menu_is_open()&&!peek&&out&&max>=10&&sz>=16);
        u64 guest_buttons=options_menu_is_open()?0:edge.buttons;''')
 exact('(map[i] && (g_buttons & map[i])) ? 0x80 : 0;','(map[i] && (guest_buttons & map[i])) ? 0x80 : 0;')
 return s

def frame(s):
 a='    usm_pad_context_scene(usm_touch_take_menu(),LD8(0x96feb8+0xe1)||LD8(0x96feb8+0xe2));'
 assert s.count(a)==1
 inc='#include "pad.h"'
 assert s.count(inc)==1
 s=s.replace(inc,inc+'''
#include "android_heap.h"
/* Exact-build HUD slot, read-only observational telemetry. Guest arena bounds
   guard both endpoints; a stale/invalid slot never restricts input. */
static bool usm_hero_span(uint32_t addr,uint32_t len){
    return addr&&len&&addr<0x80000000u&&len<=0x80000000u-addr&&usm_heap_contains(H(addr))&&usm_heap_contains(H(addr+len-1));
}
static int usm_hero_observe(void){
    if(!usm_hero_span(0x937b18u,4))return -1;
    uint32_t root=LD32(0x937b18u);
    if(!usm_hero_span(root,0x10))return -1;
    uint32_t hud=LD32(root+0xc);
    if(!usm_hero_span(hud,0x3c))return -1;
    uint32_t slot=LD32(hud+0x38),count=LD32(hud+0x34);
    if(slot>=6||slot>=count||count>13)return -1;
    uint32_t group=LD32(hud+slot*4);
    return usm_hero_span(group,4)?(int)slot:-1;
}
''')
 return s.replace(a,a+'''
    usm_pad_guest_frame();
    int slot=usm_pad_context_mode()==USM_TOUCH_WORLD?usm_hero_observe():-1;
    static int last_slot=-2;
    usm_pad_hero_slot(slot);
    if(slot!=last_slot){last_slot=slot;vlog("iOS HUD hero slot observation: %d (telemetry only)\\n",slot);}
''')
