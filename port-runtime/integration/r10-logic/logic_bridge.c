#include "logic_bridge.h"
#include <pthread.h>
static pthread_mutex_t mu=PTHREAD_MUTEX_INITIALIZER;
static USMLogicVM*active;
bool usm_logic_install_signed_source(const uint8_t*text,size_t bytes){USMLogicVM*next=usm_logic_new((const char*)text,bytes);if(!next)return false;pthread_mutex_lock(&mu);USMLogicVM*old=active;active=next;pthread_mutex_unlock(&mu);usm_logic_free(old);return true;}
void usm_logic_shutdown(void){pthread_mutex_lock(&mu);USMLogicVM*old=active;active=NULL;pthread_mutex_unlock(&mu);usm_logic_free(old);}
bool usm_logic_live_camera(int rx,int ry,int ix,int iy,int g,int*x,int*y){pthread_mutex_lock(&mu);bool ok=usm_logic_camera(active,rx,ry,ix,iy,g,x,y);pthread_mutex_unlock(&mu);return ok;}
bool usm_logic_live_event(USMLogicEvent e,const int32_t*a,size_t n,int32_t*out,size_t m){pthread_mutex_lock(&mu);bool ok=usm_logic_run(active,e,a,n,out,m);pthread_mutex_unlock(&mu);return ok;}
#include <math.h>
bool usm_logic_live_movement(int raw_x,int raw_y,int fx,int fy,int*x,int*y){if(!x||!y)return false;int32_t args[4]={raw_x,raw_y,fx,fy},o[2];if(!usm_logic_live_event(USM_LOGIC_MOVEMENT,args,4,o,2))return false;if(o[0]<-32767||o[0]>32767||o[1]<-32767||o[1]>32767||hypot((double)o[0],(double)o[1])>32768.0)return false;*x=o[0];*y=o[1];return true;}
bool usm_logic_live_context(int action,unsigned live,bool baseline,bool forced){if(forced||live==0||action<0||action>=6)return baseline;int32_t args[4]={action,(int32_t)live,baseline,forced},o;if(!usm_logic_live_event(USM_LOGIC_CONTEXT,args,4,&o,1)||o<0||o>1)return baseline;/* Known positive context, preserve original traversal and prompts; scripts can reveal optional actions. */if(baseline&&!o)return baseline;return o!=0;}
bool usm_logic_live_crowd(int native,int cap,unsigned pool,bool extra,int*out){if(!out||native<0||native>1000||cap<0||cap>1000||pool<10||pool>12)return false;int32_t args[4]={native,cap,(int32_t)pool,extra},o;if(!usm_logic_live_event(USM_LOGIC_CROWD,args,4,&o,1)||o<0||o>native||o>cap)return false;*out=o;return true;}
