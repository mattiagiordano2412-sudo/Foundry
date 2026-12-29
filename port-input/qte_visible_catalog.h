#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
/* Exact full rendered alias lookup. No substring/keyword/partial-line classification.
   Hashes derived locally from approved original catalogue and existing touch rewrite;
   source-only table contains no original prose. A cue never alters gameplay. */
#define USM_QTE_VISIBLE_MAX 512u
typedef struct{uint64_t a;uint32_t b;uint16_t size;uint8_t gesture;} USMQTEVisibleAlias;
#ifndef USM_QTE_GENERATOR
static const USMQTEVisibleAlias usm_qte_visible_aliases[]={
#include "qte_visible_hashes.inc"
};
#endif
static inline bool usm_qte_normalize(const char*in,char*out,size_t cap){
 if(!in||!out||cap<2)return false;
 size_t n=0,steps=0;bool pending=false;
 while(*in&&steps++<1024){unsigned char c=(unsigned char)*in++;
  if(c=='\\'&&(*in=='n'||*in=='N'||*in=='r'||*in=='R')){in++;pending=n!=0;continue;}
  if(c>='a'&&c<='z')c=(unsigned char)(c-'a'+'A');
  if((c>='A'&&c<='Z')||(c>='0'&&c<='9')||c>=0xa0){
   if(pending){if(n+1>=cap)return false;
   out[n++]=' ';pending=false;}
   if(n+1>=cap)return false;
   out[n++]=(char)c;
  }else if(n)pending=true;
 }
 if(*in)return false;
 out[n]=0;return n!=0;
}
static inline USMQTEVisibleAlias usm_qte_alias_hash(const char*s){
 USMQTEVisibleAlias h={UINT64_C(14695981039346656037),UINT32_C(0x9e3779b9),0,0};
 for(;*s&&h.size<USM_QTE_VISIBLE_MAX;s++,h.size++){unsigned c=(unsigned char)*s;h.a=(h.a^c)*UINT64_C(1099511628211);h.b=(h.b^(c+256u))*UINT32_C(0x85ebca6b);h.b^=h.b>>13;}
 if(*s)h.size=0;
 return h;
}
#ifndef USM_QTE_GENERATOR
static inline unsigned usm_qte_visible_lookup(const char*s){USMQTEVisibleAlias h=usm_qte_alias_hash(s);if(!h.size)return 0;for(size_t i=0;i<sizeof usm_qte_visible_aliases/sizeof*usm_qte_visible_aliases;i++){const USMQTEVisibleAlias*a=&usm_qte_visible_aliases[i];if(a->size==h.size&&a->a==h.a&&a->b==h.b)return a->gesture;}return 0;}
/* One original draw pass; actor changes and next gradient reset the collector.
   Consecutive duplicate shadow lines do not change the canonical sentence. */
typedef struct{char sentence[USM_QTE_VISIBLE_MAX+1],last[USM_QTE_VISIBLE_MAX+1];size_t used;bool overflow;} USMQTEVisibleRun;
static inline void usm_qte_visible_begin(USMQTEVisibleRun*r){memset(r,0,sizeof*r);}
static inline unsigned usm_qte_visible_line(USMQTEVisibleRun*r,const char*line){
 if(!r||r->overflow)return 0;
 char norm[USM_QTE_VISIBLE_MAX+1];if(!usm_qte_normalize(line,norm,sizeof norm))return 0;
 if(!strcmp(norm,r->last))return usm_qte_visible_lookup(r->sentence);
 size_t n=strlen(norm),gap=r->used?1u:0u;if(n+gap>USM_QTE_VISIBLE_MAX-r->used){r->overflow=true;return 0;}
 if(gap)r->sentence[r->used++]=' ';
 memcpy(r->sentence+r->used,norm,n+1);r->used+=n;memcpy(r->last,norm,n+1);
 return usm_qte_visible_lookup(r->sentence);
}
#endif
