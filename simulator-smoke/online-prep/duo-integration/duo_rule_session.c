#include "duo_rule_session.h"
#include <string.h>
#include <math.h>
#define HELLO 1u
#define ACK 2u
#define SNAP 3u
#define REJECT 4u
static void wr(uint8_t*p,uint32_t x){for(unsigned i=0;i<4;i++)p[i]=(uint8_t)(x>>(8*i));}
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|((uint32_t)p[1]<<8)|((uint32_t)p[2]<<16)|((uint32_t)p[3]<<24);}
static bool nonzero(const uint8_t*p,size_t n){uint8_t x=0;while(n--)x|=*p++;return x;}
static bool eq(const uint8_t*a,const uint8_t*b,size_t n){uint8_t d=0;while(n--)d|=*a++^*b++;return !d;}
void drs_reset(DRSession*s){if(!s)return;volatile uint8_t*p=(volatile uint8_t*)s;for(size_t i=0;i<sizeof *s;i++)p[i]=0;}
bool drs_init(DRSession*s,const DRRules*r,const uint8_t room[16],const uint8_t bind[32],const uint8_t digest[32],const uint8_t key[32],unsigned role,uint32_t session,uint64_t now,DRSMac mac){
 if(!s||!r||!room||!bind||!digest||!key||!nonzero(room,16)||!nonzero(bind,32)||!nonzero(digest,32)||!nonzero(key,32)||role>1||!session||!now||!mac)return false;
 DRState check={0};if(!dr_start(&check,r,session,now))return false;
 drs_reset(s);s->rules=*r;memcpy(s->room,room,16);memcpy(s->binding,bind,32);memcpy(s->digest,digest,32);memcpy(s->key,key,32);s->role=role;s->session=session;s->start=s->clock=s->peer_last=now;s->mac=mac;s->status=DRS_NEGOTIATING;return true;
}
void drs_tick(DRSession*s,uint64_t now){
 if(!s||now<s->clock)return;
 s->clock=now;
 if(s->status==DRS_NEGOTIATING&&now-s->start>=5000)s->status=DRS_INCOMPATIBLE;
 if(s->status==DRS_READY){
 if(now-s->peer_last>=3000){s->state.active=false;s->status=DRS_EXPIRED;}
 else if(s->role==0)dr_tick(&s->state,&s->rules,now);
 }
}
bool drs_send(DRSession*s,uint8_t p[DRS_PACKET],uint64_t now){
 if(!s||!p||!s->mac||now<s->clock)return false;
 drs_tick(s,now);
 if(s->status==DRS_OFF||s->status==DRS_EXPIRED||s->tx==UINT32_MAX)return false;
 memset(p,0,DRS_PACKET);memcpy(p,"DRP1",4);p[4]=2;p[5]=s->status==DRS_INCOMPATIBLE?REJECT:(s->hello?(s->ack&&s->role==0&&s->status==DRS_READY?SNAP:ACK):HELLO);p[6]=s->role;
 wr(p+8,++s->tx);wr(p+12,s->session);memcpy(p+16,s->room,16);memcpy(p+32,s->binding,32);memcpy(p+64,s->digest,32);
 if(p[5]==SNAP){wr(p+96,s->state.score);p[100]=s->state.complete?1u:s->state.active?0u:2u;}
 return s->mac(s->key,p,DRS_TAG_OFF,p+DRS_TAG_OFF);
}
bool drs_receive(DRSession*s,const uint8_t*p,size_t n,uint64_t now){
 if(!s||!p||!s->mac||now<s->clock||n!=DRS_PACKET||memcmp(p,"DRP1",4)||p[4]!=2||p[6]!=1-s->role||p[7]||p[5]<HELLO||p[5]>REJECT||rd(p+12)!=s->session||!eq(p+16,s->room,16)||!eq(p+32,s->binding,32))return false;
 uint8_t tag[32];if(!s->mac(s->key,p,DRS_TAG_OFF,tag)||!eq(tag,p+DRS_TAG_OFF,32))return false;
 if(nonzero(p+101,DRS_TAG_OFF-101)||((p[5]!=SNAP)&&nonzero(p+96,5))||(p[5]==SNAP&&(p[6]!=0||rd(p+96)>1000000||p[100]>2)))return false;
 drs_tick(s,now);if(s->status==DRS_EXPIRED||s->status==DRS_OFF)return false;
 uint32_t seq=rd(p+8);if(!seq||seq<=s->rx)return false;
 s->rx=seq;
 if(!eq(p+64,s->digest,32)||p[5]==REJECT){s->state.active=false;s->status=DRS_INCOMPATIBLE;return false;}
 if(s->status==DRS_INCOMPATIBLE)return false;
 s->peer_last=now;
 /* ACK and SNAP imply peer received our packet, so can recover lost HELLO. */
 s->hello=true;if(p[5]==ACK||p[5]==SNAP)s->ack=true;
 if(s->ack&&s->status==DRS_NEGOTIATING){s->status=DRS_READY;if(s->role==0&&!dr_start(&s->state,&s->rules,s->session,now)){s->status=DRS_INCOMPATIBLE;return false;}}
 if(p[5]==SNAP&&s->role==1&&s->status==DRS_READY){
  uint32_t score=rd(p+96);bool complete=p[100]==1,expired=p[100]==2;
  if(score<s->remote_score||(s->remote_complete&&!complete)||(s->remote_expired&&!expired))return false;
  s->remote_score=score;s->remote_complete=complete;s->remote_expired=expired;
 }
 return true;
}
bool drs_pose(DRSession*s,unsigned role,uint32_t seq,const float pos[3],bool validated_city,uint64_t now){
 if(!s||!pos||role>1||!validated_city||s->role||now<s->clock)return false;
 drs_tick(s,now);if(s->status!=DRS_READY)return false;
 DRObservation o={.seq=seq,.role=(uint8_t)role,.authenticated=true,.city=true,.linked=true};
 for(unsigned i=0;i<3;i++){if(!isfinite(pos[i])||fabsf(pos[i])>5000)return false;o.pos[i]=(int32_t)roundf(pos[i]*100.f);}
 return dr_observe(&s->state,&s->rules,&o,now);
}
