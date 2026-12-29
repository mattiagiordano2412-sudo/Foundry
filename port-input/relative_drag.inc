/* Relative finger movement accumulates until the guest actually reads it.
   Microdrags get above the game's analog deadzone; repeated polls in one
   frame see an identical sample. No auto-look from held stationary touches. */
static struct {uint64_t owner,stamp;float dx,dy;int32_t x,y;bool sampled;} drag;
static void clear_camera_locked(void){memset(&drag,0,sizeof drag);}
void usm_pad_camera_begin(uint64_t owner){if(!owner)return;pthread_mutex_lock(&lock);if(touch_mode==USM_TOUCH_WORLD&&!menu_open){clear_camera_locked();drag.owner=owner;}pthread_mutex_unlock(&lock);}
void usm_pad_camera_delta(uint64_t owner,float dx,float dy,uint64_t now){if(!owner||!now||!isfinite(dx)||!isfinite(dy))return;pthread_mutex_lock(&lock);if(drag.owner==owner&&touch_mode==USM_TOUCH_WORLD&&!menu_open){if(drag.stamp&&now>=drag.stamp&&now-drag.stamp>150000000ull){drag.dx=drag.dy=0;}drag.dx=fminf(120,fmaxf(-120,drag.dx+dx));drag.dy=fminf(120,fmaxf(-120,drag.dy+dy));drag.stamp=now;}pthread_mutex_unlock(&lock);}
void usm_pad_camera_end(uint64_t owner,bool commit){pthread_mutex_lock(&lock);if(drag.owner==owner){if(commit)drag.owner=0;else clear_camera_locked();}pthread_mutex_unlock(&lock);}
static int32_t drag_axis(float a){if(!a)return 0;float m=fminf(fabsf(a)/22.f,1.f);return (int32_t)lroundf(copysignf((.14f+.86f*m)*32767.f,a));}
static void drag_sample_locked(uint64_t now,bool observe,int32_t *x,int32_t *y){if(drag.sampled){*x=drag.x;*y=drag.y;return;}if(!drag.stamp||now<drag.stamp||now-drag.stamp>150000000ull){drag.dx=drag.dy=0;}*x=drag_axis(drag.dx);*y=drag_axis(drag.dy);if(observe){drag.x=*x;drag.y=*y;drag.sampled=true;drag.dx=drag.dy=0;}}
