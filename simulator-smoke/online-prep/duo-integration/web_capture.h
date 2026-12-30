#pragma once
#include "web_path.h"
/* Owner-build exact native actor layout; callers must enforce actual Free
   Roam + locally controlled hero in original state 3 before acquisition.
   Read only, no guest writes, no allocation or dereference outside span. */
typedef bool (*WebGuestRead)(void *ctx,uint32_t addr,void *out,size_t bytes);
static inline bool web_guest_u32(WebGuestRead read,void*ctx,uint32_t addr,uint32_t*out){uint8_t b[4];if(!read(ctx,addr,b,4))return false;*out=web_u32_read(b);return true;}
static inline bool web_guest_matrix(WebGuestRead read,void*ctx,uint32_t addr,float m[16]){
 uint8_t bytes[64];if(!read(ctx,addr,bytes,sizeof bytes))return false;
 for(unsigned i=0;i<16;i++){uint32_t x=web_u32_read(bytes+4*i);memcpy(&m[i],&x,4);if(!isfinite(m[i])||fabsf(m[i])>5000.f)return false;}
 if(fabsf(m[3])+fabsf(m[7])+fabsf(m[11])+fabsf(m[15]-1.f)>.01f)return false;
 for(unsigned i=0;i<12;i++)if(i%4!=3&&fabsf(m[i])>2.f)return false;
 return true;
}
static inline bool web_guest_candidate(WebGuestRead read,void*ctx,uint32_t slot,const float root[3],WebPath*out){
 uint32_t actor,vt,flags,skin,skinvt,mat,begin,end;
 if(!web_guest_u32(read,ctx,slot,&actor)||!actor||actor>0x7ffffe00u)return false;
 if(!web_guest_u32(read,ctx,actor,&vt)||vt!=0x87e738u||!web_guest_u32(read,ctx,actor+4,&flags)||!(flags&0x200u))return false;
 if(!web_guest_u32(read,ctx,actor+0xd0,&skin)||!skin||!web_guest_u32(read,ctx,skin,&skinvt)||skinvt!=0x87e698u)return false;
 if(!web_guest_u32(read,ctx,actor+0x14,&mat)||!mat||!web_guest_u32(read,ctx,actor+0x84,&begin)||!web_guest_u32(read,ctx,actor+0x88,&end)||!begin||end<=begin||end-begin!=WEB_POINTS*12u)return false;
 float matrix[16];uint8_t xyz[WEB_POINTS*12];if(!web_guest_matrix(read,ctx,mat,matrix)||!read(ctx,begin,xyz,sizeof xyz))return false;
 WebPath w={.visible=true};
 for(unsigned i=0;i<WEB_POINTS;i++){
  float v[3];for(unsigned j=0;j<3;j++){uint32_t x=web_u32_read(xyz+12*i+4*j);memcpy(&v[j],&x,4);if(!isfinite(v[j])||fabsf(v[j])>5000.f)return false;}
  for(unsigned j=0;j<3;j++)w.p[i][j]=matrix[12+j]+matrix[j]*v[0]+matrix[4+j]*v[1]+matrix[8+j]*v[2];
 }
 if(!web_path_valid(&w,root))return false;
 *out=w;return true;
}
static inline WebPath web_guest_capture(WebGuestRead read,void*ctx,bool actual_swing,const float root[3]){
 WebPath w={0},a,b;if(!read||!actual_swing||!root)return w;
 bool left=web_guest_candidate(read,ctx,0x958218u,root,&a),right=web_guest_candidate(read,ctx,0x9582b4u,root,&b);
 /* The original trace verified one visible primary path. Don't fabricate a
    choice if two different original ropes become simultaneously visible. */
 if(left!=right)w=left?a:b;
 return w;
}
