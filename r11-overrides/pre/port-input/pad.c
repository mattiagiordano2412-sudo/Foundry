#include "pad.h"
#include "control_policy.h"
#include <pthread.h>
#include <math.h>
#include <string.h>
#include <time.h>
#define MAX_CONTACTS 32
#define BIT(n) (UINT64_C(1) << (n))
typedef struct { uint64_t owner, active, jump_since; bool jump_promoted; } Contact;
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static Contact contacts[MAX_CONTACTS];
static struct { uint64_t owner; int32_t x,y; } sticks[2];
static bool swap_ab;
#define EDGE_CAP 4
#define EDGE_AGE_NS UINT64_C(250000000)
typedef struct {uint64_t owner,stamp,order;} Edge;
static uint64_t edge_order;
static Edge edges[USM_ACTION_COUNT][EDGE_CAP];
static unsigned edge_count[USM_ACTION_COUNT];
static uint64_t frame_bits,prior_bits,frame_stamp;
static uint64_t pulse_owner[USM_ACTION_COUNT];
static bool frame_sampled;
static unsigned gesture_hint;
static uint64_t gesture_seen,gesture_start;
#include "hero_motion.h"
static int hero_slot=-1;
static uint64_t pause_resume_actor,pause_resume_seen,pause_resume_owner,pause_resume_touch_actor,pause_resume_down;
static bool pause_resume_dragged;
static void pause_resume_cancel_locked(void){pause_resume_owner=pause_resume_touch_actor=pause_resume_down=0;pause_resume_dragged=false;}
static void pause_resume_clear_locked(void){pause_resume_cancel_locked();pause_resume_actor=pause_resume_seen=0;}
static bool pause_resume_hit(float x,float y){return usm_native_norm(x,y)&&x>=24.f/640.f&&x<=616.f/640.f&&y>=410.f/480.f&&y<=478.f/480.f;}

static int swing_state=-1;static uint64_t swing_seen,combat_seen;
static uint64_t clock_ns(void){struct timespec t;if(clock_gettime(CLOCK_MONOTONIC,&t))return 0;return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;}
static uint64_t held_locked(void){uint64_t b=0;for(unsigned i=0;i<MAX_CONTACTS;i++)b|=contacts[i].active;return b;}
static void ft_clear_locked(void);
static void clear_camera_locked(void);
static bool orbit_hold;
static void clear_edges_locked(void){pause_resume_clear_locked();swing_state=-1;swing_seen=0;combat_seen=0;gesture_hint=0;gesture_seen=gesture_start=0;ft_clear_locked();clear_camera_locked();orbit_hold=false;memset(edge_count,0,sizeof edge_count);memset(pulse_owner,0,sizeof pulse_owner);frame_bits=prior_bits=frame_stamp=0;frame_sampled=false;}
static void discard_edge_locked(unsigned a){if(edge_count[a]){--edge_count[a];memmove(edges[a],edges[a]+1,edge_count[a]*sizeof(Edge));}}
static void enqueue_locked(unsigned a,uint64_t owner,uint64_t now,uint64_t order){if(!now)return;while(edge_count[a]&&now>=edges[a][0].stamp&&now-edges[a][0].stamp>EDGE_AGE_NS)discard_edge_locked(a);if(edge_count[a]<EDGE_CAP)edges[a][edge_count[a]++]=(Edge){owner,now,order};}

static bool scene_menu,movie_active,menu_open;
static USMTouchMode touch_mode=USM_TOUCH_WORLD;
static USMNativePointer native_pointer;
static uint64_t prompt_seen[USM_ACTION_COUNT],paired_seen;
static uint64_t visible_prompt_frame,visible_prompt_line_frame,tutorial_body_frame;
#define TUTORIAL_FRESH_NS UINT64_C(350000000)
#define TUTORIAL_CARRY_NS UINT64_C(6000000000)
static uint64_t tutorial_last,tutorial_carry;
static uint32_t tutorial_mask;
static void forget_tutorial_locked(void){tutorial_last=tutorial_carry=tutorial_body_frame=0;tutorial_mask=0;}
static bool tutorial_fresh_locked(uint64_t now){return tutorial_last&&now>=tutorial_last&&now-tutorial_last<TUTORIAL_FRESH_NS;}
void usm_pad_tutorial_seen(uint64_t now,bool new_popup){
 if(!now)return;
 pthread_mutex_lock(&lock);
 if(movie_active){forget_tutorial_locked();pthread_mutex_unlock(&lock);return;}
 if(new_popup||!tutorial_fresh_locked(now))forget_tutorial_locked();
 tutorial_last=now;pthread_mutex_unlock(&lock);
}
void usm_pad_note_tutorial_prompt(uint32_t actions,uint64_t now){
 if(!actions||!now)return;
 pthread_mutex_lock(&lock);
 if(!movie_active&&touch_mode==USM_TOUCH_NATIVE_MENU&&tutorial_fresh_locked(now))
  tutorial_mask|=actions&(((1u<<USM_ACTION_COUNT)-1u)|USM_PROMPT_PAIRED);
 pthread_mutex_unlock(&lock);
}
/* Replace stale modal masks at the first actual body line of each verified
 * draw frame. Consecutive lines in that same visible popup still accumulate. */
void usm_pad_note_tutorial_body(uint32_t actions,uint64_t now){
 if(!now)return;pthread_mutex_lock(&lock);
 if(!movie_active&&touch_mode==USM_TOUCH_NATIVE_MENU&&tutorial_fresh_locked(now)){
  if(tutorial_body_frame!=tutorial_last){tutorial_body_frame=tutorial_last;tutorial_mask=0;}
  tutorial_mask|=actions&(((1u<<USM_ACTION_COUNT)-1u)|USM_PROMPT_PAIRED);
 }
 pthread_mutex_unlock(&lock);
}
void usm_pad_visible_prompt_begin(uint64_t now){if(!now)return;pthread_mutex_lock(&lock);if(touch_mode==USM_TOUCH_WORLD&&!menu_open)visible_prompt_frame=now;pthread_mutex_unlock(&lock);}
/* An actually visible mini prompt overrides a carried previous large modal,
 * and previous mini (even if same reused actor). One line may have no token;
 * accept it so an original text-only hint never leaves wrong glowing buttons. */
void usm_pad_note_visible_prompt(uint32_t actions,uint64_t now){
 if(!now)return;pthread_mutex_lock(&lock);
 if(touch_mode==USM_TOUCH_WORLD&&!menu_open&&visible_prompt_frame&&now>=visible_prompt_frame&&now-visible_prompt_frame<UINT64_C(180000000)){
  if(visible_prompt_line_frame!=visible_prompt_frame){visible_prompt_line_frame=visible_prompt_frame;memset(prompt_seen,0,sizeof prompt_seen);paired_seen=0;forget_tutorial_locked();}
  if(actions&USM_PROMPT_PAIRED)paired_seen=now;
  for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(actions&(1u<<i))prompt_seen[i]=now;
 }
 pthread_mutex_unlock(&lock);
}
void usm_pad_tutorial_forget(void){pthread_mutex_lock(&lock);forget_tutorial_locked();pthread_mutex_unlock(&lock);}
void usm_pad_note_prompt(uint32_t actions,uint64_t now){if(!actions||!now)return;pthread_mutex_lock(&lock);if(touch_mode==USM_TOUCH_WORLD){if(actions&USM_PROMPT_PAIRED)paired_seen=now;for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(actions&(1u<<i))prompt_seen[i]=now;}pthread_mutex_unlock(&lock);}
void usm_pad_note_gesture_hint(unsigned gesture,uint64_t now){
 if(!gesture||gesture>7||!now)return;
 pthread_mutex_lock(&lock);
 if(touch_mode==USM_TOUCH_WORLD){if(gesture!=gesture_hint||!gesture_seen||now<gesture_seen||now-gesture_seen>650000000ull){gesture_start=now;gesture_hint=gesture;}gesture_seen=now;}
 pthread_mutex_unlock(&lock);
}
unsigned usm_pad_gesture_hint_at(uint64_t now){
 pthread_mutex_lock(&lock);unsigned k=(touch_mode==USM_TOUCH_WORLD&&gesture_seen&&now>=gesture_seen&&now-gesture_seen<650000000ull&&now>=gesture_start&&now-gesture_start<4000000000ull)?gesture_hint:0;pthread_mutex_unlock(&lock);return k;
}
uint32_t usm_pad_prompt_at(uint64_t now){
 pthread_mutex_lock(&lock);uint32_t a=0;
 if(touch_mode==USM_TOUCH_WORLD){
  for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(prompt_seen[i]&&now>=prompt_seen[i]&&now-prompt_seen[i]<650000000ull)a|=1u<<i;
  if(paired_seen&&now>=paired_seen&&now-paired_seen<650000000ull)a|=USM_PROMPT_PAIRED;
  if(tutorial_carry&&now>=tutorial_carry&&now-tutorial_carry<TUTORIAL_CARRY_NS)a|=tutorial_mask;
  else if(tutorial_carry)forget_tutorial_locked();
 }
 pthread_mutex_unlock(&lock);return a;
}
bool usm_pad_action_allowed(USMTouchMode m,USMAction a){
 if(a<0||a>=USM_ACTION_COUNT)return false;
 if(m==USM_TOUCH_CINEMATIC)return a==USM_ACTION||a==USM_JUMP||a==USM_PAUSE;
 if(m==USM_TOUCH_NATIVE_MENU)return true; /* profile creation and legacy menu/QTE raw controls remain accessible */
 return true;
}
bool usm_pad_stick_allowed(USMTouchMode m,unsigned side){return side<2&&m!=USM_TOUCH_CINEMATIC&&(m!=USM_TOUCH_NATIVE_MENU||side==0);}
static void update_context_locked(void){
 USMTouchMode next=movie_active?USM_TOUCH_CINEMATIC:scene_menu?USM_TOUCH_NATIVE_MENU:USM_TOUCH_WORLD;
 if(next!=touch_mode){
  uint64_t now=clock_ns();
  if(next==USM_TOUCH_WORLD&&touch_mode==USM_TOUCH_NATIVE_MENU&&tutorial_mask&&tutorial_fresh_locked(now))tutorial_carry=now;
  else forget_tutorial_locked();
  touch_mode=next;usm_native_pointer_clear(&native_pointer);memset(prompt_seen,0,sizeof prompt_seen);paired_seen=visible_prompt_frame=visible_prompt_line_frame=0;memset(contacts,0,sizeof contacts);memset(sticks,0,sizeof sticks);clear_edges_locked();hero_slot=-1;}
}
void usm_pad_context_scene(bool m,bool c){pthread_mutex_lock(&lock);scene_menu=m && !c;update_context_locked();pthread_mutex_unlock(&lock);}
void usm_pad_context_movie(bool m){pthread_mutex_lock(&lock);movie_active=m;if(m)forget_tutorial_locked();update_context_locked();pthread_mutex_unlock(&lock);}
USMTouchMode usm_pad_context_mode(void){pthread_mutex_lock(&lock);USMTouchMode m=touch_mode;pthread_mutex_unlock(&lock);return m;}

#define MENU_QUEUE 16
#include "escape_meter.inc"
#include "relative_drag.inc"
static USMMenuTouch menu_q[MENU_QUEUE];
static unsigned menu_read,menu_count;
static bool native_pointer_enabled_locked(void){return touch_mode==USM_TOUCH_NATIVE_MENU&&!menu_open;}
static bool pause_resume_recent_locked(uint64_t now){return pause_resume_actor&&pause_resume_seen&&now>=pause_resume_seen&&now-pause_resume_seen<UINT64_C(180000000);}
void usm_pad_pause_resume_seen(uint64_t actor,uint64_t now){if(!actor||!now)return;pthread_mutex_lock(&lock);if(native_pointer_enabled_locked()){
 if(actor!=pause_resume_actor||!pause_resume_recent_locked(now))pause_resume_cancel_locked();
 pause_resume_actor=actor;pause_resume_seen=now;
}pthread_mutex_unlock(&lock);}
bool usm_pad_pause_resume_request(uint64_t owner){
 pthread_mutex_lock(&lock);uint64_t t=clock_ns();
 bool ok=owner&&native_pointer_enabled_locked()&&!pause_resume_owner&&!native_pointer.owner&&!native_pointer.delivered_owner&&!native_pointer.count&&pause_resume_recent_locked(t)&&!(held_locked()&BIT(USM_PAUSE))&&!edge_count[USM_PAUSE];
 if(ok){enqueue_locked(USM_PAUSE,owner,t,++edge_order);pause_resume_actor=pause_resume_seen=0;}
 pthread_mutex_unlock(&lock);return ok;
}
void usm_pad_pause_resume_clear(void){pthread_mutex_lock(&lock);pause_resume_clear_locked();pthread_mutex_unlock(&lock);}

bool usm_pad_native_pointer_enabled(void){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked();pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_begin(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=false;uint64_t t=clock_ns();
 if(native_pointer_enabled_locked()&&!pause_resume_owner){
  if(owner&&!native_pointer.owner&&!native_pointer.delivered_owner&&!native_pointer.count&&pause_resume_recent_locked(t)&&pause_resume_hit(x,y)){
   pause_resume_owner=owner;pause_resume_touch_actor=pause_resume_actor;pause_resume_down=t;pause_resume_dragged=false;r=true;
  }else if(!pause_resume_recent_locked(t)||!pause_resume_hit(x,y))r=usm_native_pointer_begin(&native_pointer,owner,x,y,now);
 }
 pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_move(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=false;
 if(owner&&pause_resume_owner==owner){if(!pause_resume_hit(x,y))pause_resume_dragged=true;r=true;}
 else r=native_pointer_enabled_locked()&&usm_native_pointer_move(&native_pointer,owner,x,y,now);
 pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_finish(uint64_t owner,float x,float y,bool commit,uint32_t now){pthread_mutex_lock(&lock);bool r=false;
 if(owner&&pause_resume_owner==owner){uint64_t t=clock_ns();
  if(commit&&native_pointer_enabled_locked()&&!pause_resume_dragged&&pause_resume_hit(x,y)&&pause_resume_recent_locked(t)&&pause_resume_touch_actor==pause_resume_actor&&t>=pause_resume_down&&t-pause_resume_down<=UINT64_C(1200000000)&&!(held_locked()&BIT(USM_PAUSE))&&!edge_count[USM_PAUSE]){
   enqueue_locked(USM_PAUSE,owner,t,++edge_order);pause_resume_actor=pause_resume_seen=0;
  }
  pause_resume_cancel_locked();r=true;
 }else r=native_pointer_enabled_locked()&&usm_native_pointer_finish(&native_pointer,owner,x,y,commit,now);
 pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_peek(USMNativeMsg*out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_peek(&native_pointer,out,hwnd,min,max,remove);pthread_mutex_unlock(&lock);return r;}
bool usm_pad_native_pointer_cursor(int32_t*x,int32_t*y){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_cursor(&native_pointer,x,y);pthread_mutex_unlock(&lock);return r;}

static int32_t axis(float f) { if (!isfinite(f)) return 0; if (f>1) f=1; if(f< -1)f=-1; return (int32_t)lroundf(f*32767.f); }
void usm_pad_buttons(uint64_t owner,uint32_t mask,bool pressed){
 if(!owner)return;
 uint64_t actions=mask&((BIT(USM_ACTION_COUNT))-1);if(!actions)return;
 pthread_mutex_lock(&lock);
 if(pressed){for(unsigned a=0;a<USM_ACTION_COUNT;a++)if(!usm_pad_action_allowed(touch_mode,(USMAction)a))actions&=~BIT(a);}
 if(!actions){pthread_mutex_unlock(&lock);return;}
 if(pressed&&(actions&BIT(USM_CENTER)))orbit_hold=false;
 uint64_t before=held_locked();
 Contact *free_slot=0,*s=0;
 for(unsigned i=0;i<MAX_CONTACTS;i++){if(contacts[i].owner==owner){s=&contacts[i];break;}if(!contacts[i].owner&&!free_slot)free_slot=&contacts[i];}
 if(!s&&pressed&&free_slot){s=free_slot;s->owner=owner;}
 if(s){if(pressed)s->active|=actions;else s->active&=~actions;if(!s->active)s->owner=0;}
 uint64_t rise=held_locked()&~before;
 if(pressed&&rise){uint64_t now=clock_ns(),order=++edge_order;for(unsigned a=0;a<USM_ACTION_COUNT;a++)if(rise&BIT(a))enqueue_locked(a,owner,now,order);}
 pthread_mutex_unlock(&lock);
}
void usm_pad_button(uint64_t owner,USMAction a,bool pressed){if(a>=0&&a<USM_ACTION_COUNT)usm_pad_buttons(owner,(uint32_t)BIT(a),pressed);}
void usm_pad_mobile_jump_begin(uint64_t owner,uint64_t now){
 if(!owner)return;
 usm_pad_button(owner,USM_JUMP,true);
 if(!mc_active().hold_swing)return;
 pthread_mutex_lock(&lock);
 if(now&&touch_mode==USM_TOUCH_WORLD&&!menu_open&&swing_state>=0&&usm_motion_fresh(now,swing_seen))
  for(unsigned i=0;i<MAX_CONTACTS;i++)if(contacts[i].owner==owner&&(contacts[i].active&BIT(USM_JUMP))&&!contacts[i].jump_since){contacts[i].jump_since=now;break;}
 pthread_mutex_unlock(&lock);
}
static void mobile_jump_sample_locked(uint64_t now){
 if(touch_mode!=USM_TOUCH_WORLD||menu_open)return;
 USMControlPolicy cp=mc_active();if(!cp.hold_swing)return;
 bool known=swing_state>=0&&usm_motion_fresh(now,swing_seen);
 for(unsigned i=0;i<MAX_CONTACTS;i++){
  Contact*c=&contacts[i];
  if(!c->owner||!c->jump_since||c->jump_promoted||!(c->active&BIT(USM_JUMP)))continue;
  if(known&&now>=c->jump_since&&now-c->jump_since>=(uint64_t)cp.hold_ms*UINT64_C(1000000)){
   uint64_t before=held_locked();c->active|=BIT(USM_SWING);c->jump_promoted=true;
   if(!(before&BIT(USM_SWING)))enqueue_locked(USM_SWING,c->owner,now,++edge_order);
  }
 }
}

void usm_pad_stick(uint64_t owner,unsigned side,float x,float y){if(!owner||side>1)return; pthread_mutex_lock(&lock);if(!usm_pad_stick_allowed(touch_mode,side)){pthread_mutex_unlock(&lock);return;}if(!sticks[side].owner||sticks[side].owner==owner){if(!sticks[1-side].owner||sticks[1-side].owner!=owner){sticks[side].owner=owner;sticks[side].x=axis(x);sticks[side].y=axis(y);}}pthread_mutex_unlock(&lock);}
void usm_pad_release(uint64_t owner){if(!owner)return;
 pthread_mutex_lock(&lock);bool promoted=false;
 for(unsigned i=0;i<MAX_CONTACTS;i++)if(contacts[i].owner==owner){promoted|=contacts[i].jump_promoted;contacts[i]=(Contact){0};}
 if(promoted){unsigned n=0;for(unsigned i=0;i<edge_count[USM_SWING];i++)if(edges[USM_SWING][i].owner!=owner)edges[USM_SWING][n++]=edges[USM_SWING][i];edge_count[USM_SWING]=n;}
 for(unsigned i=0;i<2;i++)if(sticks[i].owner==owner){sticks[i].owner=0;sticks[i].x=sticks[i].y=0;}pthread_mutex_unlock(&lock);}
void usm_pad_cancel(uint64_t owner){
 if(!owner)return;
 pthread_mutex_lock(&lock);
 if(drag.owner==owner){clear_camera_locked();orbit_hold=false;}
 if(pause_resume_owner==owner)pause_resume_cancel_locked();
 uint64_t removed=0;
 for(unsigned i=0;i<MAX_CONTACTS;i++)if(contacts[i].owner==owner){removed|=contacts[i].active;contacts[i]=(Contact){0};}
 for(unsigned i=0;i<2;i++)if(sticks[i].owner==owner){sticks[i].owner=0;sticks[i].x=sticks[i].y=0;}
 uint64_t held=held_locked();
 for(unsigned a=0;a<USM_ACTION_COUNT;a++){
  unsigned n=0;for(unsigned i=0;i<edge_count[a];i++)if(edges[a][i].owner!=owner)edges[a][n++]=edges[a][i];edge_count[a]=n;
  if((pulse_owner[a]==owner||(removed&BIT(a)))&&!(held&BIT(a))){frame_bits&=~BIT(a);pulse_owner[a]=0;}
 }
 pthread_mutex_unlock(&lock);
}
void usm_pad_reset(void){pthread_mutex_lock(&lock);if(native_pointer_enabled_locked())usm_native_pointer_cancel_all(&native_pointer,0);else usm_native_pointer_clear(&native_pointer);memset(contacts,0,sizeof contacts);memset(sticks,0,sizeof sticks);clear_edges_locked();hero_slot=-1;menu_read=menu_count=0;memset(prompt_seen,0,sizeof prompt_seen);paired_seen=visible_prompt_frame=visible_prompt_line_frame=0;forget_tutorial_locked();pthread_mutex_unlock(&lock);}
void usm_pad_swap_ab(bool swap){pthread_mutex_lock(&lock);swap_ab=swap;pthread_mutex_unlock(&lock);}
static USMPad snapshot_locked(uint64_t actions){
 const uint64_t map[USM_ACTION_COUNT]={swap_ab?BIT(0):BIT(1),swap_ab?BIT(1):BIT(0),BIT(3),BIT(2),BIT(6),BIT(7),BIT(10),BIT(4),BIT(5),BIT(11),BIT(13),BIT(15),BIT(12),BIT(14)};
 USMPad p={0,sticks[0].x,sticks[0].y,sticks[1].x,sticks[1].y};for(unsigned i=0;i<USM_ACTION_COUNT;i++)if(actions&BIT(i))p.buttons|=map[i];
 const int32_t t=16000;if(p.lx< -t)p.buttons|=BIT(16);if(p.ly>t)p.buttons|=BIT(17);if(p.lx>t)p.buttons|=BIT(18);if(p.ly< -t)p.buttons|=BIT(19);if(p.rx< -t)p.buttons|=BIT(20);if(p.ry>t)p.buttons|=BIT(21);if(p.rx>t)p.buttons|=BIT(22);if(p.ry< -t)p.buttons|=BIT(23);
 return p;}
USMPad usm_pad_snapshot(void){pthread_mutex_lock(&lock);USMPad p=snapshot_locked(held_locked());pthread_mutex_unlock(&lock);return p;}
USMPad usm_pad_guest_snapshot_ex(uint64_t now,bool observe,bool axes){
 pthread_mutex_lock(&lock);
 if(!now)now=clock_ns();
 if(observe&&!frame_sampled)mobile_jump_sample_locked(now);
 uint64_t held=held_locked();
 if(frame_sampled&&now>=frame_stamp&&now-frame_stamp>EDGE_AGE_NS){frame_bits=held;memset(pulse_owner,0,sizeof pulse_owner);}
 if(!frame_sampled){
  uint64_t next=held, oldest=UINT64_MAX, group=0;
  for(unsigned a=0;a<USM_ACTION_COUNT;a++){
   while(edge_count[a]&&now>=edges[a][0].stamp&&now-edges[a][0].stamp>EDGE_AGE_NS)discard_edge_locked(a);
   if(edge_count[a]&&edges[a][0].order<oldest)oldest=edges[a][0].order;
  }
  /* Preserve ordering of quick L/R taps; a simultaneous mask shares exactly one sequence number. */
  for(unsigned a=0;a<USM_ACTION_COUNT;a++)if(edge_count[a]){
   next&=~BIT(a);if(edges[a][0].order==oldest)group|=BIT(a);
  }
  if(!(prior_bits&group)){
   next|=group;
   if(observe)for(unsigned a=0;a<USM_ACTION_COUNT;a++)if(group&BIT(a)){pulse_owner[a]=edges[a][0].owner;discard_edge_locked(a);}
  }
  next=ft_sample_locked(next,observe);
  if(observe){frame_bits=next;frame_stamp=now;frame_sampled=true;}
  USMPad p=snapshot_locked(next);if(!sticks[1].owner&&axes)drag_sample_locked(now,true,&p.rx,&p.ry);pthread_mutex_unlock(&lock);return p;
 }
 USMPad p=snapshot_locked(frame_bits);if(!sticks[1].owner&&axes)drag_sample_locked(now,true,&p.rx,&p.ry);pthread_mutex_unlock(&lock);return p;
}
USMPad usm_pad_guest_snapshot(uint64_t now,bool observe){return usm_pad_guest_snapshot_ex(now,observe,observe);}
void usm_pad_guest_frame(void){pthread_mutex_lock(&lock);ft_frame_locked();drag.sampled=false;drag.x=drag.y=0;if(frame_sampled)prior_bits=frame_bits;frame_sampled=false;memset(pulse_owner,0,sizeof pulse_owner);pthread_mutex_unlock(&lock);}
void usm_pad_hero_slot(int slot){pthread_mutex_lock(&lock);hero_slot=(slot>=0&&slot<6)?slot:-1;pthread_mutex_unlock(&lock);}
int usm_pad_hero_slot_get(void){pthread_mutex_lock(&lock);int s=hero_slot;pthread_mutex_unlock(&lock);return s;}
void usm_pad_observe_swing(int state){
 pthread_mutex_lock(&lock);
 if(touch_mode==USM_TOUCH_WORLD&&!menu_open&&(state==0||state==1)){swing_state=state;swing_seen=clock_ns();}
 else{swing_state=-1;swing_seen=0;
  for(unsigned i=0;i<MAX_CONTACTS;i++)if(contacts[i].jump_since){
   uint64_t owner=contacts[i].owner;contacts[i].active&=~BIT(USM_SWING);contacts[i].jump_since=0;contacts[i].jump_promoted=false;
   unsigned n=0;for(unsigned j=0;j<edge_count[USM_SWING];j++)if(edges[USM_SWING][j].owner!=owner)edges[USM_SWING][n++]=edges[USM_SWING][j];edge_count[USM_SWING]=n;
  }
  if(!(held_locked()&BIT(USM_SWING))){frame_bits&=~BIT(USM_SWING);pulse_owner[USM_SWING]=0;}
 }
 pthread_mutex_unlock(&lock);
}
bool usm_pad_actual_swing(void){
 pthread_mutex_lock(&lock);
 bool actual=touch_mode==USM_TOUCH_WORLD&&!menu_open&&swing_state==1&&usm_motion_fresh(clock_ns(),swing_seen);
 pthread_mutex_unlock(&lock);return actual;
}



bool usm_pad_spider_known(void){
 pthread_mutex_lock(&lock);bool known=touch_mode==USM_TOUCH_WORLD&&!menu_open&&swing_state>=0&&usm_motion_fresh(clock_ns(),swing_seen);pthread_mutex_unlock(&lock);return known;
}
void usm_pad_observe_combat(bool near){
 pthread_mutex_lock(&lock);if(near&&touch_mode==USM_TOUCH_WORLD&&!menu_open)combat_seen=clock_ns();pthread_mutex_unlock(&lock);
}
bool usm_pad_actual_combat(void){
 pthread_mutex_lock(&lock);uint64_t t=clock_ns();bool near=touch_mode==USM_TOUCH_WORLD&&!menu_open&&combat_seen&&t>=combat_seen&&t-combat_seen<400000000ull;pthread_mutex_unlock(&lock);return near;
}

void usm_pad_menu_set_open(bool open) {
 pthread_mutex_lock(&lock);
 if(menu_open!=open){menu_open=open;memset(prompt_seen,0,sizeof prompt_seen);paired_seen=visible_prompt_frame=visible_prompt_line_frame=0;forget_tutorial_locked();usm_native_pointer_clear(&native_pointer);menu_read=menu_count=0;memset(contacts,0,sizeof contacts);memset(sticks,0,sizeof sticks);clear_edges_locked();hero_slot=-1;}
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



/* Local manual orbit permission, clear on menus/context and explicit center. */
bool usm_orbit_hold_live(void){pthread_mutex_lock(&lock);bool yes=orbit_hold&&touch_mode==USM_TOUCH_WORLD&&!menu_open;pthread_mutex_unlock(&lock);return yes;}
void usm_orbit_hold_clear(void){pthread_mutex_lock(&lock);orbit_hold=false;pthread_mutex_unlock(&lock);}
