#pragma once
#include <stdbool.h>
#include <stdint.h>
/* Previous complete scene classification, not a weather change.
 * One missing classification is common in the actual translated game;
 * never confuse missing evidence with an immediate world exit. */
/* D3DCMP_ALWAYS (8) never clips a fragment through stencil. Keep
 * the state itself untouched; this predicate only classifies fog. */
static inline bool usm_stencil_clips(uint32_t enabled,uint32_t func){return enabled&&func!=8;}
typedef struct {bool world; unsigned empty,thin;} USMWorldFogState;
static inline bool usm_world_fog_step(USMWorldFogState*s,bool game_fog,bool cutscene,bool explicit_nonworld,uint32_t draws){
 if(!game_fog||cutscene||explicit_nonworld){s->world=false;s->empty=s->thin=0;return false;}
 if(draws>=24){s->world=true;s->empty=s->thin=0;return true;}
 if(!s->world){s->empty=s->thin=0;return false;}
 if(!draws){
  if(++s->empty>2){s->world=false;s->empty=s->thin=0;}
 }else{
  s->empty=0;
  if(++s->thin>12){s->world=false;s->thin=0;}
 }
 return s->world;
}
