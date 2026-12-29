#pragma once
#include "pad.h"
#include <stddef.h>
#include <string.h>
/* Recognize only the original console tokens already verified by the tutorial rewrite.
   These prompts may be QTEs or tutorial tips; neither implies a physical game state. */
static inline unsigned char usm_touch_lower(unsigned char c){return c>='A'&&c<='Z'?(unsigned char)(c+32):c;}
static inline bool usm_touch_token(const char *s,const char *t){while(*t){if(!*s||usm_touch_lower((unsigned char)*s++)!=usm_touch_lower((unsigned char)*t++))return false;}return true;}
static inline uint32_t usm_touch_prompt_mask(const char *s){
 if(!s)return 0;
 static const struct {const char *name;uint32_t mask;} tags[]={
  {"~both_lr",(1u<<USM_ZIP)|(1u<<USM_SWING)},{"~cross",1u<<USM_JUMP},{"~circle",1u<<USM_ACTION},{"~square",1u<<USM_PUNCH},{"~triangle",1u<<USM_KICK},{"~l2",1u<<USM_ZIP},{"~r2",1u<<USM_SWING}
 };
 size_t n=0;while(n<1024&&s[n])n++;
 uint32_t mask=0;for(size_t i=0;i<n;i++){if(s[i]!='~')continue;for(size_t j=0;j<sizeof(tags)/sizeof(tags[0]);j++)if(strlen(tags[j].name)<=n-i&&usm_touch_token(s+i,tags[j].name)){mask|=tags[j].mask;break;}}
 return mask;
}

