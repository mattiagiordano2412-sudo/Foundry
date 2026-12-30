/*
 * Relative look is distance over elapsed guest-sample time, not displacement
 * per display frame. Horizontal and vertical sensitivity differ intentionally:
 * the original PC orbit can rotate extremely quickly and lose the actor.
 * No game camera transform, follow target or physics state is modified.
 */
#define LOOK_MAX_AGE_NS UINT64_C(100000000)
#define LOOK_DEFAULT_DT_NS UINT64_C(33333333)
#define LOOK_MIN_DT_NS UINT64_C(8333333)
#define LOOK_MAX_RATE_X 420.f /* points/sec to full calibrated yaw */
#define LOOK_MAX_RATE_Y 540.f
#define LOOK_CAP_X .68f
#define LOOK_CAP_Y .44f
static struct {
 uint64_t owner,stamp,last_sample,sample_stamp,first_stamp;
 float dx,dy;
 int32_t x,y;
 bool sampled;
} drag;
static void clear_camera_locked(void){memset(&drag,0,sizeof drag);}
void usm_pad_camera_begin(uint64_t owner){
 if(!owner)return;
 pthread_mutex_lock(&lock);
 if(touch_mode==USM_TOUCH_WORLD&&!menu_open){
  clear_camera_locked();drag.owner=owner;
 }
 pthread_mutex_unlock(&lock);
}
void usm_pad_camera_delta(uint64_t owner,float dx,float dy,uint64_t now){
 if(!owner||!now||!isfinite(dx)||!isfinite(dy))return;
 pthread_mutex_lock(&lock);
 if(drag.owner==owner&&touch_mode==USM_TOUCH_WORLD&&!menu_open){
  if(drag.stamp&&(now<drag.stamp||now-drag.stamp>LOOK_MAX_AGE_NS)){
   drag.dx=drag.dy=0;drag.first_stamp=0;
  }
  if(fabsf(dx)+fabsf(dy)>=.75f)orbit_hold=true;
  /* Bound pathological UIKit samples without amplifying ordinary motion. */
  if(!drag.first_stamp)drag.first_stamp=now;
  drag.dx=fminf(180.f,fmaxf(-180.f,drag.dx+fminf(90.f,fmaxf(-90.f,dx))));
  drag.dy=fminf(180.f,fmaxf(-180.f,drag.dy+fminf(90.f,fmaxf(-90.f,dy))));
  drag.stamp=now;
 }
 pthread_mutex_unlock(&lock);
}
void usm_pad_camera_end(uint64_t owner,bool commit){
 pthread_mutex_lock(&lock);
 if(drag.owner==owner){if(commit)drag.owner=0;else{clear_camera_locked();orbit_hold=false;}}
 pthread_mutex_unlock(&lock);
}
/* Softly suppress cross-axis noise, not deliberate diagonal or vertical look.
 * The threshold is based on the dominant displacement, not frame rate. */
static void drag_intent(float *x,float *y){
 float ax=fabsf(*x),ay=fabsf(*y);
 if(ax>ay&&ax>0.f){
  float w=fminf(1.f,ay/(ax*.5f));
  *y*=w*w;
 }else if(ay>ax&&ay>0.f){
  float w=fminf(1.f,ax/(ay*.5f));
  *x*=w*w;
 }
}
static int32_t drag_axis(float a,float dt,float rate,float cap){
 /* Continuous output above zero; no forced 14% minimum as in R7. */
 float m=fminf(fabsf(a)/(dt*rate),1.f)*cap;
 return (int32_t)lroundf(copysignf(m*32767.f,a));
}
static void drag_sample_locked(uint64_t now,bool observe,int32_t*x,int32_t*y){
 if(drag.sampled){
  if(now<drag.sample_stamp||now-drag.sample_stamp>LOOK_MAX_AGE_NS)*x=*y=0;
  else{*x=drag.x;*y=drag.y;}
  return;
 }
 if(!drag.stamp||now<drag.stamp||now-drag.stamp>LOOK_MAX_AGE_NS){
  if(observe){drag.dx=drag.dy=0;drag.first_stamp=0;}
  *x=*y=0;
 }else{
  uint64_t dt=LOOK_DEFAULT_DT_NS;
  if(drag.last_sample&&now>drag.last_sample)
   dt=now-drag.last_sample;
  else if(drag.first_stamp&&now>drag.first_stamp&&now-drag.first_stamp>dt)
   dt=now-drag.first_stamp;
  if(dt<LOOK_MIN_DT_NS)dt=LOOK_MIN_DT_NS;
  float elapsed=(float)dt/1.e9f;
  float dx=drag.dx,dy=drag.dy;
  drag_intent(&dx,&dy);
  *x=drag_axis(dx,elapsed,LOOK_MAX_RATE_X,LOOK_CAP_X);
  *y=drag_axis(dy,elapsed,LOOK_MAX_RATE_Y,LOOK_CAP_Y);
 }
 if(observe){
  drag.x=*x;drag.y=*y;drag.sampled=true;drag.sample_stamp=now;
  drag.last_sample=now;drag.dx=drag.dy=0;drag.first_stamp=0;
 }
}
