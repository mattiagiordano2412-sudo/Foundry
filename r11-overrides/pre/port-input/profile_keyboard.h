#pragma once
#include "native_menu_pointer.h"
#define USM_WM_KEYUP 0x0101u
#define USM_PROFILE_KEYS_CAP 32u
typedef struct {uint8_t keys[USM_PROFILE_KEYS_CAP];unsigned head,count;} USMProfileKeys;
/* Only characters explicitly accepted by original profile handler 0x613eef. */
static inline bool usm_profile_key_valid(uint32_t c){return c==8||c==32||(c>='0'&&c<='9')||(c>='A'&&c<='Z')||(c>='a'&&c<='z');}
static inline void usm_profile_keys_clear(USMProfileKeys*q){memset(q,0,sizeof *q);}
static inline bool usm_profile_keys_push(USMProfileKeys*q,uint32_t c){
 if(!q||!usm_profile_key_valid(c)||q->count>=USM_PROFILE_KEYS_CAP)return false;
 q->keys[(q->head+q->count)%USM_PROFILE_KEYS_CAP]=(uint8_t)c;q->count++;return true;
}
static inline bool usm_profile_keys_peek(USMProfileKeys*q,USMNativeMsg*out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove){
 if(!q||!out||!q->count||(hwnd&&hwnd!=USM_NATIVE_HWND)||((min||max)&&(min>max||USM_WM_KEYUP<min||USM_WM_KEYUP>max)))return false;
 *out=(USMNativeMsg){USM_NATIVE_HWND,USM_WM_KEYUP,q->keys[q->head],0xc0000001u,0,0,0};
 if(remove){q->head=(q->head+1)%USM_PROFILE_KEYS_CAP;q->count--;}return true;
}
/* UI reads only atomically published rectangles/timestamp; guest data access stays game-thread-only. */
bool usm_profile_active(void);
bool usm_profile_keyboard_hit(float x,float y);
bool usm_profile_key_enqueue(uint32_t ascii);
void usm_profile_clear_keys(void);
bool usm_profile_key_peek(USMNativeMsg*out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove);
bool usm_profile_key_dispatch_allowed(uint32_t ascii);
bool usm_profile_back_available(void);
bool usm_profile_back_request(void);
bool usm_profile_map_cursor(int32_t*x,int32_t*y);
/* Exact native pause footer visibility; never publish during gameplay. */
bool usm_pause_resume_available(void);

