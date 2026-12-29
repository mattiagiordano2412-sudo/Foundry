#include "mode_vars.h"
#include "usm_android.h"
#include "android_heap.h"
static ModeVars state;
static bool span(void*x,uint32_t a,size_t n){(void)x;return a&&n&&n<=UINT32_MAX-a&&usm_heap_contains((const void*)H(a))&&usm_heap_contains((const void*)H(a+(uint32_t)n-1));}
static uint16_t rd16(void*x,uint32_t a){(void)x;return LD16(a);}
static uint32_t rd32(void*x,uint32_t a){(void)x;return LD32(a);}
static void wr32(void*x,uint32_t a,uint32_t v){(void)x;ST32(a,v);}
static const ModeMem mem={span,rd16,rd32,wr32,0};
void usm_mode_capture(uint32_t pc){if(mode_vars_capture(&state,&mem,pc))vlog("[FREEV] validated original script branch PC=%08x\n",pc);}
bool usm_mode_can_enter(void){return mode_vars_can_enter(&state,&mem);}
bool usm_mode_enter(void){bool ok=mode_vars_enter(&state,&mem);vlog("[FREEV] four exact original mode variables enter=%d\n",ok);return ok;}
bool usm_mode_restore(void){bool ok=mode_vars_restore(&state,&mem);vlog("[FREEV] four exact original mode variables restore=%d\n",ok);return ok;}
