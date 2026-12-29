#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <math.h>
#include <string.h>
/* Original PC window shims expose this logical client, independent of UIKit pixels. */
#define USM_NATIVE_CLIENT_W 640
#define USM_NATIVE_CLIENT_H 480
#define USM_NATIVE_HWND 0x2000u
#define USM_WM_MOUSEMOVE 0x0200u
#define USM_WM_LBUTTONDOWN 0x0201u
#define USM_WM_LBUTTONUP 0x0202u
#define USM_MK_LBUTTON 1u
#define USM_NATIVE_POINTER_CAP 64u
typedef struct {uint32_t hwnd,message,wparam,lparam,time;int32_t x,y;} USMNativeMsg;
typedef struct {USMNativeMsg msg;uint64_t owner;} USMNativeEvent;
typedef struct {
 USMNativeEvent q[USM_NATIVE_POINTER_CAP];unsigned count;
 uint64_t owner,delivered_owner;
 bool cursor_valid;
 int32_t cursor_x,cursor_y;
} USMNativePointer;
/* Match the renderer's aspect-fit viewport. Coordinates refer to the full view, not safe area.
   The original Windows client remains 640x480; a touch in black bars is not a native click. */
static inline bool usm_native_map_point(float l,float t,float w,float h,float gw,float gh,float px,float py,bool clamp,float *nx,float *ny){
 if(!nx||!ny||!isfinite(l)||!isfinite(t)||!isfinite(w)||!isfinite(h)||!isfinite(gw)||!isfinite(gh)||!isfinite(px)||!isfinite(py)||w<=0||h<=0||gw<=0||gh<=0)return false;
 float scale=fminf(w/gw,h/gh),vw=gw*scale,vh=gh*scale,x=l+(w-vw)*.5f,y=t+(h-vh)*.5f;
 float u=(px-x)/vw,v=(py-y)/vh;
 bool inside=u>=0&&u<=1&&v>=0&&v<=1;
 if(!inside&&!clamp)return false;
 *nx=fminf(1,fmaxf(0,u));*ny=fminf(1,fmaxf(0,v));return true;
}
static inline bool usm_native_norm(float x,float y){return isfinite(x)&&isfinite(y)&&x>=0&&x<=1&&y>=0&&y<=1;}
static inline int32_t usm_native_coord(float z,int32_t n){int32_t v=(int32_t)(z*n);return v>=n?n-1:v;}
static inline uint32_t usm_native_lparam(int32_t x,int32_t y){return ((uint32_t)(uint16_t)y<<16)|(uint16_t)x;}
static inline void usm_native_pointer_clear(USMNativePointer *p){memset(p,0,sizeof *p);}
static inline bool usm_native_pointer_push(USMNativePointer *p,uint64_t owner,uint32_t kind,uint32_t button,int32_t x,int32_t y,uint32_t now){
 if(p->count>=USM_NATIVE_POINTER_CAP)return false;
 p->q[p->count++]=(USMNativeEvent){{USM_NATIVE_HWND,kind,button,usm_native_lparam(x,y),now,x,y},owner};
 return true;
}
static inline void usm_native_pointer_drop_owner(USMNativePointer *p,uint64_t owner){
 unsigned dst=0;for(unsigned i=0;i<p->count;i++)if(p->q[i].owner!=owner)p->q[dst++]=p->q[i];p->count=dst;
}
static inline bool usm_native_pointer_begin(USMNativePointer *p,uint64_t owner,float x,float y,uint32_t now){
 if(!owner||p->owner||!usm_native_norm(x,y)||p->count>USM_NATIVE_POINTER_CAP-4)return false;
 p->owner=owner;int32_t cx=usm_native_coord(x,USM_NATIVE_CLIENT_W),cy=usm_native_coord(y,USM_NATIVE_CLIENT_H);
 usm_native_pointer_push(p,owner,USM_WM_MOUSEMOVE,0,cx,cy,now);
 return usm_native_pointer_push(p,owner,USM_WM_LBUTTONDOWN,USM_MK_LBUTTON,cx,cy,now);
}
static inline bool usm_native_pointer_move(USMNativePointer *p,uint64_t owner,float x,float y,uint32_t now){
 if(!owner||p->owner!=owner||!usm_native_norm(x,y))return false;
 int32_t cx=usm_native_coord(x,USM_NATIVE_CLIENT_W),cy=usm_native_coord(y,USM_NATIVE_CLIENT_H);
 /* Replace an unconsumed drag update with the most recent pointer location. */
 if(p->count&&p->q[p->count-1].owner==owner&&p->q[p->count-1].msg.message==USM_WM_MOUSEMOVE){
  USMNativeMsg *m=&p->q[p->count-1].msg;m->x=cx;m->y=cy;m->lparam=usm_native_lparam(cx,cy);m->wparam=USM_MK_LBUTTON;m->time=now;return true;
 }
 /* Always reserve one move + one up to finish or cancel the gesture. */
 return p->count<USM_NATIVE_POINTER_CAP-2&&usm_native_pointer_push(p,owner,USM_WM_MOUSEMOVE,USM_MK_LBUTTON,cx,cy,now);
}
static inline bool usm_native_pointer_finish(USMNativePointer *p,uint64_t owner,float x,float y,bool commit,uint32_t now){
 if(!owner||p->owner!=owner)return false;
 p->owner=0;
 if(!commit||!usm_native_norm(x,y)){
  usm_native_pointer_drop_owner(p,owner);
  if(p->delivered_owner!=owner)return true; /* down not yet observed: no phantom click */
  /* A consumed down must get its release, but cancel outside every client hitbox. */
  int32_t off=-1;
  return usm_native_pointer_push(p,owner,USM_WM_MOUSEMOVE,USM_MK_LBUTTON,off,off,now)&&
         usm_native_pointer_push(p,owner,USM_WM_LBUTTONUP,0,off,off,now);
 }
 int32_t cx=usm_native_coord(x,USM_NATIVE_CLIENT_W),cy=usm_native_coord(y,USM_NATIVE_CLIENT_H);
 return usm_native_pointer_push(p,owner,USM_WM_MOUSEMOVE,USM_MK_LBUTTON,cx,cy,now)&&
        usm_native_pointer_push(p,owner,USM_WM_LBUTTONUP,0,cx,cy,now);
}
static inline void usm_native_pointer_cancel_all(USMNativePointer *p,uint32_t now){
 uint64_t delivered=p->delivered_owner;
 p->count=0;p->owner=0;
 if(delivered){
  usm_native_pointer_push(p,delivered,USM_WM_MOUSEMOVE,USM_MK_LBUTTON,-1,-1,now);
  usm_native_pointer_push(p,delivered,USM_WM_LBUTTONUP,0,-1,-1,now);
 }
}
static inline bool usm_native_pointer_peek(USMNativePointer *p,USMNativeMsg *out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove){
 if(!out||(hwnd&&hwnd!=USM_NATIVE_HWND))return false;
 if((min||max)&&min>max)return false;
 for(unsigned i=0;i<p->count;i++){
  USMNativeMsg m=p->q[i].msg;
  if((min||max)&&(m.message<min||m.message>max))continue;
  *out=m;
  if(remove){
   uint64_t owner=p->q[i].owner;
   if(m.message==USM_WM_LBUTTONDOWN)p->delivered_owner=owner;
   else if(m.message==USM_WM_LBUTTONUP&&p->delivered_owner==owner)p->delivered_owner=0;
   p->cursor_x=m.x;p->cursor_y=m.y;p->cursor_valid=true;
   memmove(p->q+i,p->q+i+1,(p->count-i-1)*sizeof p->q[0]);p->count--;
  }
  return true;
 }
 return false;
}
static inline bool usm_native_pointer_cursor(const USMNativePointer *p,int32_t *x,int32_t *y){
 if(!p->cursor_valid||!x||!y)return false;
 *x=p->cursor_x;*y=p->cursor_y;return true;
}

