#pragma once
#include "dispatch_vm.h"
/* Exact original scalar callsite hook. Native startup-only binding. No runtime
 * patch activation or arbitrary addresses permitted. Compiles OFF by default. */
bool swing_startup_bind(const DispatchSet*);
float swing_entry_at_callsite(uint32_t state_object,float stock);

void swing_startup_clear(void);
