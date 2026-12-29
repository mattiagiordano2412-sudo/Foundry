#pragma once
#include <stdint.h>
#include <stdatomic.h>
#include <stdbool.h>
/* Only the 12 owner-derived, exact-verified signs. Full RGBA bytes, not delta;
   caps admitted queued+live replacement allocations (not total game memory). */
#define USM_HD_SIGN_BUDGET (12u*1024u*1024u)
#define USM_HD_SIGN_MIN_FREE (128u*1024u*1024u)
typedef struct {uint32_t hash,w,h,levels,bytes;} USMHDSign;
static inline const USMHDSign* usm_hd_sign_descriptor(uint32_t hash) {
    static const USMHDSign signs[]={
        {0xd90975e9u,256,128,7,174752}, {0x73bea2a0u,512,128,7,349504},
        {0x2dc70731u,256,128,7,174752}, {0x42eda73bu,512,256,7,699008},
        {0x8a259691u,256,128,7,174752}, {0x7f331ff5u,256,128,7,174752},
        {0x99e321b3u,256,128,7,174752}, {0xef7006ffu,512,256,7,699008},
        {0xbe4340b3u,256,128,7,174752}, {0xa18dbb6fu,512,128,7,349504},
        {0x9d629837u,256,128,7,174752}, {0xd9f6b7b2u,512,128,7,349504}
    };
    for(unsigned i=0;i<sizeof signs/sizeof signs[0];++i) if(signs[i].hash==hash)return &signs[i];
    return 0;
}
static inline bool usm_hd_sign_reserve(_Atomic uint32_t* budget,uint32_t bytes,uint64_t available) {
    if(!bytes||bytes>USM_HD_SIGN_BUDGET || available<USM_HD_SIGN_MIN_FREE)return false;
    uint32_t used=atomic_load(budget);
    while(used<=USM_HD_SIGN_BUDGET-bytes) {
        if(atomic_compare_exchange_weak(budget,&used,used+bytes))return true;
    }
    return false;
}
static inline bool usm_hd_sign_release(_Atomic uint32_t* budget,uint32_t bytes) {
    if(!bytes)return true;
    uint32_t used=atomic_load(budget);
    while(used>=bytes) {
        if(atomic_compare_exchange_weak(budget,&used,used-bytes))return true;
    }
    return false;
}
