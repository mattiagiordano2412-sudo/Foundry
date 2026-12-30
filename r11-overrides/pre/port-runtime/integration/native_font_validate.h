#pragma once
#ifndef USM_NATIVE_FONT_VALIDATE_H_DEFINED
#define USM_NATIVE_FONT_VALIDATE_H_DEFINED
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#define NF_GLYPHS 95u
#define NF_REC 14u
#define NF_HEADER (16u+NF_GLYPHS*NF_REC)
static inline unsigned nf_u16(const unsigned char*p){return (unsigned)p[0]|(unsigned)p[1]<<8;}
static inline int nf_i16(const unsigned char*p){unsigned v=nf_u16(p);return v>=32768?(int)v-65536:(int)v;}
static inline bool nf_valid(const uint8_t*p,size_t n,unsigned*W,unsigned*H,unsigned*S){
 if(!p||n<NF_HEADER||memcmp(p,"USMFNT1\0",8)||nf_u16(p+14)!=24)return false;
 unsigned w=nf_u16(p+8),h=nf_u16(p+10),s=nf_u16(p+12);
 if(!((w==1024&&h==512&&s==3)||(w==2048&&h==1024&&s==6)))return false;
 if(n!=NF_HEADER+(size_t)w*h*4)return false;
 for(unsigned i=0;i<NF_GLYPHS;i++){const uint8_t*r=p+16+NF_REC*i;unsigned x=nf_u16(r),y=nf_u16(r+2),gw=nf_u16(r+4),gh=nf_u16(r+6);int a=nf_i16(r+8),gx=nf_i16(r+10),gy=nf_i16(r+12);if(gw>48||gh>48||x>w||y>h||x+gw*s>w||y+gh*s>h||a<0||a>48||gx<-24||gx>24||gy<-24||gy>32)return false;}
 if(W)*W=w;if(H)*H=h;if(S)*S=s;return true;
}
static inline bool nf_is_exact_scaled(const uint8_t*base,size_t base_n,const uint8_t*next,size_t next_n){
 unsigned bw,bh,bs,nw,nh,ns;if(!nf_valid(base,base_n,&bw,&bh,&bs)||!nf_valid(next,next_n,&nw,&nh,&ns)||bw!=1024||bh!=512||bs!=3||nw!=2048||nh!=1024||ns!=6)return false;
 for(unsigned i=0;i<NF_GLYPHS;i++){const uint8_t*a=base+16+NF_REC*i,*b=next+16+NF_REC*i;if(nf_u16(a)*2!=nf_u16(b)||nf_u16(a+2)*2!=nf_u16(b+2)||memcmp(a+4,b+4,10))return false;}
 return true;
}

#endif /* USM_NATIVE_FONT_VALIDATE_H_DEFINED */
