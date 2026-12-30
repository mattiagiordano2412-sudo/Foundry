#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "uniform_epoch.h"
typedef struct {uint8_t before[16];uint32_t vc[256][4],pc[32][4];uint8_t after[16];} State;
typedef struct {uint32_t v[96][4],p[8][4],gv[96][4],gp[8][4];USMUniformEpoch seen;uint8_t kind,pc,shadow,valid;uint64_t calls,checks;} Prog;
static uint32_t rng=0x12345678;static uint32_t rnd(void){rng^=rng<<13;rng^=rng>>17;return rng^=rng<<5;}
static void init(Prog*p,unsigned id,bool fail){memset(p,0,sizeof*p);p->kind=id%3;p->pc=id%4!=0;p->shadow=!fail;memset(p->v,255,sizeof p->v);memset(p->p,255,sizeof p->p);}
static void vc(Prog*p,const State*s,bool bypass){p->checks++;
 if(!p->kind){int a=0,b=95;if(p->shadow&&!bypass&&p->valid){while(a<96&&!memcmp(p->v[a],s->vc[a],16))a++;if(a==96)return;while(!memcmp(p->v[b],s->vc[b],16))b--;}size_t n=(b-a+1)*16;p->calls++;memcpy(p->gv[a],s->vc[a],n);if(p->shadow)memcpy(p->v[a],s->vc[a],n);}
 else for(int r=0;r<96;r+=p->kind==1?7:23)if(bypass||!p->shadow||memcmp(p->v[r],s->vc[r],16)){p->calls++;memcpy(p->gv[r],s->vc[r],16);if(p->shadow)memcpy(p->v[r],s->vc[r],16);}
 p->valid=1;
}
static void pc(Prog*p,const State*s,bool bypass){p->checks++;if(bypass||!p->shadow||memcmp(p->p,s->pc,sizeof p->p)){p->calls++;memcpy(p->gp,s->pc,sizeof p->gp);if(p->shadow)memcpy(p->p,s->pc,sizeof p->p);}}
static void old(Prog*p,const State*s,bool b){vc(p,s,b);if(p->pc)pc(p,s,b);}
static void fast(Prog*p,const State*s,USMUniformEpoch e,bool b){if(usm_uniform_check(e.vc,p->seen.vc,p->shadow,b)){bool had=p->shadow;vc(p,s,b);p->seen.vc=usm_uniform_seen(e.vc,had&&p->shadow,b);}if(p->pc&&usm_uniform_check(e.pc,p->seen.pc,p->shadow,b)){bool had=p->shadow;pc(p,s,b);p->seen.pc=usm_uniform_seen(e.pc,had&&p->shadow,b);}}
static void patch(State*s,USMUniformEpoch*e,uint32_t off,uint32_t len,uint32_t v){assert(off<=sizeof*s&&len<=sizeof*s-off);for(unsigned i=0;i<len;i++)((uint8_t*)s)[off+i]=(uint8_t)(v>>(8*(i&3)));if(e&&usm_uniform_overlap(off,len,offsetof(State,vc),96*16))usm_uniform_advance(&e->vc);if(e&&usm_uniform_overlap(off,len,offsetof(State,pc),8*16))usm_uniform_advance(&e->pc);}
static void equal(const Prog*a,const Prog*b){assert(a->calls==b->calls);assert(!memcmp(a->gv,b->gv,sizeof a->gv));assert(!memcmp(a->gp,b->gp,sizeof a->gp));assert(!memcmp(a->v,b->v,sizeof a->v));assert(!memcmp(a->p,b->p,sizeof a->p));}
static uint64_t ns(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (uint64_t)t.tv_sec*1000000000+t.tv_nsec;}
static volatile uint64_t sink;
static void bench(unsigned k,bool f,double*out,uint64_t*checks){static Prog p[32];State s={0};USMUniformEpoch e={1,1};for(unsigned i=0;i<32;i++)init(&p[i],i,false);rng=0x12345678;uint64_t t=ns();for(unsigned i=0;i<600000;i++){unsigned n=(i%2)?3:0;if(k==1||k==2||(k==3&&i%3==0))patch(&s,f?&e:NULL,offsetof(State,vc)+(rnd()%96)*16,16,rnd());if(k==2||(k==3&&i%11==0))patch(&s,f?&e:NULL,offsetof(State,pc)+(rnd()%8)*16,16,rnd());if(f)fast(&p[n],&s,e,false);else old(&p[n],&s,false);}*out=(ns()-t)/1e6;*checks=0;for(unsigned i=0;i<32;i++){*checks+=p[i].checks;sink+=p[i].calls;}}
int main(void){assert(usm_uniform_seen(11,false,false)==0);assert(usm_uniform_check(11,0,true,false));assert(!usm_uniform_overlap(10,0,10,16));assert(!usm_uniform_overlap(0,10,10,16));assert(!usm_uniform_overlap(26,2,10,16));assert(usm_uniform_overlap(9,2,10,16));assert(usm_uniform_overlap(25,2,10,16));assert(usm_uniform_overlap(0,100,10,16));static Prog a[32],b[32];State s={0};USMUniformEpoch e={1,1};for(unsigned i=0;i<32;i++){init(&a[i],i,i%11==0);init(&b[i],i,i%11==0);}for(unsigned i=0;i<200000;i++){if(rnd()&1){uint32_t off=rnd()%sizeof s,len=rnd()%65;if(len>sizeof s-off)len=sizeof s-off;patch(&s,&e,off,len,rnd());}if(i==150000)e.vc=UINT64_MAX-1,e.pc=UINT64_MAX-1;unsigned p=rnd()%32;if(i==10000||i==20000||i==30000){unsigned q=i==10000?0:i==20000?11:22;a[q].shadow=b[q].shadow=1;memset(a[q].v,255,sizeof a[q].v);memset(b[q].v,255,sizeof b[q].v);memset(a[q].p,255,sizeof a[q].p);memset(b[q].p,255,sizeof b[q].p);}bool bypass=(i%997==0)||(i>=150000&&i%13==0);old(&a[p],&s,bypass);fast(&b[p],&s,e,bypass);equal(&a[p],&b[p]);}puts("200000 exact shadow/GL bytes+upload-call equality cases; overlap/cache-off/no-shadow/saturation PASS");for(unsigned k=0;k<4;k++){double x,y;uint64_t p,q;bench(k,false,&x,&p);bench(k,true,&y,&q);printf("scenario=%u baseline=%.3fms candidate=%.3fms checks=%llu->%llu reduction=%.1f%%\n",k,x,y,(unsigned long long)p,(unsigned long long)q,100.*(1.-(double)q/p));}return 0;}
