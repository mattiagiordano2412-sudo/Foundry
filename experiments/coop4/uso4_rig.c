#include "uso4_rig.h"
#include "palette_math.h"
#include <math.h>
#include <string.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#endif
#define MAC_OFF (USO4_RIG_SIZE-32u)
static bool nonzero(const uint8_t*p,size_t n){if(!p)return false;unsigned v=0;for(size_t i=0;i<n;++i)v|=p[i];return v!=0;}
static bool equal(const uint8_t*a,const uint8_t*b,size_t n){unsigned d=0;for(size_t i=0;i<n;++i)d|=a[i]^b[i];return d==0;}
static void put(uint8_t*p,uint64_t x,unsigned n){while(n){p[--n]=(uint8_t)x;x>>=8;}}
static uint64_t get(const uint8_t*p,unsigned n){uint64_t x=0;for(unsigned i=0;i<n;++i)x=(x<<8)|p[i];return x;}
static bool tag(const uint8_t key[32],const uint8_t*b,uint8_t out[32]){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,key,32,b,MAC_OFF,out);return true;
#else
 unsigned n=0;return HMAC(EVP_sha256(),key,32,b,MAC_OFF,out,&n)!=NULL&&n==32;
#endif
}
static bool same(const USO4Endpoint*a,const USO4Endpoint*b){return a&&b&&a->port==b->port&&!memcmp(a->ip,b->ip,4);}
static bool active(const USO4Member*m,uint64_t now){return m->live&&now>=m->last_seen&&now-m->last_seen<=USO4_MEMBER_TTL_MS;}
static bool matrix(const float*m){
 for(unsigned i=0;i<16;i++)if(!isfinite(m[i])||fabsf(m[i])>5000.f)return false;
 return fabsf(m[3])<=1.e-4f&&fabsf(m[7])<=1.e-4f&&fabsf(m[11])<=1.e-4f&&fabsf(m[15]-1.f)<=1.e-4f;
}
bool uso4_rig_world(const USO4RigFrame*f,float world[USO4_RIG_BONES][16]){
 if(!f||!world||!matrix(f->root)||memcmp(f->pose.pos,f->root+12,12))return false;
 float rel[USO4_RIG_BONES][16],next[USO4_RIG_BONES][16];
 if(!usm_palette_rigid_decode(f->payload,sizeof f->payload,USO4_RIG_BONES,rel)||
 !usm_palette_world(f->root,(const float (*)[16])rel,USO4_RIG_BONES,next))return false;
 for(unsigned i=0;i<USO4_RIG_BONES;i++){
  if(!matrix(next[i]))return false;
  for(unsigned j=12;j<15;j++)if(fabsf(next[i][j]-f->root[j])>=16.f)return false;
 }
 memcpy(world,next,sizeof next);return true;
}
static bool valid(const USO4RigFrame*f){
 if(!f||!nonzero(f->room,16)||!f->seq||!f->rig||f->sender>=3||!(f->target==USO4_UPSTREAM||(f->target<3&&f->target!=f->sender))||
 f->pose.kind!=USO2_POSE||f->pose.slot!=f->sender||f->pose.seq!=(uint32_t)f->seq||memcmp(f->pose.room,f->room,16))return false;
 USO2Frame p=f->pose;p.slot=0;
 float world[USO4_RIG_BONES][16];return uso2_frame_valid(&p)&&uso4_rig_world(f,world);
}
bool uso4_rig_encode(const USO4RigFrame*f,const uint8_t key[32],uint8_t out[USO4_RIG_SIZE]){
 if(!out||!nonzero(key,32)||!valid(f))return false;
 uint8_t b[USO4_RIG_SIZE]={0};memcpy(b,"U4RG",4);b[4]=4;b[6]=f->sender;b[7]=f->target;memcpy(b+8,f->room,16);
 put(b+24,f->seq,8);put(b+32,f->rig,8);USO2Frame p=f->pose;p.slot=0;
 if(!uso2_encode(&p,key,b+40))return false;
 for(unsigned i=0;i<16;i++){uint32_t bits;memcpy(&bits,&f->root[i],4);put(b+184+4*i,bits,4);}
 memcpy(b+248,f->payload,USO4_RIG_BYTES);
 if(!tag(key,b,b+MAC_OFF))return false;
 memcpy(out,b,sizeof b);return true;
}
bool uso4_rig_decode(const uint8_t*b,size_t n,const uint8_t key[32],const uint8_t room[16],uint64_t expected_rig,USO4RigFrame*out){
 if(!b||n!=USO4_RIG_SIZE||!out||!expected_rig||!nonzero(key,32)||!nonzero(room,16)||memcmp(b,"U4RG",4)||b[4]!=4||b[5]||memcmp(b+8,room,16)||get(b+32,8)!=expected_rig)return false;
 uint8_t mac[32];if(!tag(key,b,mac)||!equal(mac,b+MAC_OFF,32))return false;
 USO4RigFrame f={.sender=b[6],.target=b[7],.seq=get(b+24,8),.rig=expected_rig};
 memcpy(f.room,b+8,16);
 if(!uso2_decode(b+40,USO2_SIZE,key,room,&f.pose)||f.pose.slot!=0)return false;
 f.pose.slot=f.sender;
 for(unsigned i=0;i<16;i++){uint32_t bits=(uint32_t)get(b+184+4*i,4);memcpy(&f.root[i],&bits,4);}
 memcpy(f.payload,b+248,USO4_RIG_BYTES);if(!valid(&f))return false;*out=f;return true;
}
bool uso4_rig_replay_init(USO4RigReplay*r,const uint8_t room[16]){
 if(!r)return false;
 memset(r,0,sizeof*r);if(!nonzero(room,16))return false;
 memcpy(r->room,room,16);r->initialized=true;return true;
}
int uso4_rig_route(const USO4Router*r,USO4RigReplay*replay,const uint8_t*b,size_t n,const USO4Endpoint*src,uint64_t now,const uint64_t expected_rig[3],USO4RigDelivery out[2]){
 if(!r||!r->configured||!replay||!replay->initialized||memcmp(r->room,replay->room,16)||!b||n!=USO4_RIG_SIZE||!expected_rig||!out||now<r->last_clock||now<replay->last_clock||now>=r->deadline||b[6]>=3)return -1;
 replay->last_clock=now;
 unsigned slot=b[6];const USO4Member*m=&r->member[slot];
 if(!active(m,now)||!same(src,&m->endpoint))return -1;
 USO4RigFrame f;if(!uso4_rig_decode(b,n,m->key,r->room,expected_rig[slot],&f)||f.target!=USO4_UPSTREAM||
 (replay->seen[slot]&&f.seq<=replay->last_seq[slot]))return -1;
 USO4RigDelivery next[2]={0};unsigned count=0;
 for(unsigned i=0;i<3;i++)if(i!=slot&&active(&r->member[i],now)){
  f.target=(uint8_t)i;next[count].target=r->member[i].endpoint;
  if(!uso4_rig_encode(&f,r->member[i].key,next[count].packet))return -1;
  count++;
 }
 replay->seen[slot]=true;replay->last_seq[slot]=f.seq;for(unsigned i=0;i<count;i++)out[i]=next[i];return (int)count;
}
bool uso4_rig_peer_receive(const USO4Peer*p,USO4RigReplay*replay,const uint8_t*b,size_t n,const USO4Endpoint*src,uint64_t now,uint64_t expected_rig,USO4RigFrame*out){
 if(!p||!p->configured||!replay||!replay->initialized||memcmp(p->room,replay->room,16)||!out||now<p->last_clock||now<replay->last_clock||now>=p->deadline||!same(&p->host,src))return false;
 replay->last_clock=now;
 USO4RigFrame f;if(!uso4_rig_decode(b,n,p->key,p->room,expected_rig,&f)||f.target!=p->slot||f.sender==p->slot||
 (replay->seen[f.sender]&&f.seq<=replay->last_seq[f.sender]))return false;
 replay->seen[f.sender]=true;replay->last_seq[f.sender]=f.seq;*out=f;return true;
}
