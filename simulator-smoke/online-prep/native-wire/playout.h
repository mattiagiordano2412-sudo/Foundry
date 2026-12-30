#pragma once
#include <math.h>
#include <string.h>
#include <stdio.h>
#include "pose_extract.h"
#include "palette_math.h"
typedef struct {uint32_t tick,seq;float root[16],rel[66][16];} Frame;
typedef struct {
 Frame q[24];unsigned n,late,blends,held,disconnects,reorders;
 int64_t offset;uint64_t arrival;uint32_t newest,played;
 double jitter,delay;bool playing;
} Playout;
static void compose_pose(USMOnlinePose p,float m[16]){
 float x=p.rot[0],y=p.rot[1],z=p.rot[2],w=p.rot[3];
 float a[16]={1-2*(y*y+z*z),2*(x*y+z*w),2*(x*z-y*w),0,
 2*(x*y-z*w),1-2*(x*x+z*z),2*(y*z+x*w),0,
 2*(x*z+y*w),2*(y*z-x*w),1-2*(x*x+y*y),0,p.pos[0],p.pos[1],p.pos[2],1};
 memcpy(m,a,64);
}
static void mix_matrix(const float *a,const float *b,float t,float *dst){
 USMOnlinePose x,y;
 if(t<=0||t>=1||!usm_online_matrix_pose(a,&x)||!usm_online_matrix_pose(b,&y)){memcpy(dst,t<.5f?a:b,64);return;}
 compose_pose(usm_online_blend(x,y,t),dst);
 for(int i=0;i<12;i+=4){
  float la=0,lb=0;for(int j=i;j<i+3;j++){la+=a[j]*a[j];lb+=b[j]*b[j];}
  float len=(1-t)*sqrtf(la)+t*sqrtf(lb);for(int j=i;j<i+3;j++)dst[j]*=len;
 }
}
static bool queue_pose(Playout *s,uint64_t ms,uint32_t tick,uint32_t seq,const float *root,const float world[66][16]){
 Frame f={.tick=tick,.seq=seq};memcpy(f.root,root,64);
 if(!usm_palette_relative(root,world,66,f.rel))return false;
 if(s->playing&&(int32_t)(tick-s->played)<=0){s->late++;return false;}
 unsigned k=s->n;
 while(k&&(int32_t)(tick-s->q[k-1].tick)<0)k--;
 if(k&&s->q[k-1].tick==tick)return false;
 if(!s->n){s->offset=(int32_t)((uint32_t)ms-tick);s->delay=115;s->jitter=0;}
 else if(k==s->n){
  int d=(int32_t)(tick-s->newest);
  int64_t drift=(int32_t)((uint32_t)ms-tick-(uint32_t)s->offset);
  if(drift<0)s->offset+=drift;
  else if(drift>0&&ms>s->arrival+15)s->offset++;
  double delta=fabs((double)(ms-s->arrival)-d);
  s->jitter+=(fmin(delta,180.)-s->jitter)*.08;
  s->delay+=.12*(fmin(235.,70.+2.1*s->jitter)-s->delay);
 }else s->reorders++;
 if(k==s->n){s->arrival=ms;s->newest=tick;}
 if(s->n==24){if(!k)return false;memmove(s->q,s->q+1,23*sizeof f);k--;s->n--;}
 memmove(s->q+k+1,s->q+k,(s->n-k)*sizeof f);s->q[k]=f;s->n++;return true;
}
static bool present_pose(Playout*s,uint64_t ms,float*out,float bones[66][16],unsigned *sample){
 if(!s->n)return false;
 if(ms-s->arrival>3200){s->n=0;s->playing=false;s->disconnects++;fprintf(stderr,"[PLAY] disconnected %u\n",s->disconnects);return false;}
 uint32_t tick=(uint32_t)ms-(uint32_t)s->offset-(uint32_t)s->delay;
 if(s->playing&&(int32_t)(tick-s->played)<0)tick=s->played;
 unsigned k=0;while(k+1<s->n&&(int32_t)(tick-s->q[k+1].tick)>=0)k++;
 Frame *a=s->q+k,*b=k+1<s->n?a+1:a;
 float t=0;
 if(a!=b&&(int32_t)(tick-a->tick)>0&&b->tick-a->tick<500){
  float d=0;for(int j=12;j<=14;j++){float q=b->root[j]-a->root[j];d+=q*q;}
  if(d<225){t=(float)(tick-a->tick)/(b->tick-a->tick);s->blends++;}
 }
 if(a==b&&ms-s->arrival>250)s->held++;
 s->playing=true;s->played=a==b?a->tick:tick;
 float rel[66][16];mix_matrix(a->root,b->root,t,out);
 for(int i=0;i<66;i++)mix_matrix(a->rel[i],b->rel[i],t,rel[i]);
 *sample=a->seq;
 return usm_palette_world(out,rel,66,bones);
}
