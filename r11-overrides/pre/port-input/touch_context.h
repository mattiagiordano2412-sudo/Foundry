#pragma once
#include "pad.h"
#include <stddef.h>
#include <string.h>
#include "tutorial_semantic.h"
/* Recognize only the original console tokens already verified by the tutorial rewrite.
   These prompts may be QTEs or tutorial tips; neither implies a physical game state. */
static inline unsigned char usm_touch_lower(unsigned char c){return c>='A'&&c<='Z'?(unsigned char)(c+32):c;}
static inline bool usm_touch_token(const char *s,const char *t){while(*t){if(!*s||usm_touch_lower((unsigned char)*s++)!=usm_touch_lower((unsigned char)*t++))return false;}return true;}
static inline uint32_t usm_touch_prompt_mask_policy(const char *s,bool hold){
 if(!s)return 0;
 static const struct {const char *name;uint32_t mask;} tags[]={
  {"~both_lr",USM_PROMPT_PAIRED},{"~cross",1u<<USM_JUMP},{"~circle",1u<<USM_ACTION},{"~square",1u<<USM_PUNCH},{"~triangle",1u<<USM_KICK},{"~l2",1u<<USM_ZIP},{"~r2",1u<<USM_SWING}
 };
 size_t n=0;while(n<1024&&s[n])n++;
 uint32_t mask=0;for(size_t i=0;i<n;i++){if(s[i]!='~')continue;for(size_t j=0;j<sizeof(tags)/sizeof(tags[0]);j++)if(strlen(tags[j].name)<=n-i&&usm_touch_token(s+i,tags[j].name)){mask|=tags[j].mask;break;}}
 const USMTutorialSemantic*q=tp_lookup(s);
 if(q){if(q->kind==TP_WEBZIP)return USM_PROMPT_PAIRED;
  if(q->kind==TP_SWING&&hold)mask=(mask&~(1u<<USM_SWING))|(1u<<USM_JUMP);
  if(q->kind==TP_HANG)mask=(mask&~(1u<<USM_SWING))|(1u<<USM_ZIP)|(1u<<USM_JUMP);
 }
 return mask;
}
static inline uint32_t usm_touch_prompt_mask(const char*s){return usm_touch_prompt_mask_policy(s,true);}

/* Original renderer wraps and copies prompt text; lookup pointer identity can be
   lost. Recover only exact quoted rewritten button names within verified modal
   body rendering, never arbitrary prose or title/profile/menu labels. */
static inline uint32_t usm_touch_tutorial_quoted_mask(const char*s){
 if(!s)return 0;
 static const struct{const char*name;uint32_t mask;} tags[]={
  {"\"JUMP\"",1u<<USM_JUMP},{"\"ACTION\"",1u<<USM_ACTION},{"\"PUNCH\"",1u<<USM_PUNCH},{"\"KICK\"",1u<<USM_KICK},
  {"\"ZIP\"",1u<<USM_ZIP},{"\"WEB\"",1u<<USM_ZIP},{"\"FEED\"",1u<<USM_ZIP},
  {"\"SWING\"",1u<<USM_SWING},{"\"LEAP\"",1u<<USM_SWING},{"\"WEBZIP\"",USM_PROMPT_PAIRED},{"\"ZIP / SWING\"",USM_PROMPT_PAIRED}
 };
 uint32_t mask=0;size_t n=0;while(n<1024&&s[n])n++;
 for(size_t i=0;i<n;i++)if(s[i]=='"')for(unsigned j=0;j<sizeof(tags)/sizeof(tags[0]);j++){
  size_t len=strlen(tags[j].name);if(len<=n-i&&usm_touch_token(s+i,tags[j].name)){mask|=tags[j].mask;i+=len-1;break;}
 }
 return mask;
}
