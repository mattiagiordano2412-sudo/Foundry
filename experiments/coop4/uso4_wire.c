#include "uso4_wire.h"
#include <string.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#endif
#define TAG_OFF 176u
#define BODY_OFF 32u
static bool nonzero(const uint8_t*p,size_t n){if(!p)return false;unsigned v=0;for(size_t i=0;i<n;++i)v|=p[i];return v!=0;}
static bool constant_eq(const uint8_t*a,const uint8_t*b,size_t n){unsigned d=0;for(size_t i=0;i<n;++i)d|=a[i]^b[i];return d==0;}
static void put(uint8_t*p,uint64_t x,unsigned n){while(n){p[--n]=(uint8_t)x;x>>=8;}}
static uint64_t get(const uint8_t*p,unsigned n){uint64_t x=0;for(unsigned i=0;i<n;++i)x=(x<<8)|p[i];return x;}
static bool tag(const uint8_t key[32],const uint8_t*b,uint8_t out[32]){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,key,32,b,TAG_OFF,out);return true;
#else
 unsigned n=0;return HMAC(EVP_sha256(),key,32,b,TAG_OFF,out,&n)!=NULL&&n==32;
#endif
}
static bool endpoint_ok(const USO4Endpoint*e){return e&&e->port&&e->ip[0]&&e->ip[0]<224;}
static bool same(const USO4Endpoint*a,const USO4Endpoint*b){return a&&b&&a->port==b->port&&!memcmp(a->ip,b->ip,4);}
static bool obj_valid(const USO4Objective*o){
 if(!o->event_id||!o->generation||!o->host_seq||o->generation>o->host_seq||o->type<USO4_CRIME||o->type>USO4_RACE||
 o->status<USO4_ACTIVE||o->status>USO4_EXPIRED||!(o->member_mask&1u)||!(o->member_mask&6u)||o->member_mask>7||
 (o->disconnected_mask&~o->member_mask)||(o->disconnected_mask&1u)||!o->checkpoint_count)return false;
 unsigned ranks=0,count=0;
 for(unsigned i=0;i<3;i++){
  unsigned rank=o->finish_order[i];
  if(o->progress[i]>o->checkpoint_count||rank>3||(!(o->member_mask&(1u<<i))&&(o->progress[i]||rank)))return false;
  if(rank){
   if(o->type!=USO4_RACE||o->progress[i]!=o->checkpoint_count||(ranks&(1u<<(rank-1))))return false;
   ranks|=1u<<(rank-1);count++;
  }
 }
 if(ranks!=((1u<<count)-1))return false;
 if(o->type==USO4_RACE&&o->status==USO4_COMPLETE)for(unsigned i=0;i<3;i++){
  if((o->member_mask&(1u<<i))&&!(o->disconnected_mask&(1u<<i))&&!o->finish_order[i])return false;
 }
 return true;
}
/* Keep in step with reducer usm_obj_apply_snapshot. This rejects invalid host
   transitions before they can poison the reconnect cache. */
static bool obj_transition(const USO4Objective*old,const USO4Objective*v){
 if(v->host_seq==old->host_seq)return v->generation==old->generation&&v->event_id==old->event_id&&v->type==old->type&&
 v->status==old->status&&v->member_mask==old->member_mask&&v->checkpoint_count==old->checkpoint_count&&
 v->disconnected_mask==old->disconnected_mask&&!memcmp(v->progress,old->progress,sizeof v->progress)&&
 !memcmp(v->finish_order,old->finish_order,sizeof v->finish_order);
 if(v->host_seq<old->host_seq||v->generation<old->generation)return false;
 if(v->generation!=old->generation)return v->generation-old->generation<=v->host_seq-old->host_seq;
 if(v->event_id!=old->event_id||v->type!=old->type||v->member_mask!=old->member_mask||v->checkpoint_count!=old->checkpoint_count||
 (old->disconnected_mask&~v->disconnected_mask)||old->status!=USO4_ACTIVE)return false;
 uint32_t minimum=(v->status!=old->status);
 for(unsigned i=0;i<3;i++){
  if(v->progress[i]<old->progress[i]||(old->finish_order[i]&&v->finish_order[i]!=old->finish_order[i])||
  ((old->disconnected_mask&(1u<<i))&&(v->progress[i]!=old->progress[i]||v->finish_order[i]!=old->finish_order[i])))return false;
  minimum+=(uint32_t)(v->progress[i]-old->progress[i]);
  minimum+=(v->finish_order[i]!=old->finish_order[i]);
  minimum+=((v->disconnected_mask^old->disconnected_mask)&(1u<<i))!=0;
 }
 return minimum&&minimum==v->host_seq-old->host_seq;
}
static bool request_valid(const USO4Request*r){return r->event_id&&r->generation&&(r->action==USO4_PROGRESS||r->action==USO4_FINISH)&&r->checkpoint<=255;}
static bool base_valid(const USO4Frame*f){
 if(!f||!nonzero(f->room,16)||!f->seq||f->sender>=3||!(f->target==USO4_UPSTREAM||(f->target<3&&f->target!=f->sender)))return false;
 switch(f->kind){
 case USO4_JOIN:case USO4_BYE:return true;
 case USO4_POSE:{
  USO2Frame p=f->pose;
  if(p.kind!=USO2_POSE||p.slot!=f->sender||memcmp(p.room,f->room,16)||p.seq!=(uint32_t)f->seq)return false;
  p.slot=0;return uso2_frame_valid(&p);
 }
 case USO4_REQUEST:return f->sender!=USO4_HOST&&(f->target==USO4_UPSTREAM||f->target==USO4_HOST)&&request_valid(&f->request);
 case USO4_SNAPSHOT:return f->sender==USO4_HOST&&obj_valid(&f->objective);
 default:return false;
 }
}
bool uso4_encode(const USO4Frame*f,const uint8_t key[32],uint8_t out[USO4_SIZE]){
 if(!base_valid(f)||!nonzero(key,32)||!out)return false;
 uint8_t b[USO4_SIZE]={0};memcpy(b,"USO4",4);b[4]=4;b[5]=f->kind;b[6]=f->sender;b[7]=f->target;
 memcpy(b+8,f->room,16);put(b+24,f->seq,8);uint8_t*q=b+BODY_OFF;
 if(f->kind==USO4_POSE){
  USO2Frame p=f->pose;p.slot=0; /* Canonical nested pose codec, outer auth owns slot. */
  if(!uso2_encode(&p,key,q))return false;
 }else if(f->kind==USO4_REQUEST){
  put(q,f->request.event_id,8);put(q+8,f->request.generation,4);q[12]=f->request.action;put(q+13,f->request.checkpoint,2);
 }else if(f->kind==USO4_SNAPSHOT){
  const USO4Objective*o=&f->objective;put(q,o->event_id,8);put(q+8,o->generation,4);put(q+12,o->host_seq,4);
  q[16]=o->type;q[17]=o->status;q[18]=o->member_mask;q[19]=o->checkpoint_count;
  memcpy(q+20,o->finish_order,3);q[23]=o->disconnected_mask;
  for(unsigned i=0;i<3;i++)put(q+24+2*i,o->progress[i],2);
 }
 if(!tag(key,b,b+TAG_OFF))return false;
 memcpy(out,b,sizeof b);return true;
}
bool uso4_decode(const uint8_t*b,size_t n,const uint8_t key[32],const uint8_t room[16],USO4Frame*out){
 if(!b||n!=USO4_SIZE||!out||!nonzero(key,32)||!nonzero(room,16)||memcmp(b,"USO4",4)||b[4]!=4||memcmp(b+8,room,16))return false;
 uint8_t t[32];if(!tag(key,b,t)||!constant_eq(t,b+TAG_OFF,32))return false;
 USO4Frame f={.kind=b[5],.sender=b[6],.target=b[7],.seq=get(b+24,8)};
 memcpy(f.room,b+8,16);const uint8_t*q=b+BODY_OFF;size_t used=0;
 if(f.kind==USO4_POSE){
  if(!uso2_decode(q,USO2_SIZE,key,room,&f.pose)||f.pose.slot!=0)return false;
  f.pose.slot=f.sender;used=USO2_SIZE;
 }else if(f.kind==USO4_REQUEST){
  f.request.event_id=get(q,8);f.request.generation=(uint32_t)get(q+8,4);f.request.action=q[12];f.request.checkpoint=(uint16_t)get(q+13,2);used=15;
 }else if(f.kind==USO4_SNAPSHOT){
  USO4Objective*o=&f.objective;o->event_id=get(q,8);o->generation=(uint32_t)get(q+8,4);o->host_seq=(uint32_t)get(q+12,4);
  o->type=q[16];o->status=q[17];o->member_mask=q[18];o->checkpoint_count=q[19];memcpy(o->finish_order,q+20,3);o->disconnected_mask=q[23];
  for(unsigned i=0;i<3;i++)o->progress[i]=(uint16_t)get(q+24+2*i,2);
  used=30;
 }
 if(nonzero(q+used,TAG_OFF-BODY_OFF-used)||!base_valid(&f))return false;
 *out=f;return true;
}
bool uso4_router_init(USO4Router*r,const uint8_t room[16],const USO4Endpoint endpoints[3],const uint8_t keys[3][32],uint64_t now,uint64_t room_ms){
 if(!r)return false;
 USO4Router next={0};
 if(!nonzero(room,16)||!endpoints||!keys||!room_ms||room_ms>USO4_MAX_ROOM_MS||now>UINT64_MAX-room_ms){*r=next;return false;}
 for(unsigned i=0;i<3;i++){
  if(!endpoint_ok(&endpoints[i])||!nonzero(keys[i],32)){*r=next;return false;}
  for(unsigned j=0;j<i;j++)if(same(&endpoints[j],&endpoints[i])||constant_eq(keys[j],keys[i],32)){*r=next;return false;}
  next.member[i].endpoint=endpoints[i];memcpy(next.member[i].key,keys[i],32);
 }
 memcpy(next.room,room,16);next.deadline=now+room_ms;next.last_clock=now;next.configured=true;*r=next;return true;
}
static bool active(const USO4Member*m,uint64_t now){return m->live&&now>=m->last_seen&&now-m->last_seen<=USO4_MEMBER_TTL_MS;}
static bool deliver(const USO4Router*r,USO4Frame f,unsigned i,USO4Delivery*d){
 f.target=(uint8_t)i;d->target=r->member[i].endpoint;return uso4_encode(&f,r->member[i].key,d->packet);
}
int uso4_route(USO4Router*r,const uint8_t*b,size_t n,const USO4Endpoint*src,uint64_t now,USO4Delivery out[3]){
 if(!r||!r->configured||!out||now<r->last_clock)return -1;
 r->last_clock=now;
 if(now>=r->deadline||!endpoint_ok(src)||!b||n!=USO4_SIZE||b[6]>=3)return -1;
 unsigned slot=b[6];USO4Member*m=&r->member[slot];
 if(!same(src,&m->endpoint))return -1;
 USO4Frame f;
 if(!uso4_decode(b,n,m->key,r->room,&f)||f.target!=USO4_UPSTREAM||(m->seen&&f.seq<=m->last_seq)||
 (!active(m,now)&&f.kind!=USO4_JOIN))return -1;
 if(f.kind==USO4_REQUEST&&!active(&r->member[USO4_HOST],now))return -1;
 if(f.kind==USO4_SNAPSHOT&&r->has_snapshot&&!obj_transition(&r->snapshot.objective,&f.objective))return -1;
 USO4Delivery deliveries[3]={0};unsigned count=0;
 for(unsigned i=0;i<3;i++){
  if(i==slot||!active(&r->member[i],now)||(f.kind==USO4_REQUEST&&i!=USO4_HOST))continue;
  if(!deliver(r,f,i,&deliveries[count]))return -1;
  count++;
 }
 if(slot!=USO4_HOST&&f.kind==USO4_JOIN&&r->has_snapshot&&active(&r->member[USO4_HOST],now)){
  if(!deliver(r,r->snapshot,slot,&deliveries[count]))return -1;
  count++;
 }
 m->seen=true;m->last_seq=f.seq;m->last_seen=now;m->live=f.kind!=USO4_BYE;
 if(f.kind==USO4_SNAPSHOT){r->snapshot=f;r->has_snapshot=true;}
 for(unsigned i=0;i<count;i++)out[i]=deliveries[i];
 return (int)count;
}
bool uso4_peer_init(USO4Peer*p,uint8_t slot,const uint8_t room[16],const uint8_t key[32],USO4Endpoint host,uint64_t now,uint64_t room_ms){
 if(!p)return false;
 memset(p,0,sizeof*p);if(slot>=3||!nonzero(room,16)||!nonzero(key,32)||!endpoint_ok(&host)||!room_ms||room_ms>USO4_MAX_ROOM_MS||now>UINT64_MAX-room_ms)return false;
 p->slot=slot;p->host=host;p->deadline=now+room_ms;p->last_clock=now;memcpy(p->room,room,16);memcpy(p->key,key,32);p->configured=true;return true;
}
bool uso4_peer_receive(USO4Peer*p,const uint8_t*b,size_t n,const USO4Endpoint*src,uint64_t now,USO4Frame*out){
 if(!p||!p->configured||!out||now<p->last_clock)return false;
 p->last_clock=now;if(now>=p->deadline||!same(&p->host,src))return false;
 USO4Frame f;if(!uso4_decode(b,n,p->key,p->room,&f)||f.target!=p->slot||f.sender==p->slot)return false;
 unsigned channel=f.kind==USO4_SNAPSHOT?1:f.kind==USO4_REQUEST?2:0;
 if(p->seen[f.sender][channel]&&f.seq<=p->last_seq[f.sender][channel])return false;
 if(f.kind==USO4_REQUEST&&p->seen[f.sender][0]&&f.seq<=p->last_seq[f.sender][0])return false;
 p->seen[f.sender][channel]=true;p->last_seq[f.sender][channel]=f.seq;*out=f;return true;
}
