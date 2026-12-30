#include "pose_extract.h"
#include <math.h>
#include <string.h>
static float dot(const float*a,const float*b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2];}
static bool normalize(float*a,unsigned n){float len=0;for(unsigned i=0;i<n;i++)len+=a[i]*a[i];if(!isfinite(len)||len<1e-10f)return false;len=sqrtf(len);for(unsigned i=0;i<n;i++)a[i]/=len;return true;}
bool usm_online_matrix_pose(const float m[16],USMOnlinePose*out){if(!m||!out)return false;for(int i=0;i<16;i++)if(!isfinite(m[i]))return false;for(int i=0;i<3;i++)if(fabsf(m[12+i])>100000.f)return false;
 /* Original matrix at hero+0x14 has D3D row-vector-style translation in 12..14.
    Normalize scale and reject shear/mirrored basis; orientation convention requires
    visual comparison before shipping remote avatar. */
 float a[3]={m[0],m[1],m[2]},b[3]={m[4],m[5],m[6]},c[3]={m[8],m[9],m[10]};if(!normalize(a,3)||!normalize(b,3)||!normalize(c,3))return false;
 if(fabsf(dot(a,b))>.08f||fabsf(dot(a,c))>.08f||fabsf(dot(b,c))>.08f)return false;
 float cross[3]={a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]};if(dot(cross,c)<.9f)return false;
 /* Transpose row-vector basis to conventional column-vector rotation. */
 float r00=a[0],r01=b[0],r02=c[0],r10=a[1],r11=b[1],r12=c[1],r20=a[2],r21=b[2],r22=c[2];float q[4],s,tr=r00+r11+r22;
 if(tr>0){s=2*sqrtf(tr+1);q[3]=s*.25f;q[0]=(r21-r12)/s;q[1]=(r02-r20)/s;q[2]=(r10-r01)/s;}
 else if(r00>r11&&r00>r22){s=2*sqrtf(1+r00-r11-r22);q[3]=(r21-r12)/s;q[0]=s*.25f;q[1]=(r01+r10)/s;q[2]=(r02+r20)/s;}
 else if(r11>r22){s=2*sqrtf(1+r11-r00-r22);q[3]=(r02-r20)/s;q[0]=(r01+r10)/s;q[1]=s*.25f;q[2]=(r12+r21)/s;}
 else{s=2*sqrtf(1+r22-r00-r11);q[3]=(r10-r01)/s;q[0]=(r02+r20)/s;q[1]=(r12+r21)/s;q[2]=s*.25f;}
 if(!normalize(q,4))return false;
 USMOnlinePose p;memcpy(p.pos,m+12,sizeof p.pos);memcpy(p.rot,q,sizeof q);*out=p;return true;}
static bool u32(USMOnlineRead r,void*ctx,uint32_t p,uint32_t off,uint32_t*out){if(!p||p>UINT32_MAX-off-3)return false;unsigned char x[4];if(!r(ctx,p+off,x,4))return false;*out=(uint32_t)x[0]|(uint32_t)x[1]<<8|(uint32_t)x[2]<<16|(uint32_t)x[3]<<24;return true;}
static bool u8(USMOnlineRead r,void*ctx,uint32_t p,uint32_t off,unsigned char*out){return p&&p<=UINT32_MAX-off&&r(ctx,p+off,out,1);}
bool usm_online_free_roam_gate(USMOnlineRead r,void*ctx,bool city_verified,bool gameplay_context){
 if(!r||!city_verified||!gameplay_context)return false;
 uint32_t manager,active,loading,world,hero,info,type,state,freeze;
 unsigned char started,cut1,cut2,frozen;
 // Exact original script predicates; do not call their guest functions, which can mutate VM state.
 if(!u32(r,ctx,0x968518,0,&manager)||!u32(r,ctx,manager,0x40,&active)||!u32(r,ctx,manager,0x3c,&loading)||active||loading)return false;
 if(!u32(r,ctx,0x95c770,0,&world)||!u32(r,ctx,world,0x230,&hero)||!u32(r,ctx,hero,0x8c,&info)||!u32(r,ctx,info,0x420,&type)||type!=1)return false;
 if(!u8(r,ctx,0x970020,0,&started)||!(started&1)||!u8(r,ctx,0x96ff99,0,&cut1)||!u8(r,ctx,0x96ff9a,0,&cut2)||cut1||cut2)return false;
 if(!u32(r,ctx,0x9685d4,0,&state)||!u32(r,ctx,state,0x30,&freeze)||!u8(r,ctx,freeze,0x160,&frozen)||frozen)return false;
 return true;
}
bool usm_online_extract_pose(USMOnlineRead r,void*ctx,uint32_t animator,bool city_verified,USMOnlinePose*out){if(!r||!out||!city_verified)return false;uint32_t world,hero,ent,matrix;
 if(!u32(r,ctx,0x95c770,0,&world)||!u32(r,ctx,world,0x230,&hero)||!u32(r,ctx,animator,4,&ent)||!hero||ent!=hero||!u32(r,ctx,hero,0x14,&matrix)||!matrix||matrix>UINT32_MAX-63)return false;
 unsigned char x[64];if(!r(ctx,matrix,x,sizeof x))return false;float m[16];for(unsigned i=0;i<16;i++){uint32_t v=(uint32_t)x[4*i]|(uint32_t)x[4*i+1]<<8|(uint32_t)x[4*i+2]<<16|(uint32_t)x[4*i+3]<<24;memcpy(m+i,&v,4);}return usm_online_matrix_pose(m,out);}
USMOnlinePose usm_online_blend(USMOnlinePose a,USMOnlinePose b,float t){if(t<0)t=0;if(t>1)t=1;USMOnlinePose p;for(int i=0;i<3;i++)p.pos[i]=a.pos[i]*(1-t)+b.pos[i]*t;float d=0;for(int i=0;i<4;i++)d+=a.rot[i]*b.rot[i];for(int i=0;i<4;i++)p.rot[i]=a.rot[i]*(1-t)+b.rot[i]*t*(d<0?-1:1);if(!normalize(p.rot,4))memcpy(p.rot,a.rot,sizeof p.rot);return p;}
bool usm_online_project_anchor(const float xyz[3],const float view[16],const float projection[16],float*out_x,float*out_y,float*out_z){
 if(!xyz||!view||!projection||!out_x||!out_y||!out_z)return false;
 float a[4]={xyz[0],xyz[1],xyz[2],1},b[4]={0},c[4]={0};
 for(int j=0;j<4;j++)for(int i=0;i<4;i++)b[j]+=a[i]*view[4*i+j];
 for(int j=0;j<4;j++)for(int i=0;i<4;i++)c[j]+=b[i]*projection[4*i+j];
 for(int i=0;i<4;i++)if(!isfinite(c[i]))return false;
 if(c[3]<=1e-5f||c[0]<-c[3]||c[0]>c[3]||c[1]<-c[3]||c[1]>c[3]||c[2]<0||c[2]>c[3])return false;
 *out_x=.5f+.5f*c[0]/c[3];*out_y=.5f-.5f*c[1]/c[3];*out_z=c[2]/c[3];return true;
}

/* Exact original Spidey controller predicate, only after independent city gate.
   A failed read is unknown, not false; leave out unchanged. */
bool usm_online_swing_state(USMOnlineRead r,void *ctx,bool city_live,bool *out){
 uint32_t w,h,c,v,method,state;
 if(!r||!out||!city_live)return false;
 if(!u32(r,ctx,0x95c770,0,&w)||!u32(r,ctx,w,0x230,&h)||!u32(r,ctx,h,0x8c,&c)||
 !u32(r,ctx,c,0,&v)||v!=0x87ead8u||!u32(r,ctx,v,0x44,&method)||method!=0x449a70u||
 !u32(r,ctx,c,0xc,&state))return false;
 *out=(state==3u);return true;
}
