#pragma once
#include "dispatch_vm.h"
#include "math_contract.h"
#define CORE_ID11_MAX (72u*1024u)
#define CORE_SECTION_LEGACY 1u
#define CORE_SECTION_MATH 2u
/* Called ONLY after enclosing USMDATA2 signature/outer version checks.
 * Accept legacy USMWASM1 directly or USMCORE2 canonical sections.
 * Both outputs cleared on any failure. */
bool core_record_decode(const uint8_t*,size_t,uint32_t,const uint8_t[32],DispatchSet*,MathSet*);
