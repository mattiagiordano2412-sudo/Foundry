#include <math.h>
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
static uint64_t downTime;
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static char names[2][32];
static DuoConfig selection;static bool selected;
static float anchors[2][3],screen[2][2];
static uint64_t published[2],seen;
int duo_page(void){return atomic_load(&menu);}
int duo_role(void){return atomic_load(&role);}
static void clear_selection(void){volatile unsigned char*p=(volatile unsigned char*)&selection;for(size_t i=0;i<sizeof selection;i++)p[i]=0;selected=false;}
bool duo_take_selected(DuoConfig*out){if(!out)return false;pthread_mutex_lock(&lock);bool ok=selected;if(ok){*out=selection;clear_selection();}pthread_mutex_unlock(&lock);return ok;}
void duo_leave(void){extern void live_close(void);live_close();duo_config_clear();pthread_mutex_lock(&lock);clear_selection();pthread_mutex_unlock(&lock);atomic_store(&role,0);atomic_store(&menu,0);pressed=0;}
static int hit(int x,int y){
 if(y<398||y>=464||x<32||x>=286)return 0;
 if(x>=202)return 3;
 return duo_page()?(x<117?1:2):0;
}
bool duo_choice(unsigned msg,int x,int y,bool ready,uint64_t now){
 if(!ready){pressed=0;return false;}
 int h=hit(x,y);
 if(msg==0x201u){pressed=h;downTime=now;atomic_store(&role,0);}
 if(!pressed)return h!=0;
 if(!ready||h!=pressed||now-downTime>1000000000ull){pressed=0;return true;}
 if(h==3){
  if(msg==0x202u){atomic_store(&menu,!duo_page());pressed=0;}
  return true;
 }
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
  memcpy(names[0],n,32);names[1][0]=0;published[0]=published[1]=seen=0;pthread_mutex_unlock(&lock);
  atomic_store(&role,h);atomic_store(&menu,0);pressed=0;
  fprintf(stderr,"[ROOM] role=%d selected\n",h);
 }
 return false;
}
void duo_remote_name(const char *name){pthread_mutex_lock(&lock);memcpy(names[1],name,32);pthread_mutex_unlock(&lock);}
void duo_points(const float*a,const float*b){
 pthread_mutex_lock(&lock);
 memcpy(anchors[0],a+12,12);memcpy(anchors[1],b+12,12);
 anchors[0][1]+=2.12f;anchors[1][1]+=2.12f;
 seen=usm_now_ns();pthread_mutex_unlock(&lock);
}
int duo_labels(char out[2][32],float xy[2][2]){
 if(!duo_role())return 0;
 int mask=0;pthread_mutex_lock(&lock);
 uint64_t now=usm_now_ns();
 for(int i=0;i<2;i++)if(now-published[i]<175000000ull&&names[i][0]){
  memcpy(out[i],names[i],32);memcpy(xy[i],screen[i],8);mask|=1<<i;
 }
 pthread_mutex_unlock(&lock);return mask;
}
void duo_skin(int tag,const float *c){
 if(!duo_role()||tag<1||tag>2)return;
 float clip[4];for(int i=0;i<4;i++)clip[i]=c[i*4+3]+1.25f*c[i*4+1];
 if(!isfinite(clip[3])||clip[3]<.15f||clip[3]>60||clip[2]<0||clip[2]>clip[3])return;
 float x=.5f+.5f*clip[0]/clip[3],y=.5f-.5f*clip[1]/clip[3];
 if(!(x>.09f&&x<.91f&&y>.10f&&y<.91f))return;
 int i=tag-1;uint64_t now=usm_now_ns();
 pthread_mutex_lock(&lock);
 if(now-seen<175000000ull){
  if(!published[i])fprintf(stderr,"[LABEL] i=%d x=%.3f y=%.3f\n",i,x,y);
  published[i]=now;screen[i][0]=x;screen[i][1]=y;
 }
 pthread_mutex_unlock(&lock);
}
