#include "dex7_ram_pair.h"
#include "p114_ramkey.h"
#include <string.h>
static bool nonzero(const uint8_t*p,size_t n){uint8_t x=0;while(n--)x|=*p++;return x!=0;}
static bool overlap(const void*a,size_t an,const void*b,size_t bn){
 uintptr_t x=(uintptr_t)a,y=(uintptr_t)b;return x<=y?y-x<an:x-y<bn;
}
static bool binding_ok(const d7_binding*b){return b&&b->generation&&nonzero(b->pair,16)&&nonzero(b->phone,16)&&nonzero(b->watch,16)&&memcmp(b->phone,b->watch,16);}
static bool same_binding(const d7_binding*a,const d7_binding*b){return a->generation==b->generation&&!memcmp(a->pair,b->pair,16)&&!memcmp(a->phone,b->phone,16)&&!memcmp(a->watch,b->watch,16);}
void d7_ram_revoke(d7_ram_pair*p){if(p){p114_wipe(p,sizeof *p);p->started_once=true;}}
static bool live(d7_ram_pair*p){
 if(!p||!p->active)return false;
 if(!p->p.owner_live(p->p.ctx,&p->binding)){d7_ram_revoke(p);return false;}return true;
}
static bool attempt_live(void*v,const d7_binding*b){
 d7_ram_pair*p=v;
 /* No destructive pair-wide mutation reentrantly while inner d7 is using state. */
 return p&&p->active&&same_binding(&p->binding,b)&&p->p.owner_live(p->p.ctx,b);
}
static bool nonce(void*v,uint8_t*out,size_t n){
 d7_ram_pair*p=v;if(!p||!p->active||n!=32)return false;
 if(p->role==D7_PHONE)return p->p.phone_random(p->p.ctx,out,n);
 const uint8_t domain[]="DexLink-v7 RAM watch challenge counter v1";
 uint8_t material[sizeof domain-1+64];memcpy(material,domain,sizeof domain-1);
 uint8_t*q=material+sizeof domain-1;memcpy(q,p->binding.pair,16);memcpy(q+16,p->binding.phone,16);memcpy(q+32,p->binding.watch,16);
 for(unsigned i=0;i<8;i++){q[48+i]=(uint8_t)(p->binding.generation>>(56-8*i));q[56+i]=(uint8_t)(p->counter>>(56-8*i));}
 bool ok=p->counter&&p114_hmac_sha256(p->root,32,material,sizeof material,out);p114_wipe(material,sizeof material);return ok;
}
bool d7_ram_provision(d7_ram_pair*p,const d7_ram_policy*q,const d7_binding*b,unsigned role,uint8_t root[32],bool confirmed){
 if(!root)return false;
 if((p&&overlap(p,sizeof *p,root,32))||(b&&overlap(b,sizeof *b,root,32))||(q&&overlap(q,sizeof *q,root,32))||
 (p&&b&&overlap(p,sizeof *p,b,sizeof *b))||(p&&q&&overlap(p,sizeof *p,q,sizeof *q)))return false;
 bool ok=p&&!p->started_once&&q&&q->owner_live&&q->traffic_idle&&q->ram_qualified&&q->owner_qualified&&q->enrollment_qualified&&q->monotonic_qualified&&q->revoke_barrier_qualified&&confirmed&&binding_ok(b)&&nonzero(root,32)&&((role==D7_WATCH&&q->local_tap_qualified&&q->consume_local_tap)||(role==D7_PHONE&&q->phone_rng_qualified&&q->phone_random&&q->phone_wake_qualified&&q->authorize_phone_wake));
 if(ok)ok=q->owner_live(q->ctx,b)&&q->traffic_idle(q->ctx);
 if(!ok){p114_wipe(root,32);return false;}
 memset(p,0,sizeof *p);p->p=*q;p->binding=*b;p->role=(uint8_t)role;memcpy(p->root,root,32);p114_wipe(root,32);p->active=p->started_once=true;
 return live(p);
}
bool d7_ram_open(d7_ram_pair*p,uint32_t now){
 if(!live(p)||!p->p.traffic_idle(p->p.ctx))return false;
 if(p->attempt.started_once&&!p->attempt.closed&&d7_tick(&p->attempt,now))return false;
 if(p->counter&&(uint32_t)(now-p->last_attempt)<1000u)return false;
 if(!p->counter||(uint32_t)(now-p->rate_start)>=60000u){p->rate_start=now;p->rate_count=0;}
 if(p->rate_count>=6u||!live(p))return false;
 bool admitted=p->role==D7_WATCH?p->p.consume_local_tap(p->p.ctx,&p->binding):
 p->p.authorize_phone_wake(p->p.ctx,&p->binding);
 if(!admitted||!live(p))return false;
 if(p->counter==UINT64_MAX){d7_ram_revoke(p);return false;}
 ++p->counter;p->last_attempt=now;++p->rate_count; /* never reset while same root is retained, even on failed attempt */
 d7_close(&p->attempt);memset(&p->attempt,0,sizeof p->attempt);
 d7_policy q={.ctx=p,.alive=attempt_live,.random=nonce,.storage_qualified=true,.entropy_qualified=true,.owner_qualified=true,.local_tap_qualified=true};
 uint8_t k[32];memcpy(k,p->root,32);bool ok=d7_init(&p->attempt,&q,&p->binding,p->role,k,now);
 return live(p)&&ok;
}
bool d7_ram_start(d7_ram_pair*p,uint8_t out[D7_FRAME],uint32_t now){
 if(p&&out&&overlap(p,sizeof *p,out,D7_FRAME)){d7_ram_revoke(p);return false;}
 bool ok=live(p)&&d7_phone_start(&p->attempt,out,now);if(!live(p))ok=false;if(!ok&&out)p114_wipe(out,D7_FRAME);return ok;
}
bool d7_ram_receive(d7_ram_pair*p,const uint8_t*in,size_t n,uint8_t out[D7_FRAME],size_t*used,uint32_t now){
 if((p&&used&&overlap(p,sizeof *p,used,sizeof *used))||(p&&out&&overlap(p,sizeof *p,out,D7_FRAME))||
 (p&&in&&overlap(p,sizeof *p,in,n))||(in&&out&&overlap(in,n,out,D7_FRAME))||
 (used&&in&&overlap(used,sizeof *used,in,n))||(used&&out&&overlap(used,sizeof *used,out,D7_FRAME))){d7_ram_revoke(p);return false;}
 if(used)*used=0;
 bool ok=live(p)&&d7_receive(&p->attempt,in,n,out,used,now);
 if(!live(p)||!ok){if(used)*used=0;if(out)p114_wipe(out,D7_FRAME);return false;}return true;
}
bool d7_ram_take(d7_ram_pair*p,uint8_t out[32],uint32_t now){
 if(p&&out&&overlap(p,sizeof *p,out,32)){d7_ram_revoke(p);return false;}
 bool ok=live(p)&&d7_take(&p->attempt,out,now);
 if(!live(p)||!ok){if(out)p114_wipe(out,32);return false;}return true;
}
void d7_ram_end_attempt(d7_ram_pair*p){if(p)d7_close(&p->attempt);}
