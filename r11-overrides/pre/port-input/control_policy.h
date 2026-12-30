#pragma once
#ifndef USM_CONTROL_POLICY_H_DEFINED
#define USM_CONTROL_POLICY_H_DEFINED
/* MCT1 ID18: only implemented/runtime-consumed controls, no decorative or unbound fields.
 * Existing R10 rejects this new record; a future approved native shell can use it. */
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#define USM_PATCH_MOBILE_CONTROL_ID 18u
#define USM_CONTROL_BYTES 20u
#define MC_JUMP 1u
#define MC_ACTION 2u
#define MC_PUNCH 4u
#define MC_KICK 8u
#define MC_ZIP 16u
#define MC_SWING 32u
#define MC_ALL 63u
#define MC_REQUIRED (MC_JUMP|MC_ACTION|MC_ZIP)
typedef struct{uint16_t idle,swing,combat,hold_ms,hold_swing;} USMControlPolicy;
static inline unsigned mc_u16(const uint8_t*p){return p[0]|(unsigned)p[1]<<8;}
static inline bool mc_valid(const USMControlPolicy*p){
 if(!p||p->hold_swing>1||p->hold_ms<100||p->hold_ms>500)return false;
 const uint16_t masks[3]={p->idle,p->swing,p->combat};
 for(unsigned i=0;i<3;i++){unsigned m=masks[i];if((m&~MC_ALL)||(m&MC_REQUIRED)!=MC_REQUIRED)return false;if(p->hold_swing?(m&MC_SWING)!=0:(m&MC_SWING)==0)return false;}
 return (p->combat&(MC_PUNCH|MC_KICK))==(MC_PUNCH|MC_KICK);
}
static inline bool mc_decode(const uint8_t*b,size_t n,USMControlPolicy*out){
 if(!out)return false;memset(out,0,sizeof *out);if(!b||n!=USM_CONTROL_BYTES||memcmp(b,"MCT1",4)||mc_u16(b+4)!=1||mc_u16(b+6)||mc_u16(b+18))return false;
 USMControlPolicy p={mc_u16(b+8),mc_u16(b+10),mc_u16(b+12),mc_u16(b+14),mc_u16(b+16)};if(!mc_valid(&p))return false;*out=p;return true;
}
static inline unsigned mc_mask(const USMControlPolicy*p,bool world,bool known,bool swing,bool combat,bool escape,unsigned baseline,unsigned verified_prompt){
 if(!world)return 0;if(!mc_valid(p)||!known||escape)return baseline&MC_ALL;
 unsigned forced=verified_prompt&MC_ALL;if(p->hold_swing&&(forced&MC_SWING))forced=(forced&~MC_SWING)|MC_JUMP;
 return (combat?p->combat:swing?p->swing:p->idle)|forced;
}
static inline USMControlPolicy mc_stock(void){return(USMControlPolicy){.idle=MC_REQUIRED,.swing=MC_REQUIRED,.combat=MC_REQUIRED|MC_PUNCH|MC_KICK,.hold_ms=180,.hold_swing=1};}
const USMControlPolicy*usm_patch_control_policy(void);
static inline USMControlPolicy mc_active(void){
#ifdef USM_UPDATE_ENABLED
 const USMControlPolicy*p=usm_patch_control_policy();if(mc_valid(p))return *p;
#endif
 return mc_stock();
}

#endif /* USM_CONTROL_POLICY_H_DEFINED */
