"""Publish native front-end context from confirmed draw sites, including the menu's separate loop."""
def transform(s):
 def rep(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
 rep('static _Atomic uint64_t usm_touch_menu_seen;','''static _Atomic uint64_t usm_touch_menu_seen;
static void usm_touch_mark_native_menu(void){
    uint64_t now=usm_now_ns(),prev=atomic_exchange(&usm_touch_menu_seen,now);
    /* Frontend has its own loop, not always f_73ea70. Publish actual observed context.
       No per-widget lock in steady state; the movie state still wins in pad.c. */
    if(!usm_pad_menu_recent(now,prev)||usm_pad_context_mode()==USM_TOUCH_WORLD)
        usm_pad_context_scene(true,false);
}''')
 rep('if(ra==0x6191f3u||ra==0x60c107u)atomic_store(&usm_touch_menu_seen,usm_now_ns());','if(ra==0x6191f3u||ra==0x60c107u)usm_touch_mark_native_menu();')
 rep('usm_title_actor=a;usm_title_seen=usm_now_ns();','usm_title_actor=a;usm_title_seen=usm_now_ns();usm_touch_mark_native_menu();')
 rep('atomic_store(&profile_ready,profile_stable(a));atomic_store(&profile_seen,usm_now_ns());','atomic_store(&profile_ready,profile_stable(a));atomic_store(&profile_seen,usm_now_ns());usm_touch_mark_native_menu();')
 rep('static void load_remember(uint32_t a){load_actor=a;load_seen=usm_now_ns();}','static void load_remember(uint32_t a){load_actor=a;load_seen=usm_now_ns();usm_touch_mark_native_menu();}')
 return s
