#include "pad.h"
#include <pthread.h>
#include <math.h>
#include <string.h>
#define MAX_CONTACTS 32
#define BIT(n) (UINT64_C(1) << (n))
typedef struct { uint64_t owner, active; } Contact;
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static Contact contacts[MAX_CONTACTS];
static struct { uint64_t owner; int32_t x,y; } sticks[2];
static bool swap_ab;
static bool scene_menu,movie_active;
static USMTouchMode touch_mode=USM_TOUCH_WORLD;
static USMNativePointer native_pointer;
static uint64_t prompt_seen[USM_ACTION_COUNT];
void usm_pad_note_prompt(uint32_t actions,uint64_t now){if(!actions||!now)return;pthread_mutex_lock(&lock);if(touch_mode==USM_TOUCH_WORLD)for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(actions&(1u<<i))prompt_seen[i]=now;pthread_mutex_unlock(&lock);}
uint32_t usm_pad_prompt_at(uint64_t now){pthread_mutex_lock(&lock);uint32_t a=0;if(touch_mode==USM_TOUCH_WORLD)for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(prompt_seen[i]&&now>=prompt_seen[i]&&now-prompt_seen[i]<650000000ull)a|=1u<<i;pthread_mutex_unlock(&lock);return a;}
bool usm_pad_action_allowed(USMTouchMode m,USMAction a){
 if(a<0||a>=USM_ACTION_COUNT)return false;
 if(m==USM_TOUCH_CINEMATIC)return a==USM_ACTION||a==USM_JUMP||a==USM_PAUSE;
 if(m==USM_TOUCH_NATIVE_MENU)return a==USM_ACTION||a==USM_JUMP||a==USM_PAUSE||a==USM_MAP||a==USM_OPTIONS||a>=USM_UP;
 return true;
}
bool usm_pad_stick_allowed(USMTouchMode m,unsigned side){return side<2&&m!=USM_TOUCH_CINEMATIC&&(m!=USM_TOUCH_NATIVE_MENU||side==0);}
static void update_context_locked(void){
 USMTouchMode next=movie_active?USM_TOUCH_CINEMATIC:scene_menu?USM_TOUCH_NATIVE_MENU:USM_TOUCH_WORLD;
 if(next!=touch_mode){touch_mode=next;usm_native_pointer_clear(&native_pointer);memset(prompt_seen,0,sizeof prompt_seen);memset(contacts,0,sizeof contacts);memset(sticks,0,sizeof sticks);}
}
void usm_pad_context_scene(bool m,bool c){pthread_mutex_lock(&lock);scene_menu=m && !c;update_context_locked();pthread_mutex_unlock(&lock);}
void usm_pad_context_movie(bool m){pthread_mutex_lock(&lock);movie_active=m;update_context_locked();pthread_mutex_unlock(&lock);}
USMTouchMode usm_pad_context_mode(void){pthread_mutex_lock(&lock);USMTouchMode m=touch_mode;pthread_mutex_unlock(&lock);return m;}

#define MENU_QUEUE 16
static bool menu_open;
static USMMenuTouch menu_q[MENU_QUEUE];
static unsigned menu_read,menu_count;
static bool native_pointer_enabled_locked(void){return touch_mode==USM_TOUCH_NATIVE_MENU&&!menu_open;}
bool usm_pad_native_pointer_enabled(void){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked();pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_begin(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_begin(&native_pointer,owner,x,y,now);pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_move(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_move(&native_pointer,owner,x,y,now);pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_finish(uint64_t owner,float x,float y,bool commit,uint32_t now){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_finish(&native_pointer,owner,x,y,commit,now);pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_peek(USMNativeMsg*out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_peek(&native_pointer,out,hwnd,min,max,remove);pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_cursor(int32_t*x,int32_t*y){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_cursor(&native_pointer,x,y);pthread_mutex_unlock(&lock);return r;}

static int32_t axis(float f) { if (!isfinite(f)) return 0; if (f>1) f=1; if(f< -1)f=-1; return (int32_t)lroundf(f*32767.f); }
void usm_pad_button(uint64_t owner, USMAction a, bool pressed) {
 if (!owner || a<0 || a>=USM_ACTION_COUNT) return;
 pthread_mutex_lock(&lock);
 if(pressed&&!usm_pad_action_allowed(touch_mode,a)){pthread_mutex_unlock(&lock);return;}
 Contact *free_slot=0,*s=0;
 for (unsigned i=0;i<MAX_CONTACTS;i++){if(contacts[i].owner==owner){s=&contacts[i];break;}if(!contacts[i].owner&&!free_slot) free_slot=&contacts[i];}
 if(!s&&pressed&&free_slot){s=free_slot;s->owner=owner;}
 if(s){if(pressed)s->active|=BIT(a);else s->active &= ~BIT(a);if(!s->active)s->owner=0;}
 pthread_mutex_unlock(&lock);
}
void usm_pad_stick(uint64_t owner,unsigned side,float x,float y){if(!owner||side>1)return; pthread_mutex_lock(&lock);if(!usm_pad_stick_allowed(touch_mode,side)){pthread_mutex_unlock(&lock);return;}if(!sticks[side].owner||sticks[side].owner==owner){if(!sticks[1-side].owner||sticks[1-side].owner!=owner){sticks[side].owner=owner;sticks[side].x=axis(x);sticks[side].y=axis(y);}}pthread_mutex_unlock(&lock);}
void usm_pad_release(uint64_t owner){if(!owner)return;pthread_mutex_lock(&lock);for(unsigned i=0;i<MAX_CONTACTS;i++)if(contacts[i].owner==owner) contacts[i]=(Contact){0};for(unsigned i=0;i<2;i++)if(sticks[i].owner==owner){sticks[i].owner=0;sticks[i].x=sticks[i].y=0;}pthread_mutex_unlock(&lock);}
void usm_pad_reset(void){pthread_mutex_lock(&lock);if(native_pointer_enabled_locked())usm_native_pointer_cancel_all(&native_pointer,0);else usm_native_pointer_clear(&native_pointer);memset(contacts,0,sizeof contacts);memset(sticks,0,sizeof sticks);menu_read=menu_count=0;memset(prompt_seen,0,sizeof prompt_seen);pthread_mutex_unlock(&lock);}
void usm_pad_swap_ab(bool swap){pthread_mutex_lock(&lock);swap_ab=swap;pthread_mutex_unlock(&lock);}
USMPad usm_pad_snapshot(void){pthread_mutex_lock(&lock);uint64_t actions=0;for(unsigned i=0;i<MAX_CONTACTS;i++)actions|=contacts[i].active;
 const uint64_t map[USM_ACTION_COUNT]={swap_ab?BIT(0):BIT(1),swap_ab?BIT(1):BIT(0),BIT(3),BIT(2),BIT(6),BIT(7),BIT(10),BIT(4),BIT(5),BIT(11),BIT(13),BIT(15),BIT(12),BIT(14)};
 USMPad p={0,sticks[0].x,sticks[0].y,sticks[1].x,sticks[1].y};for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(actions&BIT(i))p.buttons|=map[i];
 const int32_t t=16000;if(p.lx< -t)p.buttons|=BIT(16);if(p.ly>t)p.buttons|=BIT(17);if(p.lx>t)p.buttons|=BIT(18);if(p.ly< -t)p.buttons|=BIT(19);if(p.rx< -t)p.buttons|=BIT(20);if(p.ry>t)p.buttons|=BIT(21);if(p.rx>t)p.buttons|=BIT(22);if(p.ry< -t)p.buttons|=BIT(23);
 pthread_mutex_unlock(&lock);return p;}

void usm_pad_menu_set_open(bool open) {
 pthread_mutex_lock(&lock);
 if(menu_open!=open){menu_open=open;usm_native_pointer_clear(&native_pointer);menu_read=menu_count=0;memset(contacts,0,sizeof contacts);memset(sticks,0,sizeof sticks);}
 pthread_mutex_unlock(&lock);
}
bool usm_pad_menu_is_open(void){pthread_mutex_lock(&lock);bool r=menu_open;pthread_mutex_unlock(&lock);return r;}
bool usm_pad_menu_enqueue(float x,float y,int scroll){
 if(!isfinite(x)||!isfinite(y)||x<0||x>1||y<0||y>1||scroll< -8||scroll>8)return false;
 pthread_mutex_lock(&lock);
 bool ok=menu_open&&menu_count<MENU_QUEUE;
 if(ok){menu_q[(menu_read+menu_count)%MENU_QUEUE]=(USMMenuTouch){x,y,scroll};menu_count++;}
 pthread_mutex_unlock(&lock);return ok;
}
bool usm_pad_menu_pop(USMMenuTouch*out){
 if(!out)return false;
 pthread_mutex_lock(&lock);bool ok=menu_open&&menu_count;
 if(ok){*out=menu_q[menu_read];menu_read=(menu_read+1)%MENU_QUEUE;menu_count--;}
 pthread_mutex_unlock(&lock);return ok;
}
static bool haptics_enabled=true;
void usm_pad_set_haptics(bool enabled){pthread_mutex_lock(&lock);haptics_enabled=enabled;pthread_mutex_unlock(&lock);}
bool usm_pad_haptics_enabled(void){pthread_mutex_lock(&lock);bool enabled=haptics_enabled;pthread_mutex_unlock(&lock);return enabled;}

