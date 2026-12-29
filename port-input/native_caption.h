#pragma once
/* Private original glyph atlas decoder, matching options_menu.c USMFNT1.
   No new font/art asset: compose existing owner's glyphs in their native 3x pixels. */
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
enum {USM_CAP_W=1024,USM_CAP_H=512,USM_CAP_S=3,USM_CAP_OFFSET=16+95*14,USM_CAP_BYTES=USM_CAP_OFFSET+USM_CAP_W*USM_CAP_H*4};
static inline unsigned usm_cap_u16(const uint8_t*p){return (unsigned)p[0]|(unsigned)p[1]<<8;}
static inline int usm_cap_i16(const uint8_t*p){unsigned v=usm_cap_u16(p);return v>=32768?(int)v-65536:(int)v;}
static inline const char *usm_skip_caption(char lang){switch(lang){case 'f':return "PASSER";case 'g':return "WEITER";case 's':return "OMITIR";case 'i':return "SALTA";default:return "SKIP";}}
typedef struct {int x,y,w,h,adv,gx,gy;} USMCaptionGlyph;
static inline USMCaptionGlyph usm_caption_glyph(const uint8_t *atlas,unsigned i){const uint8_t*p=atlas+16+i*14;return (USMCaptionGlyph){(int)usm_cap_u16(p),(int)usm_cap_u16(p+2),(int)usm_cap_u16(p+4),(int)usm_cap_u16(p+6),usm_cap_i16(p+8),usm_cap_i16(p+10),usm_cap_i16(p+12)};}
static inline bool usm_caption_valid(const uint8_t *a,size_t n){
 if(!a||n!=USM_CAP_BYTES||memcmp(a,"USMFNT1\0",8)||usm_cap_u16(a+8)!=USM_CAP_W||usm_cap_u16(a+10)!=USM_CAP_H||usm_cap_u16(a+12)!=USM_CAP_S||usm_cap_u16(a+14)!=24)return false;
 for(unsigned i=0;i<95;i++){USMCaptionGlyph g=usm_caption_glyph(a,i);if(g.w>48||g.h>48||g.x>USM_CAP_W||g.y>USM_CAP_H||g.x+g.w*USM_CAP_S>USM_CAP_W||g.y+g.h*USM_CAP_S>USM_CAP_H||g.adv<0||g.adv>48||g.gx<-24||g.gx>24||g.gy<-24||g.gy>32)return false;}
 return true;
}
/* Caller frees positive-size premultiplied RGBA. Bounds are real ink bearings,
   not advance box; max 24 ASCII glyphs, checked before any allocation. */
static inline uint8_t *usm_caption_compose(const uint8_t *a,size_t n,const char *label,int *ow,int *oh){
 if(!ow||!oh)return NULL;
 *ow=*oh=0;
 if(!label||!usm_caption_valid(a,n))return NULL;
 int pen=0,l=0,r=0,t=0,b=0;bool seen=false;unsigned count=0;
 for(const unsigned char*p=(const unsigned char*)label;*p;p++){
  if(++count>24||*p<32||*p>126)return NULL;
  USMCaptionGlyph g=usm_caption_glyph(a,*p-32);
  if(*p!=32&&g.w&&g.h){int x=pen+g.gx,y=g.gy;if(!seen||x<l)l=x;if(!seen||y<t)t=y;if(!seen||x+g.w>r)r=x+g.w;if(!seen||y+g.h>b)b=y+g.h;seen=true;}pen+=g.adv;
 }
 if(!seen||r<=l||b<=t)return NULL;
 int w=(r-l)*USM_CAP_S,h=(b-t)*USM_CAP_S;
 uint8_t*d=calloc((size_t)w*h,4);if(!d)return NULL;pen=0;
 for(const unsigned char*p=(const unsigned char*)label;*p;p++){
  USMCaptionGlyph g=usm_caption_glyph(a,*p-32);int x=(pen+g.gx-l)*USM_CAP_S,y=(g.gy-t)*USM_CAP_S;
  if(*p!=32&&g.w&&g.h)for(int iy=0;iy<g.h*USM_CAP_S;iy++)for(int ix=0;ix<g.w*USM_CAP_S;ix++){
   const uint8_t*s=a+USM_CAP_OFFSET+((size_t)(g.y+iy)*USM_CAP_W+g.x+ix)*4;uint8_t*q=d+((size_t)(y+iy)*w+x+ix)*4;
   unsigned alpha=s[3],inv=255-alpha;for(int z=0;z<3;z++)q[z]=(uint8_t)((s[z]*alpha+q[z]*inv+127)/255);q[3]=(uint8_t)(alpha+(q[3]*inv+127)/255);
  }pen+=g.adv;
 }
 *ow=w;*oh=h;return d;
}
