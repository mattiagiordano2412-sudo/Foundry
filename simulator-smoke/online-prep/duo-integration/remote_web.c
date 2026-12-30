/* Native-only receiver web: owner asset material + original spline/emitter.
   No local actor writes, no transmitted pointers, no invented trajectory. */
#include "remote_web.h"
#include "android_heap.h"
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
static bool span(uint32_t p,size_t n){return p&&n&&p<0x80000000u&&n<=0x80000000u-p&&usm_heap_contains(H(p))&&usm_heap_contains(H(p+n-1));}
static uint32_t bits(float f){uint32_t x;memcpy(&x,&f,4);return x;}
static bool finite3(const float*p){return isfinite(p[0])&&isfinite(p[1])&&isfinite(p[2])&&fabsf(p[0])<5000&&fabsf(p[1])<5000&&fabsf(p[2])<5000;}
static bool typed(uint32_t a){return span(a,0x17c)&&LD32(a)==0x87e738u;}
static uint32_t call_this(Ctx*c,uint32_t fn,uint32_t self,int n,const uint32_t*args){
 uint32_t ecx=c->ecx,target=c->target,top=c->ftop,depth=c->fdepth;uint16_t sw=c->fsw,cw=c->fcw;
 unsigned char fp[sizeof c->st];memcpy(fp,c->st,sizeof fp);
 c->ecx=self;uint32_t r=guest_call(fn,n,args);c->ecx=ecx;c->target=target;c->ftop=top;c->fdepth=depth;c->fsw=sw;c->fcw=cw;memcpy(c->st,fp,sizeof fp);return r;
}
static uint32_t call_plain(Ctx*c,uint32_t fn,int n,const uint32_t*args){return call_this(c,fn,c->ecx,n,args);}
typedef struct{uint32_t vb,ib,offset,verts,idx;uint64_t time;unsigned serial,sample;bool remote,idle;} Rec;
static Rec ring[64];static unsigned head,seq;static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static void record_mesh(uint32_t mesh,bool remote,bool idle,unsigned sample){
 if(!span(mesh,0x40))return;uint32_t n=LD32(mesh+8),arr=LD32(mesh+0xc);
 if(n!=1||!span(arr,8))return;uint32_t sec=LD32(arr+4);if(!span(sec,0x60))return;
 uint32_t verts=LD32(sec+0x38),prim=LD32(sec+0x28),idx=LD32(sec+0x2c),stride=LD32(sec+0x48),vb=LD32(sec+0x44),ib=LD32(sec+0x34),off=LD32(sec+0x4c);
 if(!vb||!ib||stride!=24||prim!=5||verts>124||!verts||idx>184||idx<4||off>0x10000000u)return;
 pthread_mutex_lock(&lock);unsigned serial=++seq;ring[head++%64]=(Rec){vb,ib,off,verts,idx,usm_now_ns(),serial,sample,remote,idle};pthread_mutex_unlock(&lock);
}
void local_web_mesh_probe(Ctx*c){
 if(!span(c->esp,20))return;uint32_t ra=LD32(c->esp);
 if(ra!=0x407f07u&&ra!=0x407f73u)return;
 uint32_t mesh=LD32(c->esp+4);
 for(unsigned i=0;i<2;i++){uint32_t a=LD32(i?0x9582b4u:0x958218u);
  if(!typed(a)||!(LD32(a+4)&0x200u))continue;
  for(unsigned j=0;j<3;j++)if(mesh==LD32(a+0x150+j*4)){record_mesh(mesh,false,false,0);return;}
 }
}
unsigned remote_web_gpu_match(uint32_t vb,uint32_t ib,uint32_t off,int32_t base,uint32_t stride,uint32_t type,uint32_t verts,uint32_t prim,bool*remote,bool*idle,unsigned*sample){
 if(!vb||!ib||stride!=24||type!=5||base<0||verts>124||prim>182)return 0;
 uint64_t address=(uint64_t)off+24u*(uint64_t)base,now=usm_now_ns();unsigned s=0;
 pthread_mutex_lock(&lock);for(unsigned i=0;i<64;i++){Rec*r=&ring[i];
  if(!r->serial||now<r->time||now-r->time>500000000ull)continue;
  if(r->vb==vb&&r->ib==ib&&r->idx==prim+2&&r->verts==verts&&r->offset==address&&r->serial>s){s=r->serial;*remote=r->remote;*idle=r->idle;*sample=r->sample;}}
 pthread_mutex_unlock(&lock);return s;
}
/* Material is retained once per actual source resource. The bounded four
   slots remain immutable until process exit so the original frame queue
   cannot outlive them. No raw resource identity crosses the wire. */
typedef struct{uint32_t resource,material;} Mat;
static Mat mats[4];static uint32_t peer_scratch[2];static bool broken;static unsigned skips;
static uint32_t getmat(Ctx*c,uint32_t source,uint32_t resource){
 for(unsigned i=0;i<4;i++)if(mats[i].resource==resource)return mats[i].material;
 for(unsigned i=0;i<4;i++)if(!mats[i].resource){
  uint32_t m=GA(guest_alloc(0x30));uint32_t a[]={source};
  if(call_this(c,0x403b90u,m,1,a)!=m||LD32(m+0x20)!=resource)return 0;
  ST32(m,0x87e698u);ST32(m+0x24,2);mats[i]=(Mat){resource,m};return m;
 }
 return 0;
}
/* Exact original primary-web construction, no dependency on receiver's
   lazy local shape allocation. 487779 sets width .1; 487793 UV scale
   1.5; 4877b2 phase 45. f5a29f0 two-point branch 5a2df0/5a2e20
   multiplies .1 by constants -.5/+ .5, with zero Y. */
static bool read_template(uint32_t source,uint32_t resource,float pairs[4],uint32_t*f8,uint32_t*f104){
 if(!span(source,0x30)||LD32(source)!=0x87e698u||LD32(source+0x20)!=resource||
    LD32(source+0x24)!=2||LD32(source+0x28)!=72||LD32(source+0x2c)!=0||
    LD32(0x87e988u)!=0xbf000000u||LD32(0x870d44u)!=0x3f000000u)return false;
 pairs[0]=.1f*LDF32(0x87e988u);pairs[1]=0;
 pairs[2]=.1f*LDF32(0x870d44u);pairs[3]=0;
 *f8=0x3fc00000u;*f104=0x42340000u;
 static bool once;if(!once){once=true;vlog("[REMOTEWEBTEMPLATE] exact stock shape %.4f %.4f %.4f %.4f f8=1.5 f104=45\n",pairs[0],pairs[1],pairs[2],pairs[3]);}
 return true;
}
static bool nonparallel(const float*a,const float*b,const float*cam){
 float u[3],v[3];for(unsigned j=0;j<3;j++){u[j]=b[j]-a[j];v[j]=b[j]-cam[j];}
 float cross[3]={u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]};
 return hypotf(hypotf(cross[0],cross[1]),cross[2])>1.e-5f;
}
bool remote_web_submit_slot(unsigned channel,Ctx*c,const WebPath*w,const float*root,unsigned sample,bool local_swing){
 if(channel>=2||broken||!w||!w->visible||!web_path_valid(w,root))return false;
 uint32_t source=LD32(0x958058u),camera=LD32(0x971f00u);
 if(!span(source,0x30)||LD32(source)!=0x87e698u||!span(camera,0x108))return false;
 uint32_t resource=LD32(source+0x20);if(!span(resource,0x5c))return false;
 float cam[3],pairs[4];memcpy(cam,H(camera+0xfc),12);uint32_t f8,f104;
 if(!finite3(cam)||!read_template(source,resource,pairs,&f8,&f104)){if(skips++<20)vlog("[REMOTEWEB_SKIP] template/camera missing cam=%.3f %.3f %.3f source=%x resource=%x\n",cam[0],cam[1],cam[2],source,resource);return false;}
 uint32_t material=getmat(c,source,resource);if(!material)return false;
 uint32_t scratch=peer_scratch[channel];
 if(!scratch){void*mem=guest_alloc(1024);if(!mem)return false;scratch=GA(mem);if(!span(scratch,1024))return false;call_this(c,0x508410u,scratch,0,NULL);peer_scratch[channel]=scratch;
  ST32(scratch+4,scratch+64);ST32(scratch+8,scratch+112);ST32(scratch+12,scratch+112);
  ST32(scratch+0x30,10);ST32(scratch+0x34,0);ST32(scratch+0x38,3);
  /* Immutable identity matrix is safe across all native frame queues. */
  for(unsigned j=0;j<16;j++)STF32(scratch+512+4*j,j%5==0?1:0);
 }
 uint32_t vec=scratch,raw=scratch+64,shape=scratch+128,shapeP=scratch+144,builder=scratch+192,camv=scratch+272,bounds=scratch+288;
 memcpy(H(raw),w->p,48);ST8(vec+0x3d,1);
 call_this(c,0x5dc830u,vec,0,NULL);
 uint32_t gb=LD32(vec+0x24),ge=LD32(vec+0x28);
 if(ge<=gb||(ge-gb)%12||ge-gb>31*12u||!span(gb,ge-gb)){broken=true;vlog("[REMOTEWEB_FAIL] spline span\n");return false;}
 float points[31][3];unsigned n=0;
 for(unsigned i=0;i<(ge-gb)/12;i++){float p[3];memcpy(p,H(gb+i*12),12);
  if(!finite3(p)||web_distance(p,root)>180.f){vlog("[REMOTEWEB_SKIP] spline bounds\n");return false;}
  if(n&&web_distance(p,points[n-1])<.001f)continue;
  memcpy(points[n++],p,12);
 }
 if(n<4||n>31)return false;
 for(unsigned i=1;i<n;i++)if(!nonparallel(points[i-1],points[i],cam))return false;
 float center[3]={0};for(unsigned i=0;i<n;i++)for(unsigned j=0;j<3;j++)center[j]+=points[i][j]/n;
 float radius=.1f;for(unsigned i=0;i<n;i++){float r=web_distance(points[i],center)+.1f;if(r>radius)radius=r;}
 if(!finite3(center)||radius>180.f)return false;
 memcpy(H(shapeP),pairs,16);ST32(shape,shapeP);ST32(shape+4,0);ST32(shape+8,2);
 memset(H(builder),0,0x4c);memcpy(H(bounds),center,12);
 /* Save only builder-selection globals, not the native frame allocator
    cursors: actual mesh/vertex/index storage must remain queued. */
 uint32_t prior[3]={LD32(0x973b14u),LD32(0x973b18u),LD32(0x973b1cu)};
 uint32_t previous_section=LD32(0x972a10u),previous_base=LD32(0x972a44u),previous_strip=LD32(0x972a3cu);
 uint32_t actors[2]={LD32(0x958218u),LD32(0x9582b4u)};unsigned char actor_before[2][0x17c],mat_before[0x30];
 bool actor_valid[2]={typed(actors[0]),typed(actors[1])};
 uint32_t live_raw[2]={0},live_shape[2]={0},live_pairs[2]={0};
 unsigned char raw_before[2][48],shape_before[2][12],pairs_before[2][16];
 for(unsigned i=0;i<2;i++)if(actor_valid[i]){
  memcpy(actor_before[i],H(actors[i]),sizeof actor_before[i]);
  uint32_t b=LD32(actors[i]+0x84),e=LD32(actors[i]+0x88),sh=LD32(actors[i]+0x74);
  if(e>=b&&e-b==48&&span(b,48)){live_raw[i]=b;memcpy(raw_before[i],H(b),48);}
  if(span(sh,12)&&LD32(sh+8)==2&&span(LD32(sh),16)){live_shape[i]=sh;live_pairs[i]=LD32(sh);memcpy(shape_before[i],H(sh),12);memcpy(pairs_before[i],H(live_pairs[i]),16);}
 }
 memcpy(mat_before,H(source),sizeof mat_before);
 bool submitted=false;
 uint32_t args[6]={n,material,shape,0xfffffffeu,f8,f104};
 uint32_t r=call_this(c,0x5b6cb0u,builder,6,args);
 uint32_t holder=LD32(builder+0x10),sec=span(holder,8)?LD32(holder+4):0,mesh=LD32(0x973b14u);
 bool ok=r==builder&&span(mesh,0x40)&&span(sec,0x60)&&LD32(sec+0x48)==24&&LD32(sec+0x28)==5;
 if(!ok){broken=true;vlog("[REMOTEWEB_FAIL] native builder\n");goto done;}
 uint32_t vb=LD32(sec+0x3c),off=LD32(sec+0x4c),max=4*(n-1);
 if(off>0x10000000u||vb>0x7fffffffu-off-24u*max||!span(vb+off,24u*max)){broken=true;vlog("[REMOTEWEB_FAIL] native vertex span\n");goto done;}
 for(unsigned i=0;i<n;i++){
  uint32_t p=scratch+640;memcpy(H(p),points[i],12);
  for(unsigned j=0;j<3;j++)STF32(camv+4*j,points[i][j]-cam[j]);
  const uint32_t a[2]={p,camv};call_this(c,0x403be0u,builder,2,a);ST32(builder,LD32(builder)+1);
  if(LD32(builder+0x14)>max){broken=true;vlog("[REMOTEWEB_FAIL] native vertex count\n");goto done;}
 }
 if(LD32(sec+0x38)!=LD32(builder+0x14)||LD32(sec+0x38)>max||LD32(sec+0x2c)>6u*(n-1)||LD32(sec+0x2c)<4){broken=true;vlog("[REMOTEWEB_FAIL] native counts\n");goto done;}
 for(unsigned i=0;i<LD32(sec+0x38);i++){float p[3];memcpy(p,H(vb+off+24*i),12);if(!finite3(p)){broken=true;vlog("[REMOTEWEB_FAIL] nonfinite vertices\n");goto done;}}
 {uint32_t ib=LD32(0x972a38u),start=LD32(sec+0x58),idx=LD32(sec+0x2c),verts=LD32(sec+0x38);
  if(start>0x10000000u||ib>0x7fffffffu-2u*start-2u*idx||!span(ib+2u*start,2u*idx)){broken=true;vlog("[REMOTEWEB_FAIL] native index span\n");goto done;}
  unsigned base=off/24u;for(unsigned i=0;i<idx;i++)if((uint16_t)(LD16(ib+2u*(start+i))-base)>=verts){broken=true;vlog("[REMOTEWEB_FAIL] native index bounds\n");goto done;}}
 float endpoint_error=web_distance(points[n-1],w->p[3]);float actual_anchor=1e9f;unsigned actual_verts=LD32(sec+0x38);
 for(unsigned i=actual_verts>4?actual_verts-4:0;i<actual_verts;i++){float p[3];memcpy(p,H(vb+off+24*i),12);float d=web_distance(p,w->p[3]);if(d<actual_anchor)actual_anchor=d;}
 if(!isfinite(endpoint_error)||endpoint_error>.25f||actual_anchor>.35f){vlog("[REMOTEWEB_SKIP] endpoint not stock anchor %.4f/%.4f\n",endpoint_error,actual_anchor);goto done;}
 if(call_plain(c,0x772130u,0,NULL)!=mesh){broken=true;vlog("[REMOTEWEB_FAIL] native finalize\n");goto done;}
 /* Exact original wrapper: mesh, mode, local bounds center, radius, matrix,
    material clone and default shader params. No local shared material write. */
 {const uint32_t a[7]={mesh,2,bounds,bits(radius),scratch+512,material,0x971e80u};
 record_mesh(mesh,true,!local_swing,sample);call_plain(c,0x407e90u,7,a);submitted=true;}
 {static unsigned logs;if(logs++<200)vlog("[REMOTEWEB_DRAW] sample=%u idle=%u spline=%u vertices=%u indices=%u anchor=%.3f %.3f %.3f endpointErr=%.4f vertexErr=%.4f\n",sample,!local_swing,n,LD32(sec+0x38),LD32(sec+0x2c),w->p[3][0],w->p[3][1],w->p[3][2],endpoint_error,actual_anchor);}
 done:
 for(unsigned i=0;i<3;i++)ST32(0x973b14u+4*i,prior[i]);
 ST32(0x972a10u,previous_section);ST32(0x972a44u,previous_base);ST32(0x972a3cu,previous_strip);
 bool unchanged=memcmp(mat_before,H(source),sizeof mat_before)==0;
 for(unsigned i=0;i<2;i++)if(actor_valid[i]){
  unchanged&=typed(actors[i])&&memcmp(actor_before[i],H(actors[i]),sizeof actor_before[i])==0;
  if(live_raw[i])unchanged&=span(live_raw[i],48)&&memcmp(raw_before[i],H(live_raw[i]),48)==0;
  if(live_shape[i])unchanged&=span(live_shape[i],12)&&span(live_pairs[i],16)&&memcmp(shape_before[i],H(live_shape[i]),12)==0&&memcmp(pairs_before[i],H(live_pairs[i]),16)==0;
 }
 if(!unchanged){broken=true;vlog("[REMOTEWEB_FAIL] local actor/material changed\n");}
 else {static unsigned k;if(k++<200)vlog("[REMOTEWEB_ISOLATED] sample=%u localActor/material=unchanged\n",sample);}
 return submitted&&!broken;
}

bool remote_web_submit(Ctx*c,const WebPath*w,const float*root,unsigned sample,bool local_swing){return remote_web_submit_slot(0,c,w,root,sample,local_swing);}
