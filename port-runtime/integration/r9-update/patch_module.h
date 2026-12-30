#pragma once
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
/* Typed signed content ID9. A single combined UTF-8 TEXT module; no name/path,
 * no Lua binary chunk, no native code format, no executable path or address. */
#define USM_PATCH_MODULE_ID 9u
#define USM_PATCH_MAX_MODULE_BYTES (64u*1024u)
typedef struct {const uint8_t*text;size_t length;} USMPatchModule;
static inline bool usm_module_text_valid(const uint8_t*p,size_t n){
 if(!p||!n||n>USM_PATCH_MAX_MODULE_BYTES)return false;
 /* Explicit portable UTF-8 only; BOM, NUL, ESC (Lua binary chunk magic),
    controls other than CR/LF/TAB, overlong, surrogate, illegal codepoints rejected. */
 if(n>=3&&p[0]==0xef&&p[1]==0xbb&&p[2]==0xbf)return false;
 for(size_t i=0;i<n;){uint8_t a=p[i++];if(a<0x80){if((a<32&&a!=9&&a!=10&&a!=13)||a==127)return false;continue;}
  unsigned extra;uint32_t cp,min;
  if(a>=0xc2&&a<=0xdf){extra=1;cp=a&31u;min=0x80u;}
  else if(a>=0xe0&&a<=0xef){extra=2;cp=a&15u;min=0x800u;}
  else if(a>=0xf0&&a<=0xf4){extra=3;cp=a&7u;min=0x10000u;}
  else return false;
  if(extra>n-i)return false;
  while(extra--){uint8_t x=p[i++];if((x&0xc0u)!=0x80u)return false;cp=(cp<<6)|(x&63u);}
  if(cp<min||cp>0x10ffffu||(cp>=0xd800u&&cp<=0xdfffu)||(cp>=0x80u&&cp<=0x9fu))return false;
 }
 return true;
}
/* Getter for authenticated immutable view. Returns NULL and sets *length=0 if absent.
 * Module loader MUST use explicit byte length, mode "t", bounded allocator/instruction budget,
 * and no standard IO, OS, debug, package, native function/guest address or dynamic loader exposure. */
const uint8_t*usm_patch_module(size_t*length);
