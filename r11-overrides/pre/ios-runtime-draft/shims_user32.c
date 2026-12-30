/* USER32: there is no window on the Vita. The game gets a fake one the size of the screen and an empty message queue. */


#include <stdlib.h>
#include "android_compat.h"
#include "usm_android.h"
#include "options_menu.h"
#include "pad.h"
#include "profile_keyboard.h"

#define S(i) ((char*)H(ARG(i)))
#define HWND_MAIN USM_NATIVE_HWND
#define SCREEN_W USM_NATIVE_CLIENT_W
#define SCREEN_H USM_NATIVE_CLIENT_H

static uint32_t g_wndproc;
static void RegisterClassExA_(Ctx* c) { g_wndproc = LD32(ARG(0) + 8); c->eax = 0xc000; }  /* WNDCLASSEX.lpfnWndProc */
static void RegisterClassA_(Ctx* c) { g_wndproc = LD32(ARG(0) + 4); c->eax = 0xc000; }
static void CreateWindowExA_(Ctx* c) { vlog("CreateWindowEx \"%s\"\n", ARG(2) ? S(2) : ""); c->eax = HWND_MAIN; }
static void DefWindowProcA_(Ctx* c) {
    uint32_t msg = ARG(1);
    if (msg == 0x0010) { /* WM_CLOSE */
        vlog("DefWindowProcA(WM_CLOSE): exiting cleanly\n");
        void reg_flush(void);
        reg_flush();
        options_menu_cleanup();
        svcExitProcess();
    }
    c->eax = 0;
}
static void SendMessageA_(Ctx* c) {
    uint32_t msg = ARG(1);
    if (msg == 0x0010 || msg == 0x0002 || msg == 0x0012) { /* WM_CLOSE, WM_DESTROY, WM_QUIT */
        vlog("SendMessageA(msg=%04x): exiting cleanly\n", msg);
        void reg_flush(void);
        reg_flush();
        options_menu_cleanup();
        svcExitProcess();
    }
    c->eax = 0;
}
/* Standard Win32 x86 MSG: hwnd, message, wParam, lParam, time, POINT{x,y}. */
static void PeekMessageA_(Ctx* c) {
    uint32_t out=ARG(0); USMNativeMsg m;
    extern void usm_free_title_tick(void);extern void usm_free_title_event(unsigned,int32_t,int32_t);usm_free_title_tick();extern void usm_free_profile_tick(void);usm_free_profile_tick();
#if defined(USM_DUO_EXPERIMENTAL) && USM_DUO_EXPERIMENTAL
    extern bool usm_duo_confirm_tick(Ctx*);if(usm_duo_confirm_tick(c)){c->eax=0;return;}
#endif
    extern bool usm_title_defer_up(void);
    bool remove=(ARG(4)&1u)!=0;
    if(!out){c->eax=0;return;}
    extern bool usm_profile_native_back_tick(Ctx*);
    if(usm_profile_native_back_tick(c)){c->eax=0;return;}
    bool key=usm_pad_native_pointer_enabled()&&usm_profile_key_peek(&m,ARG(1),ARG(2),ARG(3),false);
    if(!key&&!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),false)){c->eax=0;return;}
    extern bool usm_load_defer_up(void);
    if(!key&&m.message==USM_WM_LBUTTONUP&&(usm_title_defer_up()||usm_load_defer_up())){c->eax=0;return;}
    if(remove&&!(key?usm_profile_key_peek(&m,ARG(1),ARG(2),ARG(3),true):usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),true))){c->eax=0;return;}
    extern int usm_pc_options_touch_route(unsigned,int32_t,int32_t);
    extern void options_menu_open_touch_controls(void);
    extern bool usm_pc_options_native_back(Ctx*);
    if(remove&&!key){
        int route=usm_pc_options_touch_route(m.message,m.x,m.y);
        if(route==2){options_menu_open_touch_controls();c->eax=0;return;}
        if(route==1){c->eax=0;return;}
        if(route==3){usm_pc_options_native_back(c);c->eax=0;return;}
    }
    if(remove&&!key)usm_free_title_event(m.message,m.x,m.y);
    extern bool usm_pc_options_map_cursor(int32_t*,int32_t*);
    if(m.message!=USM_WM_KEYUP&&usm_pc_options_map_cursor(&m.x,&m.y))m.lparam=usm_native_lparam(m.x,m.y);
    ST32(out,m.hwnd);ST32(out+4,m.message);ST32(out+8,m.wparam);ST32(out+12,m.lparam);
    ST32(out+16,m.time);ST32(out+20,(uint32_t)m.x);ST32(out+24,(uint32_t)m.y);c->eax=1;
}
static void DispatchMessageA_(Ctx* c) {
    uint32_t p=ARG(0);c->eax=0;
    if(!p||!g_wndproc||!usm_pad_native_pointer_enabled()||LD32(p)!=HWND_MAIN)return;
    uint32_t msg=LD32(p+4);
    if(msg==USM_WM_KEYUP){if(!usm_profile_key_dispatch_allowed(LD32(p+8)))return;}else if(msg!=USM_WM_MOUSEMOVE&&msg!=USM_WM_LBUTTONDOWN&&msg!=USM_WM_LBUTTONUP)return;
    uint32_t a[4]={HWND_MAIN,msg,LD32(p+8),LD32(p+12)};
    c->eax=guest_call(g_wndproc,4,a);
}
static void GetMessageA_(Ctx* c) { svcSleepThread(1000 * 1000ull); c->eax = 1; memset(H(ARG(0)), 0, 28); }
static void GetSystemMetrics_(Ctx* c) { c->eax = ARG(0) == 0 ? SCREEN_W : ARG(0) == 1 ? SCREEN_H : 0; }
static void GetClientRect_(Ctx* c) { uint32_t r[4] = {0, 0, SCREEN_W, SCREEN_H}; memcpy(H(ARG(1)), r, 16); c->eax = 1; }
static void GetWindowRect_(Ctx* c) { GetClientRect_(c); }
static void ClientToScreen_(Ctx* c) { c->eax = 1; }
static void True_(Ctx* c) { c->eax = 1; }
static void Zero_(Ctx* c) { c->eax = 0; }
static void GetKeyboardState_(Ctx* c) { memset(H(ARG(0)), 0, 256); c->eax = 1; }
static void MessageBoxA_(Ctx* c) { vlog("MessageBox \"%s\": %s\n", ARG(2) ? S(2) : "", ARG(1) ? S(1) : ""); c->eax = 1; }  /* IDOK */
static void GetForegroundWindow_(Ctx* c) { c->eax = HWND_MAIN; }

/* Showing the window activates the app, as on Windows: the game's main loop waits until its window procedure has
   seen WM_ACTIVATEAPP(TRUE) (flag 0x965bf9, which starts at 0). */
static void ShowWindow_(Ctx* c) {
    static int sent;
    if (!sent && g_wndproc) {
        sent = 1;
        static const uint32_t msgs[][2] = {{0x1c, 1}, {0x06, 1}, {0x07, 0}};  /* ACTIVATEAPP, ACTIVATE(WA_ACTIVE), SETFOCUS */
        for (unsigned i = 0; i < 3; i++) {
            uint32_t a[4] = {HWND_MAIN, msgs[i][0], msgs[i][1], 0};
            guest_call(g_wndproc, 4, a);
        }
        vlog("window shown: sent WM_ACTIVATEAPP to the game\n");
    }
    c->eax = 1;
}
static void GetCursorPos_(Ctx* c) {
    int32_t x=SCREEN_W/2,y=SCREEN_H/2;uint32_t out=ARG(0);
    if(!out){c->eax=0;return;}
    extern bool usm_title_map_cursor(int32_t*,int32_t*);
    extern bool usm_pc_options_map_cursor(int32_t*,int32_t*);
    extern bool usm_load_map_cursor(int32_t*,int32_t*);
    extern bool usm_tutorial_map_cursor(int32_t*,int32_t*);
    extern bool usm_pause_map_cursor(int32_t*,int32_t*);
    if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_tutorial_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y)&&!usm_load_map_cursor(&x,&y)&&!usm_pause_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);ST32(out,(uint32_t)x);ST32(out+4,(uint32_t)y);c->eax=1;
}
static void PtInRect_(Ctx* c) {  /* (rect*, POINT by value: x, y) */
    int32_t x = (int32_t)ARG(1), y = (int32_t)ARG(2), l = (int32_t)LD32(ARG(0)), t = (int32_t)LD32(ARG(0) + 4);
    c->eax = x >= l && x < (int32_t)LD32(ARG(0) + 8) && y >= t && y < (int32_t)LD32(ARG(0) + 12);
}
static void Hwnd_(Ctx* c) { c->eax = HWND_MAIN; }
static void DestroyWindow_(Ctx* c) {
    vlog("DestroyWindow called: exiting cleanly\n");
    void reg_flush(void);
    reg_flush();
    options_menu_cleanup();
    svcExitProcess();
}
static void PostQuitMessage_(Ctx* c) {
    vlog("PostQuitMessage(%d) called: exiting cleanly\n", (int)ARG(0));
    void reg_flush(void);
    reg_flush();
    options_menu_cleanup();
    svcExitProcess();
}

const ShimDef shims_user32[] = {
    {"GetCursorPos", GetCursorPos_}, {"PtInRect", PtInRect_}, {"IsWindow", True_}, {"GetAsyncKeyState", Zero_},
    {"ClipCursor", True_}, {"SetCursor", Zero_}, {"GetFocus", Hwnd_}, {"GetDesktopWindow", Hwnd_}, {"GetDC", Hwnd_},
    {"UnregisterClassA", True_}, {"MoveWindow", True_}, {"SetWindowTextA", True_}, {"SetForegroundWindow", True_},
    {"ValidateRect", True_}, {"SendMessageA", SendMessageA_}, {"IsDialogMessage", Zero_}, {"IsDialogMessageA", Zero_},
    {"RegisterClassExA", RegisterClassExA_}, {"RegisterClassA", RegisterClassA_}, {"CreateWindowExA", CreateWindowExA_},
    {"DefWindowProcA", DefWindowProcA_}, {"PeekMessageA", PeekMessageA_}, {"GetMessageA", GetMessageA_},
    {"GetSystemMetrics", GetSystemMetrics_}, {"GetClientRect", GetClientRect_}, {"GetWindowRect", GetWindowRect_},
    {"ClientToScreen", ClientToScreen_}, {"ShowWindow", ShowWindow_}, {"UpdateWindow", True_}, {"SetWindowPos", True_},
    {"SetCursorPos", True_}, {"ShowCursor", Zero_}, {"SystemParametersInfoA", True_}, {"LoadIconA", True_},
    {"LoadCursorA", True_}, {"TranslateMessage", True_}, {"DispatchMessageA", DispatchMessageA_}, {"SetFocus", True_},
    {"GetKeyboardState", GetKeyboardState_}, {"MapVirtualKeyA", Zero_}, {"MessageBoxA", MessageBoxA_},
    {"GetForegroundWindow", GetForegroundWindow_}, {"GetActiveWindow", GetForegroundWindow_},
    {"DestroyWindow", DestroyWindow_}, {"PostQuitMessage", PostQuitMessage_}, {"SetWindowLongA", Zero_}, {"GetWindowLongA", Zero_},
    {"AdjustWindowRect", True_}, {"AdjustWindowRectEx", True_}, {"ScreenToClient", True_},
    {NULL, NULL},
};


