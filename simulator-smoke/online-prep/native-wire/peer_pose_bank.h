#pragma once
/* Runtime-side decoding for authenticated player samples. This is NOT a
   transport or an authorization layer: caller must validate room, sender,
   packet MAC and endpoint first. No remote pointer or guest address. */
#include "uso2_wire.h"
#include "playout.h"
#include "web_path.h"
#define USM_PEER_TOTAL 3u
#define USM_PEER_PAYLOAD 924u
typedef struct {
 Playout stream;
 WebQueue web;
 uint32_t last,building,mask,heard,name_seq;
 uint64_t seen;
 bool heard_seen,building_seen,name_seen;
 USO2Frame partial_meta;
 float partial[66][16],partialRoot[16];
 char name[USO2_NAME_BYTES];
} USMPeerPose;
typedef struct { USMPeerPose remote[2]; unsigned local,total; uint64_t rig; } USMPeerBank;
typedef enum { USM_PEER_REJECT,USM_PEER_PARTIAL,USM_PEER_WEB,USM_PEER_COMPLETE } USMPeerResult;
static inline bool usm_peer_matrix(const float*m,float bound){
 if(!m)return false;
 for(unsigned i=0;i<16;i++)if(!isfinite(m[i])||fabsf(m[i])>(i>=12?bound:2))return false;
 return fabsf(m[3])+fabsf(m[7])+fabsf(m[11])+fabsf(m[15]-1)<.001f;
}
static inline USMPeerPose *usm_peer_at(USMPeerBank*b,unsigned source){
 if(!b||b->total<2||b->total>USM_PEER_TOTAL||b->local>=b->total||source>=b->total||source==b->local)return NULL;
 return &b->remote[source<b->local?source:source-1];
}
static inline bool usm_peer_begin(USMPeerBank*b,unsigned local,unsigned total){
 if(!b||total<2||total>USM_PEER_TOTAL||local>=total)return false;
 memset(b,0,sizeof *b);b->local=local;b->total=total;return true;
}
static inline void usm_peer_set_rig(USMPeerBank*b,uint64_t rig){
 if(b&&b->rig!=rig){memset(b->remote,0,sizeof b->remote);b->rig=rig;}
}
static inline bool usm_peer_pulse(USMPeerBank*b,unsigned source,uint32_t seq,uint64_t now){
 USMPeerPose*p=usm_peer_at(b,source);if(!p||!uso2_newer(seq,p->heard,p->heard_seen))return false;
 p->heard=seq;p->heard_seen=true;p->stream.pulse=now;return true;
}
static inline bool usm_peer_same_meta(const USO2Frame*a,const USO2Frame*b){
 return a->seq==b->seq&&a->tick==b->tick&&a->anim==b->anim&&a->skin==b->skin&&!memcmp(a->name,b->name,USO2_NAME_BYTES)&&!memcmp(a->room,b->room,16);
}
static inline USMPeerResult usm_peer_part(USMPeerBank*b,unsigned source,uint64_t rig,uint64_t now,const USO2Frame*f,unsigned part,const float root[16],const uint8_t payload[USM_PEER_PAYLOAD]){
 USMPeerPose*p=usm_peer_at(b,source);
 if(!p||!f||!payload||!rig||rig!=b->rig||f->slot!=source||f->kind!=USO2_POSE||f->world!=USO2_CITY||f->anim>5||f->skin>3||!uso2_name_valid(f->name)||part>7||part==6||!usm_peer_matrix(root,5000)||memcmp(f->pos,root+12,12))return USM_PEER_REJECT;
 if(part==7){
  for(size_t k=WEB_DATA_BYTES;k<USM_PEER_PAYLOAD;k++)if(payload[k])return USM_PEER_REJECT;
  WebPath w;if(f->anim!=1||!web_path_decode(payload,WEB_DATA_BYTES,root+12,&w)||!w.visible||!web_queue_add(&p->web,f->seq,now,&w))return USM_PEER_REJECT;
  return USM_PEER_WEB;
 }
 int32_t step=(int32_t)(f->seq-p->last);
 if(p->seen&&step<=0&&(step<=-64||(p->seen&(UINT64_C(1)<<(-step)))))return USM_PEER_REJECT;
 /* Rigid complete frames cannot corrupt an in-flight float-fragment group. */
 float complete[66][16];const float (*bones)[16]=(const float (*)[16])complete;
 if(part==0){
  float relative[66][16];if(!usm_palette_rigid_decode(payload,USM_PEER_PAYLOAD,66,relative)||!usm_palette_world(root,(const float (*)[16])relative,66,complete))return USM_PEER_REJECT;
 }else{
  if(!p->building_seen||f->seq!=p->building){
   if(p->building_seen&&!uso2_newer(f->seq,p->building,true))return USM_PEER_REJECT;
   p->building_seen=true;p->building=f->seq;p->mask=0;p->partial_meta=*f;memcpy(p->partialRoot,root,64);
  }
  if((p->mask&(1u<<(part-1)))||memcmp(p->partialRoot,root,64)||!usm_peer_same_meta(&p->partial_meta,f))return USM_PEER_REJECT;
  memcpy(p->partial+14*(part-1),payload,part==5?640:896);p->mask|=1u<<(part-1);
  if(p->mask!=31)return USM_PEER_PARTIAL;
  bones=(const float (*)[16])p->partial;p->mask=0;
 }
 for(unsigned j=0;j<66;j++){if(!usm_peer_matrix(bones[j],5000))return USM_PEER_REJECT;for(unsigned a=12;a<15;a++)if(fabsf(bones[j][a]-root[a])>=16)return USM_PEER_REJECT;}
 if(!p->seen||step>0){p->seen=!p->seen||step>=64?1:(p->seen<<step)|1;p->last=f->seq;}else p->seen|=UINT64_C(1)<<(-step);
 if(!queue_pose_anim(&p->stream,now,f->tick,f->seq,f->anim,root,bones))return USM_PEER_REJECT;
 if(!p->name_seen||uso2_newer(f->seq,p->name_seq,true)){memcpy(p->name,f->name,USO2_NAME_BYTES);p->name_seq=f->seq;p->name_seen=true;}
 return USM_PEER_COMPLETE;
}
static inline bool usm_peer_present(USMPeerBank*b,unsigned source,uint64_t now,float root[16],float bones[66][16],unsigned*sample){
 USMPeerPose*p=usm_peer_at(b,source);return p&&present_pose(&p->stream,now,root,bones,sample);
}
static inline bool usm_peer_web(USMPeerBank*b,unsigned source,unsigned seq,uint64_t now,const float root[3],WebPath*w){
 USMPeerPose*p=usm_peer_at(b,source);if(!p)return false;const Playout*s=&p->stream;
 return seq==s->web_a&&s->playing&&s->n&&web_select_playout(&p->web,s->web_a,s->web_b,s->web_alpha,s->web_anim_a,s->web_anim_b,now,root,w);
}
static inline void usm_peer_drop(USMPeerBank*b,unsigned source){USMPeerPose*p=usm_peer_at(b,source);if(p)memset(p,0,sizeof *p);}
