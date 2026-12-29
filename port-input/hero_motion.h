#pragma once
#include <stdint.h>
#include <stdbool.h>
/* Original owner executable:
 * controller constructor f_4728d0 -> vtable 0x87ead8
 * is_swinging f_679250 -> slot+44 -> f_449a70 compares +0x0c with 3.
 * Restrict contextual traversal emphasis to actual Spider-Man type 1, not
 * Peter/Venom or raw swing/zip buttons consumed by scripted events. */
static inline int usm_motion_classify(uint32_t vt,uint32_t slot44,uint32_t hero_type,uint32_t state){
 if(vt!=0x87ead8u||slot44!=0x449a70u||hero_type!=1u||state>7u)return -1;
 return state==3u?1:0;
}
static inline bool usm_motion_fresh(uint64_t now,uint64_t observed){
 return observed&&now>=observed&&now-observed<=250000000ull;
}
