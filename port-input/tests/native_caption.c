#include "native_caption.h"
#include <assert.h>
#include <stdio.h>
static void put16(uint8_t*p,unsigned v){p[0]=(uint8_t)v;p[1]=(uint8_t)(v>>8);}
int main(int argc,char**argv){assert(argc==1||argc==2);uint8_t*a=calloc(1,USM_CAP_BYTES);assert(a);
 if(argc==2){FILE*f=fopen(argv[1],"rb");assert(f);assert(fread(a,1,USM_CAP_BYTES,f)==USM_CAP_BYTES&&fgetc(f)==EOF);fclose(f);}
 else { /* Public CI uses only a synthetic unit-test atlas, not original visual assets. */
  memcpy(a,"USMFNT1\0",8);put16(a+8,USM_CAP_W);put16(a+10,USM_CAP_H);put16(a+12,USM_CAP_S);put16(a+14,24);
  for(unsigned i=0;i<95;i++){uint8_t*p=a+16+i*14;put16(p+4,3);put16(p+6,8);put16(p+8,4);}
  for(unsigned y=0;y<24;y++)for(unsigned x=0;x<9;x++){uint8_t*p=a+USM_CAP_OFFSET+4*(y*USM_CAP_W+x);p[0]=p[1]=p[2]=p[3]=255;}
 }
 assert(usm_caption_valid(a,USM_CAP_BYTES));assert(!usm_caption_valid(a,USM_CAP_BYTES-1));
 for(const char*p="efgsi";*p;p++){int w,h;const char*label=usm_skip_caption(*p);uint8_t*b=usm_caption_compose(a,USM_CAP_BYTES,label,&w,&h);assert(b&&w&&h);unsigned ink=0;for(int i=0;i<w*h;i++){ink+=b[i*4+3]>128;for(int j=0;j<3;j++)assert(b[i*4+j]<=b[i*4+3]);}assert(ink>100);float scale=24.f/(h/3.f);if(w/3.f*scale>84.f)scale=84.f/(w/3.f);assert(h/3.f*scale>=20.f);printf("%s: %dx%d source, %.1fx%.1f pt\n",label,w,h,w/3.f*scale,h/3.f*scale);free(b);}
 int w,h;assert(!usm_caption_compose(a,USM_CAP_BYTES,"",&w,&h));assert(!usm_caption_compose(a,USM_CAP_BYTES,"bad\xff",&w,&h));assert(!usm_caption_compose(a,USM_CAP_BYTES,"1234567890123456789012345",&w,&h));a[8]=0xff;assert(!usm_caption_compose(a,USM_CAP_BYTES,"SKIP",&w,&h));free(a);puts(argc==2?"original atlas + bounds + premultiplied pixels PASS":"synthetic atlas bounds + premultiplied pixels PASS");}
