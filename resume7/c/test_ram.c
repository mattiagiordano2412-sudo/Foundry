#include "dex7_ram_pair.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
typedef struct{bool live,tap,idle;unsigned draws;uint8_t base;} env;
static bool live(void*v,const d7_binding*b){return ((env*)v)->live&&b->generation==1;}
static bool tap(void*v,const d7_binding*b){(void)b;env*e=v;bool t=e->tap;e->tap=false;return t;}
static bool idle(void*v){return ((env*)v)->idle;}
static bool rng(void*v,uint8_t*b,size_t n){env*e=v;++e->draws;for(size_t i=0;i<n;i++)b[i]=(uint8_t)(e->base+i+e->draws);return true;}
static void provision(d7_ram_pair*p,env*e,unsigned role){
 d7_binding b={.generation=1};uint8_t k[32];for(unsigned i=0;i<32;i++)k[i]=(uint8_t)(i+1);
 for(unsigned i=0;i<16;i++){b.pair[i]=(uint8_t)(i+1);b.phone[i]=(uint8_t)(i+21);b.watch[i]=(uint8_t)(i+41);}
 d7_ram_policy q={.ctx=e,.owner_live=live,.consume_local_tap=tap,.authorize_phone_wake=tap,.traffic_idle=idle,.phone_random=rng,.ram_qualified=true,.owner_qualified=true,.local_tap_qualified=true,.enrollment_qualified=true,.monotonic_qualified=true,.revoke_barrier_qualified=true,.phone_rng_qualified=true,.phone_wake_qualified=true};
 assert(d7_ram_provision(p,&q,&b,role,k,true));for(unsigned i=0;i<32;i++)assert(!k[i]);
}
static void handshake(d7_ram_pair*p,d7_ram_pair*w,env*pe,env*we,uint8_t key[32],uint8_t watchWire[D7_FRAME],uint32_t now){
 uint8_t a[D7_FRAME],b[D7_FRAME],z[32];size_t n;
 pe->tap=we->tap=true;assert(d7_ram_open(p,now)&&d7_ram_open(w,now));
 assert(!d7_ram_open(w,now));assert(d7_ram_start(p,a,now));
 assert(d7_ram_receive(w,a,sizeof a,watchWire,&n,now)&&n==D7_FRAME);
 assert(d7_ram_receive(p,watchWire,D7_FRAME,b,&n,now)&&n==D7_FRAME);
 assert(d7_ram_receive(w,b,D7_FRAME,a,&n,now)&&n==D7_FRAME);
 assert(d7_ram_receive(p,a,D7_FRAME,b,&n,now)&&n==0);
 assert(d7_ram_take(p,key,now)&&d7_ram_take(w,z,now)&&!memcmp(key,z,32));
}
int main(void){
 env pe={true,false,true,0,0x80},we={true,false,true,0,0};d7_ram_pair p={0},w={0};
 provision(&p,&pe,D7_PHONE);provision(&w,&we,D7_WATCH);
 assert(!d7_ram_open(&p,0)&&!d7_ram_open(&w,0));uint8_t k1[32],k2[32],a[D7_FRAME],b[D7_FRAME];
 handshake(&p,&w,&pe,&we,k1,a,0);
 assert(p.active&&w.active&&w.counter==1&&we.draws==0);
 handshake(&p,&w,&pe,&we,k2,b,600001);
 assert(memcmp(k1,k2,32)&&memcmp(a+90,b+90,32)&&w.counter==2);
 // A failed attempt still consumes unique counter and never resets pair.
 we.tap=true;assert(d7_ram_open(&w,700000));assert(w.counter==3);d7_ram_end_attempt(&w);
 we.tap=true;assert(!d7_ram_open(&w,700001));assert(w.counter==3);assert(d7_ram_open(&w,701000));assert(w.counter==4);d7_ram_end_attempt(&w);
 we.idle=false;we.tap=true;assert(!d7_ram_open(&w,800000));we.idle=true;
 w.counter=UINT64_MAX;we.tap=true;assert(!d7_ram_open(&w,800001)&&!w.active);
 for(unsigned i=0;i<32;i++)assert(!w.root[i]);
 pe.live=false;assert(!d7_ram_open(&p,900000)&&!p.active);
 for(unsigned i=0;i<32;i++)assert(!p.root[i]);
 // Six admitted attempts per 60s window, then no counter consumption.
 d7_ram_pair rate={0};we.live=true;we.idle=true;provision(&rate,&we,D7_WATCH);
 for(unsigned i=0;i<6;i++){we.tap=true;assert(d7_ram_open(&rate,1000*i));d7_ram_end_attempt(&rate);}
 we.tap=true;assert(!d7_ram_open(&rate,6000)&&rate.counter==6);
 assert(d7_ram_open(&rate,60000)&&rate.counter==7);d7_ram_end_attempt(&rate);
 d7_ram_revoke(&rate);
 puts("PASS RAM pair retained across 600s, fresh counter/secret, tap and idle gate, failed attempt counter, overflow and revoke wipe");
}
