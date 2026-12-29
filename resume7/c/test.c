#include "dex7_resume.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
typedef struct{bool live;uint8_t base;uint64_t gen;} env;
static bool alive(void*v,const d7_binding*b){env*e=v;return e->live&&e->gen==b->generation;}
static bool random_bytes(void*v,uint8_t*p,size_t n){env*e=v;for(size_t i=0;i<n;i++)p[i]=(uint8_t)(e->base+i);return true;}
static d7_binding bind(void){d7_binding b={.generation=9};for(unsigned i=0;i<16;i++){b.pair[i]=(uint8_t)(0x20+i);b.phone[i]=(uint8_t)(0x40+i);b.watch[i]=(uint8_t)(0x60+i);}return b;}
static void root(uint8_t*p){for(unsigned i=0;i<32;i++)p[i]=(uint8_t)(i+1);}
static void start(d7_resume*s,env*e,d7_binding*b,unsigned role,uint32_t now){
 uint8_t k[32];root(k);d7_policy p={.ctx=e,.alive=alive,.random=random_bytes,.storage_qualified=true,.entropy_qualified=true,.owner_qualified=true,.local_tap_qualified=true};
 assert(d7_init(s,&p,b,role,k,now));for(unsigned i=0;i<32;i++)assert(k[i]==0);
}
static void hex(const char*name,const uint8_t*b,size_t n){printf("%s=",name);for(size_t i=0;i<n;i++)printf("%02x",b[i]);puts("");}
static void closed(d7_resume*s){assert(s->closed&&!s->ready);for(unsigned i=0;i<32;i++)assert(!s->secret[i]&&!s->mac[i]&&!s->kdf[i]);}
int main(void){
 d7_binding b=bind();env pe={true,0x80,9},we={true,0xa0,9};d7_resume p={0},w={0};
 start(&p,&pe,&b,D7_PHONE,0);start(&w,&we,&b,D7_WATCH,0);
 uint8_t a[D7_FRAME],c[D7_FRAME],d[D7_FRAME],e[D7_FRAME],unused[D7_FRAME],sp[32],sw[32];size_t n;
 assert(d7_phone_start(&p,a,1));hex("m1",a,sizeof a);
 assert(d7_receive(&w,a,sizeof a,c,&n,2)&&n==sizeof c);hex("m2",c,sizeof c);
 assert(d7_receive(&p,c,sizeof c,d,&n,3)&&n==sizeof d);hex("m3",d,sizeof d);
 assert(d7_receive(&w,d,sizeof d,e,&n,4)&&n==sizeof e);hex("m4",e,sizeof e);
 assert(d7_receive(&p,e,sizeof e,unused,&n,5)&&n==0);
 assert(d7_take(&w,sw,6)&&d7_take(&p,sp,6)&&!memcmp(sp,sw,32));hex("secret",sp,32);closed(&p);closed(&w);
 assert(!d7_take(&p,sp,7));closed(&p);
 // Replayed M1 produces a fresh watch challenge; old M3 cannot complete.
 d7_resume replay={0};we.base=0xc0;start(&replay,&we,&b,D7_WATCH,0);
 assert(d7_receive(&replay,a,sizeof a,unused,&n,1)&&memcmp(unused,c,sizeof c));
 assert(!d7_receive(&replay,d,sizeof d,unused,&n,2)&&n==0);closed(&replay);
 // Wrong peer pin, generation rollback, tampered proof, role reflection.
 d7_resume wrong={0};d7_binding wb=b;wb.phone[0]^=1;start(&wrong,&we,&wb,D7_WATCH,0);
 assert(!d7_receive(&wrong,a,sizeof a,unused,&n,1));closed(&wrong);
 env owner={true,0x90,10};wb=b;wb.generation=10;d7_resume rolled={0};start(&rolled,&owner,&wb,D7_WATCH,0);
 assert(!d7_receive(&rolled,a,sizeof a,unused,&n,1));closed(&rolled);
 d7_resume corrupt={0};start(&corrupt,&we,&b,D7_WATCH,0);memcpy(unused,a,sizeof a);unused[153]^=1;
 assert(!d7_receive(&corrupt,unused,sizeof unused,c,&n,1));closed(&corrupt);
 d7_resume reflect={0};start(&reflect,&pe,&b,D7_PHONE,0);assert(d7_phone_start(&reflect,c,1));
 assert(!d7_receive(&reflect,c,sizeof c,unused,&n,2));closed(&reflect);
 // Same nonce is rejected, neither endpoint may reuse the peer nonce.
 d7_resume same={0};we.base=0x80;start(&same,&we,&b,D7_WATCH,0);
 assert(!d7_receive(&same,a,sizeof a,unused,&n,1));closed(&same);
 // Expiry and revocation close and wipe; readiness alone doesn't grant media.
 d7_resume expire={0};start(&expire,&pe,&b,D7_PHONE,UINT32_MAX-5);
 assert(d7_tick(&expire,9993));assert(!d7_tick(&expire,9994));closed(&expire);
 d7_resume revoke={0};start(&revoke,&pe,&b,D7_PHONE,0);pe.live=false;
 assert(!d7_phone_start(&revoke,c,1));closed(&revoke);
 // Storage/owner gate refusal consumes supplied root.
 d7_resume blocked={0};uint8_t k[32];root(k);d7_policy policy={.ctx=&we,.alive=alive,.random=random_bytes,.entropy_qualified=true,.owner_qualified=true,.local_tap_qualified=true};
 assert(!d7_init(&blocked,&policy,&b,D7_WATCH,k,0));for(unsigned i=0;i<32;i++)assert(k[i]==0);
 // Overlapping output/used rejected before writing to caller data.
 d7_resume alias={0};start(&alias,&we,&b,D7_WATCH,0);
 union{uint8_t wire[D7_FRAME];size_t used;} overlap;memcpy(overlap.wire,a,D7_FRAME);
 assert(!d7_receive(&alias,a,D7_FRAME,overlap.wire,&overlap.used,1));closed(&alias);
 assert(!memcmp(overlap.wire,a,D7_FRAME));
 puts("PASS C resume, exact nonce binding, replay, rollback, peer pin, tamper, reflection, expiry, revoke, one-use");
}
