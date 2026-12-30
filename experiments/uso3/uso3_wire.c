#include "uso3_wire.h"
#include <string.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#endif

#define TAG_OFF 40u
static bool nonzero(const uint8_t *p,size_t n){if(!p)return false;unsigned v=0;for(size_t i=0;i<n;++i)v|=p[i];return v!=0;}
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
static bool valid(const USO3Frame*f){return f&&nonzero(f->room,16)&&f->seq&&
 f->sender<USO3_SLOTS&&(f->target==USO3_UPSTREAM||(f->target<USO3_SLOTS&&f->target!=f->sender))&&
 f->kind>=USO3_JOIN&&f->kind<=USO3_BYE&&(f->kind==USO3_SAMPLE||!f->sample);}
static bool endpoint_ok(const USO3Endpoint*e){return e&&e->port&&e->ip[0]&&e->ip[0]<224;}
static bool same(const USO3Endpoint*a,const USO3Endpoint*b){return a&&b&&a->port==b->port&&!memcmp(a->ip,b->ip,4);}
bool uso3_encode(const USO3Frame*f,const uint8_t key[32],uint8_t out[USO3_SIZE]){
 if(!valid(f)||!nonzero(key,32)||!out)return false;
 uint8_t b[USO3_SIZE]={0};memcpy(b,"USO3",4);b[4]=3;b[5]=f->kind;b[6]=f->sender;b[7]=f->target;
 memcpy(b+8,f->room,16);put(b+24,f->seq,8);put(b+32,f->sample,4);
 if(!tag(key,b,b+TAG_OFF))return false;
 memcpy(out,b,sizeof b);return true;
}
bool uso3_decode(const uint8_t*b,size_t n,const uint8_t key[32],const uint8_t room[16],USO3Frame*out){
 if(!b||n!=USO3_SIZE||!out||!nonzero(key,32)||!nonzero(room,16)||memcmp(b,"USO3",4)||b[4]!=3||memcmp(b+8,room,16)||nonzero(b+36,4))return false;
 uint8_t t[32];if(!tag(key,b,t)||!constant_eq(t,b+TAG_OFF,32))return false;
 USO3Frame f={.kind=b[5],.sender=b[6],.target=b[7],.seq=get(b+24,8),.sample=(uint32_t)get(b+32,4)};
 memcpy(f.room,b+8,16);if(!valid(&f))return false;*out=f;return true;
}
bool uso3_router_init(USO3Router*r,const uint8_t room[16],const USO3Endpoint endpoints[3],const uint8_t keys[3][32],uint64_t now,uint64_t room_ms){
 if(!r)return false;
 USO3Router next={0};
 if(!nonzero(room,16)||!endpoints||!keys||!room_ms||room_ms>USO3_MAX_ROOM_MS||now>UINT64_MAX-room_ms){*r=next;return false;}
 for(unsigned i=0;i<USO3_SLOTS;++i){
  if(!endpoint_ok(&endpoints[i])||!nonzero(keys[i],32)){*r=next;return false;}
  for(unsigned j=0;j<i;++j)if(same(&endpoints[j],&endpoints[i])||constant_eq(keys[j],keys[i],32)){*r=next;return false;}
  next.member[i].endpoint=endpoints[i];memcpy(next.member[i].key,keys[i],32);
 }
 memcpy(next.room,room,16);next.deadline=now+room_ms;next.last_clock=now;next.configured=true;*r=next;return true;
}
static bool active(const USO3Member*m,uint64_t now){return m->live&&now>=m->last_seen&&now-m->last_seen<=USO3_MEMBER_TTL_MS;}
int uso3_route(USO3Router*r,const uint8_t*b,size_t n,const USO3Endpoint*src,uint64_t now,USO3Delivery out[2]){
 if(!r||!r->configured||!out||now<r->last_clock)return -1;
 r->last_clock=now;
 if(now>=r->deadline||!endpoint_ok(src)||!b||n!=USO3_SIZE||b[6]>=USO3_SLOTS)return -1;
 unsigned slot=b[6];USO3Member*m=&r->member[slot];
 if(!same(src,&m->endpoint))return -1;
 USO3Frame f;
 if(!uso3_decode(b,n,m->key,r->room,&f)||f.target!=USO3_UPSTREAM||
    (m->seen&&f.seq<=m->last_seq)||(!active(m,now)&&f.kind!=USO3_JOIN))return -1;
 /* Sign all deliveries first; do not partially commit on an encoding error. */
 USO3Delivery deliveries[2]={0};unsigned count=0;
 for(unsigned i=0;i<USO3_SLOTS;++i){
  if(i==slot||!active(&r->member[i],now))continue;
  f.target=(uint8_t)i;
  if(!uso3_encode(&f,r->member[i].key,deliveries[count].packet))return -1;
  deliveries[count].target=r->member[i].endpoint;count++;
 }
 m->seen=true;m->last_seq=f.seq;m->last_seen=now;m->live=f.kind!=USO3_BYE;
 for(unsigned i=0;i<count;++i)out[i]=deliveries[i];
 return (int)count;
}
bool uso3_peer_init(USO3Peer*p,uint8_t slot,const uint8_t room[16],const uint8_t key[32],USO3Endpoint host,uint64_t now,uint64_t room_ms){
 if(!p)return false;
 memset(p,0,sizeof *p);if(slot>=USO3_SLOTS||!nonzero(room,16)||!nonzero(key,32)||!endpoint_ok(&host)||!room_ms||room_ms>USO3_MAX_ROOM_MS||now>UINT64_MAX-room_ms)return false;
 p->slot=slot;p->host=host;p->deadline=now+room_ms;p->last_clock=now;memcpy(p->room,room,16);memcpy(p->key,key,32);p->configured=true;return true;
}
bool uso3_peer_receive(USO3Peer*p,const uint8_t*b,size_t n,const USO3Endpoint*src,uint64_t now,USO3Frame*out){
 if(!p||!p->configured||!out||now<p->last_clock)return false;
 p->last_clock=now;if(now>=p->deadline||!same(&p->host,src))return false;
 USO3Frame f;if(!uso3_decode(b,n,p->key,p->room,&f)||f.target!=p->slot||f.sender==p->slot||
 (p->seen[f.sender]&&f.seq<=p->last_seq[f.sender]))return false;
 p->seen[f.sender]=true;p->last_seq[f.sender]=f.seq;*out=f;return true;
}
