#ifndef USM_CORE_SOURCE_TEST_EMPTY
#error "NO empty descriptors in a production or SDK archive; explicit unit test only"
#endif
#if (defined(USM_CORE_LEGACY_ENABLE)&&USM_CORE_LEGACY_ENABLE)||(defined(USM_CORE_SWING_ENABLE)&&USM_CORE_SWING_ENABLE)||(defined(USM_CORE_MATH_ENABLE)&&USM_CORE_MATH_ENABLE)
#error "empty descriptor provider must never activate any native contract"
#endif
#include "core_startup.h"
const MathContract contracts[1]={{0}};
const unsigned contract_count=0;
_Atomic uint32_t usm_entry_bits[1];
const uint32_t usm_private_entry_word_count=1;
bool usm_private_entry_index(uint32_t address,unsigned*index){(void)address;(void)index;return false;}
bool math_guest_span(uint32_t a,uint32_t n){(void)a;(void)n;return false;}
