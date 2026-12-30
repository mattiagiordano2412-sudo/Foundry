#include <math.h>
#include "menu_policy.h"
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <stdatomic.h>
#include <pthread.h>
#include <string.h>
#include <stdio.h>
#include "uso2_wire.h"
#include "duo_config.h"
#include "pose_extract.h"
#include <time.h>
static uint64_t usm_now_ns(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1000000000ull+t.tv_nsec;}
static _Atomic int menu,role;
static int pressed;
static _Atomic uint64_t role_request;
static uint64_t downTime;
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static char names[3][32];
static DuoConfig selection;static bool selected;
static float anchors[3][3],screen[3][2];
static uint64_t published[3],seen[3];
int duo_page(void){return atomic_load(&menu);}
int duo_role(void){return atomic_load(&role);}
/* UIKit/Android native configuration confirmation is semantic, not a cursor. */
bool duo_title_confirm_request(unsigned r){
 unsigned actual;uint64_t zero=0,stamp=usm_now_ns()&~3ull;
 if(r>1||!stamp||duo_page()!=TITLE_DUO_PAGE||duo_role()||duo_config_state(&actual)!=DUO_CONFIG_READY||actual!=r)return false;
 return atomic_compare_exchange_strong(&role_request,&zero,stamp+(r+1));
}
unsigned duo_title_confirm_pending(void){
 uint64_t v=atomic_load(&role_request),now=usm_now_ns(),t=v&~3ull;
 if(!v)return 0;unsigned r=(unsigned)(v&3u),actual;
 if(r<1||r>2||now<t||now-t>5000000000ull||duo_page()!=TITLE_DUO_PAGE||duo_config_state(&actual)!=DUO_CONFIG_READY||actual!=r-1){atomic_store(&role_request,0);duo_config_clear();return 0;}
 return r;
}
void duo_title_confirm_cancel(void){atomic_store(&role_request,0);duo_config_clear();}
bool duo_title_confirm_commit(unsigned r){
 if(duo_title_confirm_pending()!=r)return false;
 pthread_mutex_lock(&lock);
 if(!duo_config_take(r-1,&selection)){pthread_mutex_unlock(&lock);return false;}
 selected=true;memcpy(names[0],selection.name,32);names[1][0]=names[2][0]=0;memset(published,0,sizeof published);memset(seen,0,sizeof seen);pthread_mutex_unlock(&lock);
 atomic_store(&role_request,0);atomic_store(&role,r);atomic_store(&menu,TITLE_MAIN);pressed=0;
 fprintf(stderr,"[ROOM] semantic role=%u selected\n",r);return true;
}
static void clear_selection(void){volatile unsigned char*p=(volatile unsigned char*)&selection;for(size_t i=0;i<sizeof selection;i++)p[i]=0;selected=false;}
bool duo_take_selected(DuoConfig*out){if(!out)return false;pthread_mutex_lock(&lock);bool ok=selected;if(ok){*out=selection;clear_selection();}pthread_mutex_unlock(&lock);return ok;}
void duo_leave(void){atomic_store(&role_request,0);extern void live_close(void);live_close();duo_config_clear();pthread_mutex_lock(&lock);clear_selection();pthread_mutex_unlock(&lock);atomic_store(&role,0);atomic_store(&menu,0);pressed=0;}
static bool native_block;
static int blockx,blocky,free_x,free_y;
static bool free_event;
static void block_cursor(int x,int y){native_block=true;blockx=x;blocky=y;}
void duo_title_hide(void){if(atomic_exchange(&role_request,0))duo_config_clear();if(!duo_role()){atomic_store(&menu,0);pressed=0;}native_block=false;free_event=false;}
int duo_title_native(int x,int y){if(native_block&&x==blockx&&y==blocky)return -1;return title_native_row(duo_page(),title_slot_at(x,y));}
bool duo_title_free(int x,int y){return (duo_page()==TITLE_MAIN&&title_slot_at(x,y)==TITLE_FREE)||(free_event&&x==free_x&&y==free_y);}
static int hit(int x,int y){
 int slot=title_slot_at(x,y),page=duo_page();
 if(page==TITLE_MAIN)return slot==TITLE_DUO?3:slot==TITLE_OPTIONS?4:0;
 if(page==TITLE_OPTIONS_PAGE)return slot==3?5:0;
 return slot==1?1:slot==2?2:slot==3?3:0;
}
bool duo_choice(unsigned msg,int x,int y,bool ready,uint64_t now){
 if(msg==0x201u){native_block=false;free_event=false;}
 int page=duo_page(),slot=title_slot_at(x,y),h=hit(x,y);
 if(page==TITLE_OPTIONS_PAGE&&(slot==1||slot==2))return true; /* native options / credits via original cursor */
 if(msg==0x201u){pressed=h;downTime=now;atomic_store(&role,0);}
 if(h==3||h==4||h==5)block_cursor(x,y);
 /* Pure page navigation does not need Free Roam save readiness. Only the
    Host/Join role confirmation is guarded by the original save transaction. */
 if(h==3||h==4||h==5){
  if(msg==0x202u&&pressed==h&&now>=downTime&&now-downTime<=1600000000ull){atomic_store(&menu,h==4?TITLE_OPTIONS_PAGE:h==5?TITLE_MAIN:page==TITLE_DUO_PAGE?TITLE_MAIN:TITLE_DUO_PAGE);pressed=0;}
  return true;
 }
 if(!ready){pressed=0;return h!=0;}
 if(page==TITLE_DUO_PAGE&&(h==1||h==2)){free_event=true;free_x=x;free_y=y;}
 if(!pressed)return h!=0;
 if(!ready||h!=pressed||now-downTime>1000000000ull){pressed=0;return true;}
 const char *name=getenv("DUO_NAME"),*key=getenv("DUO_KEY"),*port=getenv("DUO_PORT");
 const char *invite=getenv("DUO_INVITE");
 bool env=(name&&((invite&&*invite)||(key&&strlen(key)==64&&port)));
 char n[32]={0};
 if(env){if(strlen(name)>20){pressed=0;return true;}strcpy(n,name);if(!uso2_name_valid(n)){pressed=0;return true;}}
 else{
  unsigned chosen;DuoConfigState st=duo_config_state(&chosen);
  if(st!=DUO_CONFIG_READY||chosen!=(unsigned)(h-1)){
   if(msg==0x202u){if(st==DUO_CONFIG_IDLE)duo_config_request(h-1);pressed=0;}return true;
  }
 }
 if(msg==0x202u){
  pthread_mutex_lock(&lock);
  if(!env){
   if(!duo_config_take(h-1,&selection)){pressed=0;pthread_mutex_unlock(&lock);return true;}
   selected=true;memcpy(n,selection.name,32);
  }
  memcpy(names[0],n,32);names[1][0]=names[2][0]=0;memset(published,0,sizeof published);memset(seen,0,sizeof seen);pthread_mutex_unlock(&lock);
  atomic_store(&role,h);atomic_store(&menu,0);pressed=0;
  fprintf(stderr,"[ROOM] role=%d selected\n",h);
 }
 return false;
}
void duo_remote_name_slot(unsigned channel,const char*name){if(channel>=2||!name)return;pthread_mutex_lock(&lock);memcpy(names[channel+1],name,32);pthread_mutex_unlock(&lock);}
void duo_remote_name(const char *name){duo_remote_name_slot(0,name);}
void duo_points_slot(unsigned channel,const float*a,const float*b){
 if(channel>=2||!a||!b)return;unsigned i=channel+1;
 pthread_mutex_lock(&lock);memcpy(anchors[0],a+12,12);memcpy(anchors[i],b+12,12);
 anchors[0][1]+=2.12f;anchors[i][1]+=2.12f;seen[0]=seen[i]=usm_now_ns();pthread_mutex_unlock(&lock);
}
void duo_points(const float*a,const float*b){duo_points_slot(0,a,b);}
int duo_labels(char out[3][32],float xy[3][2]){
 if(!duo_role())return 0;
 int mask=0;pthread_mutex_lock(&lock);uint64_t now=usm_now_ns();
 for(int i=0;i<3;i++)if(now>=published[i]&&now-published[i]<175000000ull&&names[i][0]){
  memcpy(out[i],names[i],32);memcpy(xy[i],screen[i],8);mask|=1<<i;
 }
 pthread_mutex_unlock(&lock);return mask;
}
void duo_skin(int tag,const float *c){
 if(!duo_role()||tag<1||tag>3)return;
 float clip[4];for(int i=0;i<4;i++)clip[i]=c[i*4+3]+1.25f*c[i*4+1];
 if(!isfinite(clip[3])||clip[3]<.15f||clip[3]>60||clip[2]<0||clip[2]>clip[3])return;
 float x=.5f+.5f*clip[0]/clip[3],y=.5f-.5f*clip[1]/clip[3];
 if(!(x>.09f&&x<.91f&&y>.10f&&y<.91f))return;
 int i=tag-1;uint64_t now=usm_now_ns();
 pthread_mutex_lock(&lock);
 if(now>=seen[i]&&now-seen[i]<175000000ull){
  if(!published[i])fprintf(stderr,"[LABEL] i=%d x=%.3f y=%.3f\n",i,x,y);
  published[i]=now;screen[i][0]=x;screen[i][1]=y;
 }
 pthread_mutex_unlock(&lock);
}
