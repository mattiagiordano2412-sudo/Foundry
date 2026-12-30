#pragma once
#include "dispatch_vm.h"
/* Pure native scalar adapter, no pointers to guest data exposed to module.
 * candidate only: enabled explicitly after owner real-world motion validation.
 * phase and eligibility are not module writable. */
float swing_entry_scalar(const DispatchProgram *p,float stock,bool eligible);
