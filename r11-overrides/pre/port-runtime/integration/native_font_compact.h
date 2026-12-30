#pragma once
#ifndef USM_NATIVE_FONT_COMPACT_H_DEFINED
#define USM_NATIVE_FONT_COMPACT_H_DEFINED
#include "native_font_validate.h"
#include <stdlib.h>
#include <zlib.h>
#define NF_HIGH_BYTES (NF_HEADER+2048u*1024u*4u)
#define NF_MAX_COMPRESSED (2u*1024u*1024u)
static inline uint32_t nf_u32(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static inline uint8_t*nf_expand(const uint8_t*data,size_t n){
 if(!data||n<16||n>16u+NF_MAX_COMPRESSED||memcmp(data,"USMFZ1\0\0",8)||nf_u32(data+8)!=NF_HIGH_BYTES||nf_u32(data+12)!=n-16)return NULL;
 unsigned char*out=malloc(NF_HIGH_BYTES);if(!out)return NULL;z_stream st={0};st.next_in=(Bytef*)(data+16);st.avail_in=(uInt)(n-16);st.next_out=out;st.avail_out=NF_HIGH_BYTES;
 if(inflateInit(&st)!=Z_OK){free(out);return NULL;}int r=inflate(&st,Z_FINISH);bool ok=r==Z_STREAM_END&&st.avail_in==0&&st.total_out==NF_HIGH_BYTES;inflateEnd(&st);
 if(!ok||!nf_valid(out,NF_HIGH_BYTES,NULL,NULL,NULL)){free(out);return NULL;}return out;
}

#endif /* USM_NATIVE_FONT_COMPACT_H_DEFINED */
