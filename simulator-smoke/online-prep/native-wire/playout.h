#pragma once
#include <assert.h>
#include <stdint.h>
#include <stdbool.h>
#include <math.h>
#include <string.h>
#include <stdio.h>
#include "pose_extract.h"
#include "palette_math.h"
#include "playout_clock.h"
typedef struct {USMOnlinePose p;float scale[3];bool valid;} BlendCache;
typedef struct {uint32_t tick,seq;unsigned anim;float root[16],rel[66][16];BlendCache rootCache,boneCache[66];} Frame;
typedef struct {
 Frame pool[24];uint8_t order[24];unsigned n,late,blends,held,disconnects,reorders;
 int64_t offset;uint64_t arrival,pulse,first_arrival;uint32_t newest,played;
 double jitter,delay,clock_frac;uint32_t web_a,web_b;float web_alpha;unsigned web_anim_a,web_anim_b;uint64_t last_present;uint32_t clock_tick;bool playing,pose_stale,connected;unsigned stale,resumes,clock_steps,clock_holds,clock_fast,clock_back,clock_trim,matrix_fallback,gap_skip;
} Playout;
static Playout stream __attribute__((unused));
static void compose_pose(USMOnlinePose p,float m[16]){
 float x=p.rot[0],y=p.rot[1],z=p.rot[2],w=p.rot[3];
 float a[16]={1-2*(y*y+z*z),2*(x*y+z*w),2*(x*z-y*w),0,
 2*(x*y-z*w),1-2*(x*x+z*z),2*(y*z+x*w),0,
 2*(x*z+y*w),2*(y*z-x*w),1-2*(x*x+y*y),0,p.pos[0],p.pos[1],p.pos[2],1};
 memcpy(m,a,64);
}
static Frame *at(Playout*s,unsigned i){return &s->pool[s->order[i]];}
static void cache_matrix(const float*m,BlendCache*c){
 c->valid=usm_online_matrix_pose(m,&c->p);
 for(int i=0;i<3;i++){float l=0;for(int j=0;j<3;j++)l+=m[i*4+j]*m[i*4+j];c->scale[i]=sqrtf(l);}
}
static bool mix_matrix(const float *a,const float *b,const BlendCache*x,const BlendCache*y,float t,float *dst){
 if(t<=0||t>=1){memcpy(dst,t<.5f?a:b,64);return true;}
 if(!x->valid||!y->valid){memcpy(dst,t<.5f?a:b,64);return false;}
 compose_pose(usm_online_blend(x->p,y->p,t),dst);
 for(int i=0;i<3;i++){float len=(1-t)*x->scale[i]+t*y->scale[i];for(int j=0;j<3;j++)dst[i*4+j]*=len;}
 return true;
}
static bool queue_pose_anim(Playout *s,uint64_t ms,uint32_t tick,uint32_t seq,unsigned anim,const float *root,const float world[66][16]){
 Frame f={.tick=tick,.seq=seq,.anim=anim};memcpy(f.root,root,64);
 if(!usm_palette_relative(root,world,66,f.rel))return false;
 if(s->playing&&(int32_t)(tick-s->played)<=0){s->late++;return false;}
 unsigned k=s->n;
 while(k&&(int32_t)(tick-at(s,k-1)->tick)<0)k--;
 if(k&&at(s,k-1)->tick==tick)return false;
 if(!s->n){s->offset=(int32_t)((uint32_t)ms-tick);s->delay=115;s->jitter=0;s->first_arrival=ms;}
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
 unsigned freeSlot=0;
 if(s->n==24){if(!k)return false;freeSlot=s->order[0];memmove(s->order,s->order+1,23);k--;s->n--;}
 else{uint32_t used=0;for(unsigned i=0;i<s->n;i++)used|=1u<<s->order[i];while(freeSlot<24&&(used&(1u<<freeSlot)))freeSlot++;if(freeSlot==24)return false;}
 cache_matrix(f.root,&f.rootCache);for(unsigned i=0;i<66;i++)cache_matrix(f.rel[i],&f.boneCache[i]);
 memmove(s->order+k+1,s->order+k,s->n-k);s->order[k]=(uint8_t)freeSlot;
 s->pool[freeSlot]=f;s->n++;s->connected=true;return true;
}
static inline bool queue_pose(Playout *s,uint64_t ms,uint32_t tick,uint32_t seq,const float *root,const float world[66][16]){return queue_pose_anim(s,ms,tick,seq,0,root,world);}
/* Session presence is separate from movement. A short jitter gap can hold the
   last verified pose; an extended gap drops the visible stale mesh without
   ending an authenticated paused session. Restart only after a new buffer. */
static bool playout_poll(Playout*s,uint64_t ms){
 uint64_t age=s->arrival&&ms>=s->arrival?ms-s->arrival:0;
 uint64_t pulseAge=s->pulse&&ms>=s->pulse?ms-s->pulse:UINT64_MAX;
 if(s->connected&&age>3200&&pulseAge>3200){
  s->n=0;s->playing=false;s->pose_stale=false;s->connected=false;s->disconnects++;
  fprintf(stderr,"[PLAY] disconnected %u\n",s->disconnects);return false;
 }
 if(s->n&&age>650){s->n=0;s->playing=false;s->pose_stale=true;s->stale++;
  fprintf(stderr,"[PLAY] stale pose hidden, session retained %u\n",s->stale);}
 return s->connected;
}
static bool present_pose(Playout*s,uint64_t ms,float*out,float bones[66][16],unsigned *sample){
 playout_poll(s,ms);
 if(!s->n)return false;
 if(!s->playing){
  /* Wait for two independent samples and their target delay before showing
     a peer. Never draw the old pose after going through a long panel. */
  if(s->n<2||ms-s->first_arrival<100)return false;
  if(s->pose_stale){s->resumes++;s->pose_stale=false;fprintf(stderr,"[PLAY] pose resumed %u\n",s->resumes);}
 }
 uint32_t prev_tick=s->clock_tick;bool was_playing=s->playing;uint64_t prev_ms=s->last_present;bool controlled_rebase=false;
 uint32_t desired=(uint32_t)ms-(uint32_t)s->offset-(uint32_t)s->delay;
 /* The delay estimator changes with jitter. Do not copy its changing target
    directly into visual time: that caused stalls and accelerated animation.
    Advance the visual clock monotonically with a bounded 12% correction. */
 if(!s->playing){
  s->clock_tick=desired;s->clock_frac=0;
 }else{
  uint64_t wall=ms>=s->last_present?ms-s->last_present:0;bool rebased=false;
  s->clock_tick=usm_playout_clock_step(s->clock_tick,desired,wall,&s->clock_frac,&rebased);
  if(rebased){s->clock_trim++;controlled_rebase=true;}
 }
 s->last_present=ms;
 if((int32_t)(s->clock_tick-at(s,0)->tick)<0){if(was_playing)s->clock_trim++;s->clock_tick=at(s,0)->tick;s->clock_frac=0;}
 if((int32_t)(s->clock_tick-at(s,s->n-1)->tick)>0){s->clock_tick=at(s,s->n-1)->tick;s->clock_frac=0;}
 uint32_t tick=s->clock_tick;
 if(was_playing&&!controlled_rebase&&ms>prev_ms&&ms-prev_ms<=100){
  int32_t step=(int32_t)(tick-prev_tick);uint64_t dt=ms-prev_ms;
  s->clock_steps++;if(!step)s->clock_holds++;
  if(step<0)s->clock_back++;
  if(step>0&&(double)step>dt*1.12+1.01)s->clock_fast++;
 }
 unsigned k=0;while(k+1<s->n&&(int32_t)(tick-at(s,k+1)->tick)>=0)k++;
 Frame *a=at(s,k),*b=k+1<s->n?at(s,k+1):a;
 float t=0;
 if(a!=b&&(int32_t)(tick-a->tick)>0&&b->tick-a->tick<500){
  float d=0;for(int j=12;j<=14;j++){float q=b->root[j]-a->root[j];d+=q*q;}
  if(d<225){t=(float)(tick-a->tick)/(b->tick-a->tick);s->blends++;}else s->gap_skip++;
 }
 if(a==b&&ms-s->arrival>250)s->held++;
 s->playing=true;s->played=a==b?a->tick:tick;
 float rel[66][16];bool root_mixed=mix_matrix(a->root,b->root,&a->rootCache,&b->rootCache,t,out);if(!root_mixed)s->matrix_fallback++;
 s->web_a=a->seq;s->web_b=b->seq;s->web_alpha=root_mixed?t:(t<.5f?0.f:1.f);s->web_anim_a=a->anim;s->web_anim_b=b->anim;
 for(int i=0;i<66;i++)if(!mix_matrix(a->rel[i],b->rel[i],&a->boneCache[i],&b->boneCache[i],t,rel[i]))s->matrix_fallback++;
 *sample=a->seq;
 return usm_palette_world(out,(const float (*)[16])rel,66,bones);
}
