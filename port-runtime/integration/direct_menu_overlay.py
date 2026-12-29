"""Hide raw gameplay buttons only while a verified original native menu is live."""
def transform(s):
 a='static _Atomic uint64_t usm_touch_menu_seen;'
 assert s.count(a)==1
 s=s.replace(a,a+'''
static _Atomic uint64_t usm_direct_menu_seen;
bool usm_direct_menu_active(void){
 uint64_t now=usm_now_ns(),t=atomic_load(&usm_direct_menu_seen);
 return t&&now>=t&&now-t<350000000ull;
}
''')
 # Place helper after actual frontend publisher, before public take.
 a='bool usm_touch_take_menu(void)'
 assert s.count(a)==1
 s=s.replace(a,'''static void usm_touch_mark_direct_menu(void){
 usm_touch_mark_native_menu();atomic_store(&usm_direct_menu_seen,usm_now_ns());
}
'''+a)
 for mark in (
   'usm_title_actor=a;usm_title_seen=usm_now_ns();usm_touch_mark_native_menu();',
   'atomic_store(&profile_ready,profile_stable(a));atomic_store(&profile_seen,usm_now_ns());usm_touch_mark_native_menu();',
   'static void load_remember(uint32_t a){load_actor=a;load_seen=usm_now_ns();usm_touch_mark_native_menu();}',
 ):
  assert s.count(mark)==1,mark
  s=s.replace(mark,mark.replace('usm_touch_mark_native_menu();','usm_pad_tutorial_forget();usm_touch_mark_direct_menu();'),1)
 mark='if(!pcopt_active(mgr)||!title_mem(c->esp,40)||!title_mem(c->esi,0x54)||LD32(c->esi+0x1c)!=mgr)return;\n usm_touch_mark_native_menu();'
 assert s.count(mark)==1
 s=s.replace(mark,mark.replace('usm_touch_mark_native_menu();','usm_pad_tutorial_forget();usm_touch_mark_direct_menu();'),1)
 return s
