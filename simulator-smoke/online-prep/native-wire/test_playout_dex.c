#include <stdio.h>
#include <math.h>
#include <string.h>
#include <assert.h>
#include <stdint.h>
#include <stdbool.h>
#include "playout.h"
static Playout s;
static float I[16]={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}, root[16], w[66][16], o[16], b[66][16];
static unsigned sample;
static void pose(float x,float phase){
 memcpy(root,I,64);root[12]=x;
 for(int k=0;k<66;k++){
  memcpy(w[k],I,64);float t=phase+k*.04f;
  w[k][0]=cosf(t);w[k][1]=sinf(t);w[k][4]=-sinf(t);w[k][5]=cosf(t);
  w[k][12]=x+k*.011f;w[k][13]=.4f*sinf(t);
 }
}
static void enqueue(uint64_t ms,uint32_t tick,uint32_t seq,float x,float phase){
 pose(x,phase);assert(queue_pose(&s,ms,tick,seq,root,w));
}
static void verify(float x){
 assert(isfinite(o[12])&&fabsf(o[12]-x)<.02f);
 for(int k=0;k<66;k++){
  assert(fabsf(b[k][12]-o[12]-k*.011f)<.005f);
  assert(fabsf(b[k][0]*b[k][0]+b[k][1]*b[k][1]-1)<.01f);
  assert(fabsf(b[k][0]*b[k][4]+b[k][1]*b[k][5])<.01f);
 }
}
int main(void){
 enqueue(30000,100,1,0,0);assert(!present_pose(&s,30001,o,b,&sample));
 enqueue(30100,200,3,2,.8);enqueue(30105,150,2,1,.4);
 assert(present_pose(&s,30175,o,b,&sample));assert(sample==2&&o[12]>1&&o[12]<2);verify(o[12]);
 assert(present_pose(&s,30400,o,b,&sample));verify(2);
 assert(s.held==1&&s.reorders==1);
 s.pulse=30800;
 assert(!present_pose(&s,30800,o,b,&sample)&&s.stale==1&&s.connected&&s.disconnects==0);
 s.pulse=37000;assert(!present_pose(&s,37001,o,b,&sample)&&s.connected);
 enqueue(37100,7200,10,15,1);assert(!present_pose(&s,37100,o,b,&sample));
 enqueue(37133,7233,11,15.2,1.1);assert(!present_pose(&s,37150,o,b,&sample));
 enqueue(37166,7266,12,15.4,1.2);
 assert(present_pose(&s,37220,o,b,&sample));assert(s.resumes==1&&o[12]>=15&&o[12]<=15.4);verify(o[12]);
 assert(!present_pose(&s,40500,o,b,&sample)&&s.disconnects==1&&!s.connected);
 enqueue(41000,11100,13,20,1.4);enqueue(41034,11134,14,20.2,1.5);
 assert(present_pose(&s,41120,o,b,&sample));assert(o[12]>=20);verify(o[12]);
 // Timestamp wraps while the remote clock is independent. A local render clock
 // spans the wrap without reversing which pose is displayed.
 memset(&s,0,sizeof s);
 enqueue(100000,UINT32_MAX-60,1,0,0);enqueue(100033,UINT32_MAX-27,2,1,.1);
 enqueue(100066,5,3,2,.2);enqueue(100099,38,4,3,.3);
 float lastX=-1;unsigned drawn=0;
 for(uint64_t ms=100100;ms<=100200;ms+=4)if(present_pose(&s,ms,o,b,&sample)){assert(o[12]+.001f>=lastX);lastX=o[12];drawn++;verify(o[12]);}
 assert(drawn>10);printf("66-bone interpolation, monotonic wrap, 650ms stale conceal, 9s presence, fresh jitter buffer and disconnect PASS (%u renders)\n",drawn);
 }
