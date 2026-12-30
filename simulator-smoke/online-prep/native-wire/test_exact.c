#include <stdio.h>
#include <math.h>
#include <string.h>
#include <stdint.h>
#include <stdbool.h>
#include <assert.h>
#include <stdlib.h>
#ifdef SANS_SERVO
#include "playout.base.h"
#else
#include "playout.h"
#endif
static Playout s;
static float I[16]={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}, root[16], w[66][16], o[16], b[66][16];
static unsigned sample;
static uint64_t hash=1469598103934665603ull;
static void record(const void*p,size_t n){const uint8_t*x=p;for(size_t i=0;i<n;i++){hash^=x[i];hash*=1099511628211ull;}}
typedef struct {uint32_t t,a,seq;} P;
static P q[1800];
static uint32_t rng=7331;
static uint32_t rnd(void){rng^=rng<<13;rng^=rng>>17;return rng^=rng<<5;}
static int cmp(const void *a,const void *b){const P*x=a,*y=b;return (x->a>y->a)-(x->a<y->a);}
static void pose(float x,float phase){
 memcpy(root,I,64);root[12]=x;
 for(int k=0;k<66;k++){
  memcpy(w[k],I,64);float t=phase+k*.04f;
  w[k][0]=cosf(t);w[k][1]=sinf(t);w[k][4]=-sinf(t);w[k][5]=cosf(t);
  w[k][12]=x+k*.011f;w[k][13]=.4f*sinf(t);
 }
}
int main(void){
 int n=0;
 for(unsigned i=0;i<1800;i++){
  if(rnd()%1000<85)continue;
  unsigned t=i*33;q[n++]=(P){t,t+8+rnd()%106+(rnd()%100<6?170:0),i+1};
 }
 qsort(q,n,sizeof q[0],cmp);
 unsigned idx=0,rendered=0,stops=0,fast=0,back=0,miss=0,regular=0;
 double mse=0,mae=0,maxv=0;float last=0;bool had=false;uint64_t prev=0;
 for(uint32_t t=0;t<59000;t+=16){
  while(idx<(unsigned)n&&q[idx].a<=t){
   P p=q[idx++];pose(p.t*.006f,p.t*.003f);
   queue_pose(&s,100000+p.a,50000+p.t,p.seq,root,w);
  }
  if(!present_pose(&s,100000+t,o,b,&sample)){had=false;miss++;continue;}
  record(o,sizeof o);record(b,sizeof b);record(&sample,sizeof sample);
  if(had&&t>4000){
   double expected=(t-prev)*.006,dx=(double)o[12]-last,r=dx/expected,err=fabs(r-1.);
   if(r<.05)stops++;
   if(r>1.3)fast++;
   if(r<-.001)back++;
   if(r>.7&&r<1.3)regular++;
   if(r>maxv)maxv=r;
   mae+=err;mse+=err*err;rendered++;
  }
  for(int k=0;k<66;k++)assert(fabsf(b[k][12]-o[12]-k*.011f)<.01f);
  had=true;last=o[12];prev=t;
 }
 printf("frames=%u near-normal=%u hold=%u fast=%u backwards=%u hidden=%u mean abs rel speed error=%.5f RMS=%.5f max ratio=%.3f reorders=%u late=%u\n",rendered,regular,stops,fast,back,miss,mae/rendered,sqrt(mse/rendered),maxv,s.reorders,s.late);
 printf("pose byte hash %016llx\n",(unsigned long long)hash);assert(!back&&rendered>3100);
}
