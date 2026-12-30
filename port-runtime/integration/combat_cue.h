#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <math.h>
#include <string.h>
/* Exact owner executable: named get_last_attacker() handler 0x67ae80, vtable slots +114/+118, resolver 0x601660.
   This is a positive-only cue; UNKNOWN and NO_VALID_NEAR_ATTACKER are never a proof of safety. */
typedef bool (*USMCueRead)(void *ctx,uint32_t addr,void *out,uint32_t length);
typedef enum { USM_CUE_UNKNOWN=-1,USM_CUE_NO_VALID_NEAR_ATTACKER=0,USM_CUE_PRIOR_ATTACKER_NEAR=1 } USMCueResult;
typedef struct { uint32_t hero,attacker,handle;float distance; } USMCueEvidence;
static inline bool usm_cue_read32(USMCueRead read,void*ctx,uint32_t p,uint32_t*out){return p&&p<0x80000000u&&p<=0x7ffffffcu&&read(ctx,p,out,4);}
static inline USMCueResult usm_combat_cue(USMCueRead read,void*ctx,USMCueEvidence*out){
 USMCueEvidence e={0};if(out)*out=e;if(!read)return USM_CUE_UNKNOWN;uint32_t world,hero,vt,has,get,cmp,h,idx,table,handle2,actor,hm,am,check;
 if(!usm_cue_read32(read,ctx,0x95c770u,&world)||!world||world>0x7ffffdccu||!usm_cue_read32(read,ctx,world+0x230u,&hero)||!hero||hero>0x7fffff93u)return USM_CUE_UNKNOWN;
 if(!usm_cue_read32(read,ctx,hero,&vt)||vt!=0x8846d0u||!usm_cue_read32(read,ctx,vt+0x114u,&has)||has!=0x4b8b10u||!usm_cue_read32(read,ctx,vt+0x118u,&get)||get!=0x4b8b20u)return USM_CUE_UNKNOWN;
 if(!usm_cue_read32(read,ctx,hero+0x68u,&cmp)||!cmp||cmp>0x7ffffec4u||!usm_cue_read32(read,ctx,cmp+0x138u,&h))return USM_CUE_UNKNOWN;
 if(!h)return USM_CUE_NO_VALID_NEAR_ATTACKER;
 idx=h&0x3fffu;
 if(idx>=0x2800u||!usm_cue_read32(read,ctx,0x95a0d0u,&table)||!table||table>0x7ffebfffu)return USM_CUE_UNKNOWN;
 if(!usm_cue_read32(read,ctx,table+8*idx+4,&handle2)||handle2!=h||!usm_cue_read32(read,ctx,table+8*idx,&actor)||!actor||actor==hero||actor>0x7fffffecu)return USM_CUE_UNKNOWN;
 if(!usm_cue_read32(read,ctx,hero+0x14u,&hm)||!hm||hm>0x7fffffc4u||!usm_cue_read32(read,ctx,actor+0x14u,&am)||!am||am>0x7fffffc4u)return USM_CUE_UNKNOWN;
 float hp[3],ap[3];if(!read(ctx,hm+0x30u,hp,12)||!read(ctx,am+0x30u,ap,12))return USM_CUE_UNKNOWN;
 float d2=0;for(unsigned i=0;i<3;i++){if(!isfinite(hp[i])||!isfinite(ap[i]))return USM_CUE_UNKNOWN;float d=hp[i]-ap[i];d2+=d*d;}
 if(!isfinite(d2)||!usm_cue_read32(read,ctx,world+0x230u,&check)||check!=hero||!usm_cue_read32(read,ctx,cmp+0x138u,&check)||check!=h||!usm_cue_read32(read,ctx,table+8*idx+4,&check)||check!=h)return USM_CUE_UNKNOWN;
 e=(USMCueEvidence){hero,actor,h,sqrtf(d2)};if(out)*out=e;
 return d2<=144.0f?USM_CUE_PRIOR_ATTACKER_NEAR:USM_CUE_NO_VALID_NEAR_ATTACKER;
}
