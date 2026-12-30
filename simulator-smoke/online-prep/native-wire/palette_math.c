#include "palette_math.h"
#include <math.h>
#include <string.h>
static bool affine(const float m[16]){
 for(unsigned i=0;i<16;i++)if(!isfinite(m[i])||fabsf(m[i])>100000.f)return false;
 return fabsf(m[3])<=1.e-4f&&fabsf(m[7])<=1.e-4f&&fabsf(m[11])<=1.e-4f&&fabsf(m[15]-1.f)<=1.e-4f;
}
static bool product(const float a[16],const float b[16],float out[16]){
 for(unsigned i=0;i<4;i++)for(unsigned j=0;j<4;j++){
  double v=0;for(unsigned k=0;k<4;k++)v+=(double)a[4*i+k]*b[4*k+j];
  if(!isfinite(v)||fabs(v)>100000.)return false;
  out[4*i+j]=(float)v;
 }return affine(out);
}
static bool inverse(const float r[16],float o[16]){
 if(!affine(r))return false;
 double a=r[0],b=r[1],c=r[2],d=r[4],e=r[5],f=r[6],g=r[8],h=r[9],i=r[10];
 double det=a*(e*i-f*h)-b*(d*i-f*g)+c*(d*h-e*g);
 if(!isfinite(det)||fabs(det)<1.e-8)return false;
 double x[9]={(e*i-f*h)/det,(c*h-b*i)/det,(b*f-c*e)/det,(f*g-d*i)/det,(a*i-c*g)/det,(c*d-a*f)/det,(d*h-e*g)/det,(b*g-a*h)/det,(a*e-b*d)/det};
 memset(o,0,16*sizeof(float));o[15]=1;
 for(unsigned row=0;row<3;row++)for(unsigned col=0;col<3;col++)o[row*4+col]=(float)x[row*3+col];
 for(unsigned col=0;col<3;col++)o[12+col]=(float)(-(double)r[12]*x[col]-(double)r[13]*x[3+col]-(double)r[14]*x[6+col]);
 return affine(o);
}
static bool convert(const float root[16],const float (*input)[16],size_t n,float (*output)[16],bool relative){
 if(!root||!input||!output||!n||n>USM_PALETTE_MAX_BONES||!affine(root))return false;
 float a[16],tmp[USM_PALETTE_MAX_BONES][16];
 if(relative){if(!inverse(root,a))return false;}else{float check[16];if(!inverse(root,check))return false;memcpy(a,root,sizeof a);}
 for(size_t j=0;j<n;j++)if(!affine(input[j])||!product(input[j],a,tmp[j]))return false;
 /* No partial update on malformed peer pose, supports aliased input/output. */
 memcpy(output,tmp,n*sizeof tmp[0]);return true;
}
bool usm_palette_relative(const float root[16],const float (*world)[16],size_t n,float (*relative)[16]){return convert(root,world,n,relative,true);}
bool usm_palette_world(const float root[16],const float (*relative)[16],size_t n,float (*world)[16]){return convert(root,relative,n,world,false);}
#include "pose_extract.h"
#include <stdint.h>
static void put16(unsigned char*p,int16_t v){uint16_t w=(uint16_t)v;p[0]=(unsigned char)(w>>8);p[1]=(unsigned char)w;}
static int16_t get16(const unsigned char*p){return (int16_t)(((uint16_t)p[0]<<8)|p[1]);}
static bool rigid(const float m[16]){
 if(!affine(m))return false;
 for(unsigned i=0;i<3;i++){
  double len=0;for(unsigned j=0;j<3;j++)len+=(double)m[4*i+j]*m[4*i+j];
  if(fabs(len-1.)>0.001)return false;
  for(unsigned k=0;k<i;k++){double dot=0;for(unsigned j=0;j<3;j++)dot+=(double)m[4*i+j]*m[4*k+j];if(fabs(dot)>0.001)return false;}
 }
 return true;
}
bool usm_palette_rigid_encode(const float (*relative)[16],size_t n,unsigned char*out,size_t bytes){
 if(!relative||!out||!n||n>USM_PALETTE_MAX_BONES||bytes!=14*n)return false;
 unsigned char tmp[14*USM_PALETTE_MAX_BONES];
 for(size_t i=0;i<n;i++){
  USMOnlinePose p;if(!rigid(relative[i])||!usm_online_matrix_pose(relative[i],&p))return false;
  float sign=p.rot[3]<0?-1.f:1.f;
  for(unsigned j=0;j<4;j++){long k=lroundf(p.rot[j]*sign*32767.f);if(k<-32767||k>32767)return false;put16(tmp+i*14+2*j,(int16_t)k);}
  for(unsigned j=0;j<3;j++){if(fabsf(p.pos[j])>32767.f/4096.f)return false;long k=lroundf(p.pos[j]*4096.f);if(k<-32767||k>32767)return false;put16(tmp+i*14+8+2*j,(int16_t)k);}
 }
 memcpy(out,tmp,bytes);return true;
}
bool usm_palette_rigid_decode(const unsigned char*in,size_t bytes,size_t n,float (*relative)[16]){
 if(!relative||!in||!n||n>USM_PALETTE_MAX_BONES||bytes!=14*n)return false;
 float tmp[USM_PALETTE_MAX_BONES][16];
 for(size_t i=0;i<n;i++){
  float q[4];double norm=0;
  for(unsigned j=0;j<4;j++){int16_t v=get16(in+i*14+2*j);if(v==INT16_MIN)return false;q[j]=(float)v/32767.f;norm+=(double)q[j]*q[j];}
  if(!isfinite(norm)||norm<.998||norm>1.002)return false;
  float k=1.f/sqrtf((float)norm);for(unsigned j=0;j<4;j++)q[j]*=k;
  float x=q[0],y=q[1],z=q[2],w=q[3];
  float m[16]={1-2*(y*y+z*z),2*(x*y+z*w),2*(x*z-y*w),0,
   2*(x*y-z*w),1-2*(x*x+z*z),2*(y*z+x*w),0,
   2*(x*z+y*w),2*(y*z-x*w),1-2*(x*x+y*y),0,0,0,0,1};
  for(unsigned j=0;j<3;j++){int16_t v=get16(in+i*14+8+2*j);if(v==INT16_MIN)return false;m[12+j]=(float)v/4096.f;}
  if(!rigid(m))return false;
  memcpy(tmp[i],m,sizeof m);
 }
 memcpy(relative,tmp,n*sizeof tmp[0]);return true;
}
