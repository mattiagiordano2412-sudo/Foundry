"""Route iPhone native-menu touches through the original 32-bit Windows message pump.
No guest pointers are invented: RegisterClass already captured the real window procedure.
"""
def transform(s):
 def once(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a))
  s=s.replace(a,b)
 once('#include "options_menu.h"','#include "options_menu.h"\n#include "pad.h"')
 once('#define HWND_MAIN 0x2000u\n#define SCREEN_W 640\n#define SCREEN_H 480','#define HWND_MAIN USM_NATIVE_HWND\n#define SCREEN_W USM_NATIVE_CLIENT_W\n#define SCREEN_H USM_NATIVE_CLIENT_H')
 once('static void PeekMessageA_(Ctx* c) { c->eax = 0; }  /* no messages, ever */','''/* Standard Win32 x86 MSG: hwnd, message, wParam, lParam, time, POINT{x,y}. */
static void PeekMessageA_(Ctx* c) {
    uint32_t out=ARG(0); USMNativeMsg m;
    if(!out||!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),(ARG(4)&1u)!=0)){c->eax=0;return;}
    ST32(out,m.hwnd);ST32(out+4,m.message);ST32(out+8,m.wparam);ST32(out+12,m.lparam);
    ST32(out+16,m.time);ST32(out+20,(uint32_t)m.x);ST32(out+24,(uint32_t)m.y);c->eax=1;
}
static void DispatchMessageA_(Ctx* c) {
    uint32_t p=ARG(0);c->eax=0;
    if(!p||!g_wndproc||!usm_pad_native_pointer_enabled()||LD32(p)!=HWND_MAIN)return;
    uint32_t msg=LD32(p+4);
    if(msg!=USM_WM_MOUSEMOVE&&msg!=USM_WM_LBUTTONDOWN&&msg!=USM_WM_LBUTTONUP)return;
    uint32_t a[4]={HWND_MAIN,msg,LD32(p+8),LD32(p+12)};
    c->eax=guest_call(g_wndproc,4,a);
}''')
 once('static void GetCursorPos_(Ctx* c) { ST32(ARG(0), SCREEN_W / 2), ST32(ARG(0) + 4, SCREEN_H / 2); c->eax = 1; }','''static void GetCursorPos_(Ctx* c) {
    int32_t x=SCREEN_W/2,y=SCREEN_H/2;uint32_t out=ARG(0);
    if(!out){c->eax=0;return;}
    usm_pad_native_pointer_cursor(&x,&y);ST32(out,(uint32_t)x);ST32(out+4,(uint32_t)y);c->eax=1;
}''')
 once('{"DispatchMessageA", Zero_}','{"DispatchMessageA", DispatchMessageA_}')
 return s

