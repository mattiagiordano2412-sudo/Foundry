#include "../profile_keyboard.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 USMProfileKeys q={0};USMNativeMsg m;
 assert(!usm_profile_keys_push(&q,0));assert(!usm_profile_keys_push(&q,0x100));assert(!usm_profile_keys_push(&q,'\n'));
 assert(usm_profile_keys_push(&q,'D'));assert(usm_profile_keys_push(&q,'e'));assert(usm_profile_keys_push(&q,'X'));assert(usm_profile_keys_push(&q,8));assert(usm_profile_keys_push(&q,'1'));assert(usm_profile_keys_push(&q,' '));
 assert(!usm_profile_keys_peek(&q,&m,0x1234,0,0,false));
 assert(!usm_profile_keys_peek(&q,&m,USM_NATIVE_HWND,USM_WM_MOUSEMOVE,USM_WM_LBUTTONUP,false));
 assert(usm_profile_keys_peek(&q,&m,USM_NATIVE_HWND,USM_WM_KEYUP,USM_WM_KEYUP,false));assert(m.message==USM_WM_KEYUP&&m.wparam=='D'&&q.count==6);
 uint32_t keys[]={'D','e','X',8,'1',' '};
 for(unsigned i=0;i<6;i++){assert(usm_profile_keys_peek(&q,&m,0,0,0,true));assert(m.wparam==keys[i]&&m.lparam==0xc0000001u);}
 assert(!usm_profile_keys_peek(&q,&m,0,0,0,true));
 for(unsigned i=0;i<USM_PROFILE_KEYS_CAP;i++)assert(usm_profile_keys_push(&q,'A'+(i%26)));
 assert(!usm_profile_keys_push(&q,'X'));for(unsigned i=0;i<USM_PROFILE_KEYS_CAP;i++){assert(usm_profile_keys_peek(&q,&m,0,0,0,true));assert(m.wparam=='A'+(i%26));}
 assert(usm_profile_keys_push(&q,'F'));usm_profile_keys_clear(&q);assert(!usm_profile_keys_peek(&q,&m,0,0,0,true));
 puts("profile keyboard ASCII, backspace, bounds, FIFO, PM_REMOVE filters and context-clear primitive passed");return 0;
}

