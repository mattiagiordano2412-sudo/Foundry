#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
typedef struct { bool (*span)(void *,uint32_t,size_t);uint16_t (*read16)(void *,uint32_t);uint32_t (*read32)(void *,uint32_t);void (*write32)(void *,uint32_t,uint32_t); void *ctx;} ModeMem;
typedef struct { uint32_t pc[2],field[4]; bool active; } ModeVars;
/* Identify original operands on exact named getter calls, not fixed heap addresses. */
bool mode_vars_capture(ModeVars*,const ModeMem*,uint32_t pc);
bool mode_vars_values(ModeVars*,const ModeMem*,uint32_t out[4]);
bool mode_vars_can_enter(ModeVars*,const ModeMem*);
bool mode_vars_enter(ModeVars*,const ModeMem*);
bool mode_vars_restore(ModeVars*,const ModeMem*);
