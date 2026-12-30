#include "duo_rules.h"
#include <string.h>
#define MAX_SCORE 1000000u
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|((uint32_t)p[1]<<8)|((uint32_t)p[2]<<16)|((uint32_t)p[3]<<24);}
static void wr(uint8_t*p,uint32_t x){for(unsigned i=0;i<4;i++)p[i]=(uint8_t)(x>>(8*i));}
static bool valid(const DRRules*r){
 if(!r||!r->revision||!r->objective||r->radius_cm<100||r->radius_cm>3000||r->hold_ms<100||r->hold_ms>3000||r->timeout_ms<r->hold_ms+100||r->timeout_ms>120000||!r->reward||r->reward>1000||!r->skin_mask||(r->skin_mask&~15u))return false;
 for(unsigned i=0;i<3;i++)if(r->center[i]<-500000||r->center[i]>500000)return false;
 return true;
}
bool dr_decode(const uint8_t*p,size_t n,DRRules*r){
 if(!p||!r||n!=DR_RULE_BYTES||memcmp(p,"DRULE1\0\0",8))return false;
 DRRules x={.revision=rd(p+8),.objective=rd(p+12),.radius_cm=rd(p+16),.hold_ms=rd(p+20),.timeout_ms=rd(p+24),.reward=rd(p+28),.skin_mask=rd(p+32)};
 for(unsigned i=0;i<3;i++)x.center[i]=(int32_t)rd(p+36+4*i);
 if(!valid(&x))return false;
 *r=x;return true;
}
bool dr_name(const char*n){if(!n)return false;unsigned i;for(i=0;i<21&&n[i];i++){unsigned c=(unsigned char)n[i];if(!((c>='A'&&c<='Z')||(c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'||c=='-'))return false;}return i>=1&&i<=20;}
bool dr_skin(const DRRules*r,unsigned slot){return valid(r)&&slot<4&&(r->skin_mask&(1u<<slot));}
static bool start(DRState*s,const DRRules*r,uint32_t session,uint64_t now,uint8_t required){
 if(!s||!valid(r)||!session||!now||s->active||session<=s->session)return false;
 uint32_t score=s->score;
 *s=(DRState){.objective=r->objective,.revision=r->revision,.session=session,.score=score,.started=now,.clock=now,.active=true,.required=required};return true;
}
bool dr_start(DRState*s,const DRRules*r,uint32_t session,uint64_t now){return start(s,r,session,now,3);}
bool dr_start_solo(DRState*s,const DRRules*r,uint32_t session,uint64_t now){return start(s,r,session,now,1);}
bool dr_tick(DRState*s,const DRRules*r,uint64_t now){
 if(!s||!r||!s->active||s->revision!=r->revision||s->objective!=r->objective||now<s->clock)return false;
 s->clock=now;
 if(now-s->started>=r->timeout_ms){s->active=false;s->inside[0]=s->inside[1]=0;s->arrived=0;}
 return s->active;
}
bool dr_observe(DRState*s,const DRRules*r,const DRObservation*o,uint64_t now){
 if(!o||!o->authenticated||!o->linked||!o->city||o->role>1||!dr_tick(s,r,now))return false;
 unsigned i=o->role,b=1u<<i;if(!(s->required&b))return false;uint32_t d=o->seq-s->last[i];
 if((s->seen&b)&&(!d||d>=0x80000000u))return false;
 int64_t dist=0;
 for(unsigned j=0;j<3;j++){if(o->pos[j]<-500000||o->pos[j]>500000)return false;int64_t a=(int64_t)o->pos[j]-r->center[j];dist+=a*a;}
 s->seen|=b;s->last[i]=o->seq;
 /* Both observations must stay in the target over consecutive host-received
    samples. No claim trusted from remote. Timeout stale per-role data. */
 static const uint64_t gap=350;
 /* last observation time stored as last_seen separate from inside start */
 if(!s->last_seen[i]||now<s->last_seen[i]||now-s->last_seen[i]>gap){s->inside[i]=0;s->arrived&=(uint8_t)~b;}
 s->last_seen[i]=now;
 if(dist>(int64_t)r->radius_cm*r->radius_cm){s->inside[i]=0;s->arrived&=(uint8_t)~b;}
 else {if(!s->inside[i])s->inside[i]=now;if(now-s->inside[i]>=r->hold_ms)s->arrived|=b;}
 unsigned other=1-i;
 if(s->last_seen[other]&&(now<s->last_seen[other]||now-s->last_seen[other]>gap)){s->inside[other]=0;s->arrived&=(uint8_t)~(1u<<other);}
 if((s->arrived&s->required)==s->required){s->score=s->score>MAX_SCORE-r->reward?MAX_SCORE:s->score+r->reward;s->complete=1;s->active=false;}
 return true;
}
bool dr_save(const DRState*s,uint8_t p[DR_SAVE_BYTES]){
 if(!s||!p||s->active||s->score>MAX_SCORE)return false;
 memset(p,0,DR_SAVE_BYTES);memcpy(p,"DRSAVE2\0",8);wr(p+8,s->revision);wr(p+12,s->objective);wr(p+16,s->session);wr(p+20,s->score);return true;
}
bool dr_restore(DRState*s,const DRRules*r,const uint8_t*p,size_t n){
 if(!s||!valid(r)||!p||s->active)return false;
 DRState x={.objective=r->objective,.revision=r->revision};
 if(n==16&&!memcmp(p,"DRSAVE1\0",8)){x.score=rd(p+8);x.session=rd(p+12);}
 else if(n==DR_SAVE_BYTES&&!memcmp(p,"DRSAVE2\0",8)){
  if(!rd(p+8)||rd(p+8)>r->revision||rd(p+12)!=r->objective||rd(p+24)||rd(p+28))return false;
  x.session=rd(p+16);x.score=rd(p+20);
 }else return false;
 if(x.score>MAX_SCORE)return false;
 *s=x;return true;
}
