#include "script_record.h"
#include <string.h>
#include <math.h>
#define HDR 16u
#define ROW 100u
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static float f32(uint32_t x){float v;memcpy(&v,&x,4);return v;}
static bool path_ok(const uint8_t*p,uint32_t n){
 if(n<22||n>=192||memcmp(p,"Data/packs/pc/",14)||memcmp(p+n-7,".PCPACK",7))return false;
 for(unsigned i=14;i<n-7;i++){uint8_t c=p[i];if(!((c>='A'&&c<='Z')||(c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'||c=='-'))return false;}
 return true;
}
static bool nonzero(const uint8_t*p){unsigned a=0;for(unsigned i=0;i<32;i++)a|=p[i];return a!=0;}
bool usm_script_record_decode(const uint8_t*p,size_t n,uint32_t version,USMScriptSet*out){
 if(!out)return false;
 memset(out,0,sizeof *out);if(!p||n<HDR||memcmp(p,"USMSCR01",8)||rd(p+8)!=version||!version)return false;
 uint32_t count=rd(p+12);if(!count||count>USM_SCRIPT_MAX)return false;
 USMScriptSet tmp={.version=version,.count=count};size_t at=HDR;
 for(unsigned i=0;i<count;i++){
  if(n-at<ROW)return false;
  const uint8_t*q=p+at;unsigned z=rd(q);
  if(z>n-at-ROW||!path_ok(q+ROW,z))return false;
  USMScriptApproval*a=&tmp.item[i];memcpy(a->path,q+ROW,z);a->semantic=rd(q+4);a->resource_hash=rd(q+8);a->resource_size=rd(q+12);a->literal_offset=rd(q+16);a->old_bits=rd(q+20);a->new_bits=rd(q+24);a->minimum=f32(rd(q+28));a->maximum=f32(rd(q+32));memcpy(a->pack_sha256,q+36,32);memcpy(a->script_sha256,q+68,32);
  /* Semantic enum 1 is publisher-reviewed positive duration/threshold scalar.
     It is NOT inferred from opcode. Strict hard domain/range, no sign flip,
     no 0/NaN/Inf, exact new bits, no arbitrary pointer/address capabilities. */
  float old=f32(a->old_bits),v=f32(a->new_bits);
  if(a->semantic!=1||!a->resource_hash||a->resource_size<0x72||a->resource_size>16u*1024u*1024u||a->literal_offset<0x6c||a->literal_offset&1||a->literal_offset>a->resource_size-6||
    !nonzero(a->pack_sha256)||!nonzero(a->script_sha256)||!isfinite(old)||!isfinite(v)||!isfinite(a->minimum)||!isfinite(a->maximum)||
    old<0.125f||old>120.f||v<0.125f||v>120.f||a->minimum<old*0.875f||a->maximum>old*1.125f||a->minimum<0.125f||a->maximum>120.f||
    v<a->minimum||v>a->maximum||a->minimum>a->maximum||a->old_bits==a->new_bits)return false;
  if(i){USMScriptApproval*b=&tmp.item[i-1];int cmp=strcmp(b->path,a->path);if(cmp>0||(cmp==0&&b->resource_hash>=a->resource_hash))return false;}
  at+=ROW+z;
 }
 if(at!=n)return false;
 *out=tmp;return true;
}
bool usm_script_policy(const char*path,int base,int output,const uint8_t*sha,const USMScriptSet*s){
 if(!path)return false;
 if(!usm_script_is_pcpack(path))return true;
 return usm_script_guard_fd(path,base,output,sha,s?s->item:NULL,s?s->count:0);
}
