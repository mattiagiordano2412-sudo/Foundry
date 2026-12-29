#include "pad.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#define NS(n) ((uint64_t)(n)*UINT64_C(1000000))
static int checks;
#define CHECK(a) do {assert(a);checks++;} while(0)
static USMPad frame(uint64_t t){usm_pad_guest_frame();return usm_pad_guest_snapshot_ex(t,true,true);}
static void start(void){usm_pad_context_movie(false);usm_pad_context_scene(false,false);usm_pad_menu_set_open(false);usm_pad_reset();usm_pad_camera_begin(99);}
static double sustained(unsigned hz){
 start();uint64_t base=NS(1000), step=UINT64_C(1000000000)/hz;
 frame(base);
 double sum=0;
 for(unsigned i=1;i<=hz;i++){
  uint64_t t=base+step*i;
  usm_pad_camera_delta(99,180.f/hz,0,t);
  USMPad p=frame(t);sum+=(double)p.rx/(double)hz;
  CHECK(p.rx>0&&p.rx<23000&&p.ry==0);
  CHECK(usm_pad_guest_snapshot_ex(t,true,true).rx==p.rx);
 }
 return sum/32767.;
}
int main(void){
 uint64_t t=NS(1000);USMPad p;
 start();
 /* Movement-only across every direction never synthesizes right stick. */
 for(unsigned i=0;i<32;i++){
  float a=(float)i*6.28318530718f/32.f;
  usm_pad_stick(77,0,.7f*cosf(a),.7f*sinf(a));
  p=frame(t+NS(i*17));CHECK(!p.rx&&!p.ry);CHECK(hypot(p.lx,p.ly)>22000);
 }
 usm_pad_cancel(77);CHECK(!frame(t+NS(560)).lx);
 /* Timestamped 120 Hz microdrags must survive guest reads at 60 Hz. */
 start();frame(t);
 usm_pad_camera_delta(99,1,.1f,t+NS(8));
 usm_pad_camera_delta(99,1,.1f,t+NS(16));
 usm_pad_guest_frame();
 /* Buffered button poll never drains relative axes. */
 p=usm_pad_guest_snapshot_ex(t+NS(16),true,false);CHECK(!p.rx&&!p.ry);
 p=usm_pad_guest_snapshot_ex(t+NS(16),true,true);CHECK(p.rx>3000&&p.rx<10000);CHECK(abs(p.ry)<300);
 CHECK(usm_pad_guest_snapshot_ex(t+NS(17),true,true).rx==p.rx);
 CHECK(!frame(t+NS(33)).rx);CHECK(!frame(t+NS(50)).ry);
 /* Vertical intent preserved; diagonal is not hard-locked. */
 usm_pad_camera_delta(99,.1f,2,t+NS(66));p=frame(t+NS(66));
 CHECK(p.ry>2000&&abs(p.rx)<300);
 usm_pad_camera_delta(99,2,2,t+NS(82));p=frame(t+NS(82));CHECK(p.rx>2000&&p.ry>2000);
 /* Equal velocity yields comparable time-integrated output at 30/60/120Hz. */
 double a=sustained(30),b=sustained(60),c=sustained(120);
 CHECK(fabs(a-b)<.002);CHECK(fabs(a-c)<.002);
 printf("180 pt/s normalized yaw: 30Hz %.5f, 60Hz %.5f, 120Hz %.5f\n",a,b,c);
 /* Left stick continues independently during look. */
 start();frame(t);usm_pad_stick(77,0,.55f,.5f);usm_pad_camera_delta(99,100,-100,t+NS(16));p=frame(t+NS(16));
 CHECK(p.lx>17000&&p.ly>15000&&p.rx<=22282&&p.ry>=-14418);CHECK(p.rx>10000&&p.ry< -8000);
 /* Intentional reversal does not keep turning in old direction. */
 usm_pad_camera_delta(99,-4,0,t+NS(32));p=frame(t+NS(32));CHECK(p.rx<0&&!p.ry);
 /* End retains only final fresh sample; cancellation clears cached sample immediately. */
 usm_pad_camera_delta(99,4,0,t+NS(48));usm_pad_camera_end(99,true);p=frame(t+NS(48));CHECK(p.rx>0);
 CHECK(!frame(t+NS(64)).rx);
 start();frame(t);usm_pad_camera_delta(99,8,2,t+NS(16));CHECK(frame(t+NS(16)).rx>0);usm_pad_cancel(99);
 p=usm_pad_guest_snapshot_ex(t+NS(17),true,true);CHECK(!p.rx&&!p.ry);
 /* A stalled renderer must not replay old rotation from cache. */
 start();frame(t);usm_pad_camera_delta(99,8,0,t+NS(16));CHECK(frame(t+NS(16)).rx>0);
 CHECK(usm_pad_guest_snapshot_ex(t+NS(117),true,true).rx==0);
 /* A queued old gesture after stall must not make a late turn. */
 start();frame(t);usm_pad_camera_delta(99,8,0,t+NS(16));CHECK(!frame(t+NS(117)).rx);
 /* Cinematic/pause context clears both queued and cached right stick. */
 start();frame(t);usm_pad_camera_delta(99,8,0,t+NS(16));usm_pad_context_movie(true);CHECK(!frame(t+NS(16)).rx);
 start();frame(t);usm_pad_camera_delta(99,8,0,t+NS(16));usm_pad_menu_set_open(true);CHECK(!frame(t+NS(16)).rx);
 start();frame(t);usm_pad_camera_delta(99,NAN,INFINITY,t+NS(16));CHECK(!frame(t+NS(16)).rx);
 printf("R8 camera/movement: %d checks passed\n",checks);
 return 0;
}
