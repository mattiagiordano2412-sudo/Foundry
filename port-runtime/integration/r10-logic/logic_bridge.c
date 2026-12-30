#include "logic_bridge.h"
#include "core_startup.h"
#include <pthread.h>
static pthread_mutex_t mu=PTHREAD_MUTEX_INITIALIZER;
static bool failed;static uint64_t calls;
#define IMPLEMENTED ((1u<<USM_LOGIC_CAMERA)|(1u<<USM_LOGIC_CONTEXT)|(1u<<USM_LOGIC_MOVEMENT)|(1u<<USM_LOGIC_CROWD)|(1u<<USM_LOGIC_QTE)|(1u<<USM_LOGIC_RENDER)|(1u<<USM_LOGIC_NETWORK))
/* Old bypass disabled; the authenticated core owns this VM for process lifetime. */
bool usm_logic_install_signed_source(const uint8_t*text,size_t bytes){(void)text;(void)bytes;return false;}
void usm_logic_shutdown(void){ /* worker lifetime controlled by core; no mutation after seal */ }
bool usm_logic_failed(void){pthread_mutex_lock(&mu);bool v=failed;pthread_mutex_unlock(&mu);return v;}
uint64_t usm_logic_successful_calls(void){pthread_mutex_lock(&mu);uint64_t v=calls;pthread_mutex_unlock(&mu);return v;}
static void invalidate(void){pthread_mutex_lock(&mu);failed=true;pthread_mutex_unlock(&mu);}
bool usm_logic_live_camera(int rx,int ry,int ix,int iy,int g,int*x,int*y){pthread_mutex_lock(&mu);USMLogicVM*active=core_lua_vm();bool ok=!failed&&usm_logic_camera(active,rx,ry,ix,iy,g,x,y);if(active&&usm_logic_failures(active))failed=true;if(ok)calls++;pthread_mutex_unlock(&mu);return ok;}
bool usm_logic_live_event(USMLogicEvent e,const int32_t*a,size_t n,int32_t*out,size_t m){pthread_mutex_lock(&mu);USMLogicVM*active=core_lua_vm();bool ok=!failed&&usm_logic_run(active,e,a,n,out,m);if(active&&usm_logic_failures(active))failed=true;if(ok)calls++;pthread_mutex_unlock(&mu);return ok;}
#include <math.h>
bool usm_logic_live_movement(int raw_x,int raw_y,int fx,int fy,int*x,int*y){if(!x||!y)return false;int32_t args[4]={raw_x,raw_y,fx,fy},o[2];if(!usm_logic_live_event(USM_LOGIC_MOVEMENT,args,4,o,2))return false;if(o[0]<-32767||o[0]>32767||o[1]<-32767||o[1]>32767||hypot((double)o[0],(double)o[1])>32768.0){invalidate();return false;}*x=o[0];*y=o[1];return true;}
bool usm_logic_live_context(int action,unsigned live,bool baseline,bool forced){if(forced||live==0||action<0||action>=6)return baseline;int32_t args[4]={action,(int32_t)live,baseline,forced},o;if(!usm_logic_live_event(USM_LOGIC_CONTEXT,args,4,&o,1) )return baseline;if(o<0||o>1){invalidate();return baseline;}/* Known positive context, preserve original traversal and prompts; scripts can reveal optional actions. */if(baseline&&!o)return baseline;return o!=0;}
bool usm_logic_live_crowd(int native,int cap,unsigned pool,bool extra,int*out){if(!out||native<0||native>1000||cap<0||cap>1000||pool<10||pool>12)return false;int32_t args[4]={native,cap,(int32_t)pool,extra},o;if(!usm_logic_live_event(USM_LOGIC_CROWD,args,4,&o,1) )return false;if(o<0||o>native||o>cap){invalidate();return false;}*out=o;return true;}
USMQTEPolicy usm_logic_qte_policy(int meter){USMQTEPolicy fallback={-1,20,1200,48};if(meter<0||meter>1000)return fallback;int32_t args[1]={meter},o[4];if(!usm_logic_live_event(USM_LOGIC_QTE,args,1,o,4))return fallback;if(o[0]<0||o[0]>2||o[1]<12||o[1]>45||o[2]<350||o[2]>1500||o[3]<40||o[3]>56){invalidate();return fallback;}return(USMQTEPolicy){o[0],o[1],o[2],o[3]};}
bool usm_logic_qte_accept(USMQTEPolicy p,int d,int ms,bool inside){if(!inside)return false;if(p.mode==-1||p.mode==0)return true;if(d<0||d>160||ms<0||ms>3000||p.mode<0||p.mode>2||p.swipe_points<12||p.swipe_points>45)return false;bool swipe=d>=p.swipe_points&&ms>=40&&ms<=1500;return p.mode==2||swipe;}
int usm_logic_live_grade(unsigned rgb,int stock,int mode){if(stock<-1000||stock>1000||mode<2||mode>3)return stock;int32_t args[5]={(rgb>>16)&255,(rgb>>8)&255,rgb&255,stock,mode},o;if(!usm_logic_live_event(USM_LOGIC_RENDER,args,5,&o,1))return stock;if(o<-1000||o>1000){invalidate();return stock;}return o;}
unsigned usm_logic_live_network(int behind,unsigned wall,unsigned stock){if(!wall||wall>250||stock>281||behind<-10000||behind>10000)return stock;int32_t args[3]={behind,(int32_t)wall,(int32_t)stock},o;if(!usm_logic_live_event(USM_LOGIC_NETWORK,args,3,&o,1))return stock;unsigned lo=wall*88/100,hi=(wall*112+99)/100+1;if(o<0||(unsigned)o<lo||(unsigned)o>hi){invalidate();return stock;}return(unsigned)o;}
