#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
/* Versioned interpreted gameplay ABI. No raw guest/host pointer or OS access. */
#define USM_LOGIC_ABI 1u
#define USM_LOGIC_MAX_SOURCE 65536u
#define USM_LOGIC_HEAP (2u*1024u*1024u)
typedef struct USMLogicVM USMLogicVM;
typedef enum { USM_LOGIC_CAMERA, USM_LOGIC_CONTEXT, USM_LOGIC_QTE, USM_LOGIC_MOVEMENT, USM_LOGIC_SWING, USM_LOGIC_COMBAT, USM_LOGIC_CROWD, USM_LOGIC_RENDER, USM_LOGIC_NETWORK, USM_LOGIC_EVENT_COUNT } USMLogicEvent;
/* Each hook accepts a typed, normalized integer vector. Modules may omit hooks;
   the signed shell always provides the stock safe fallback. */
USMLogicVM *usm_logic_new(const char *source,size_t bytes);
void usm_logic_free(USMLogicVM *vm);
bool usm_logic_run(USMLogicVM *vm,USMLogicEvent event,const int32_t *args,size_t count,int32_t *out,size_t outputs);
size_t usm_logic_heap_peak(const USMLogicVM *vm);
unsigned usm_logic_failures(const USMLogicVM *vm);
uint32_t usm_logic_exports(const USMLogicVM *vm);
/* Real R9 camera seam. Invoked after exact original touch snapshots, before
   writing native guest axes. A malformed script never changes fallback. */
bool usm_logic_camera(USMLogicVM *vm,int rx,int ry,int invert_x,int invert_y,int gain_permille,int *x,int *y);
