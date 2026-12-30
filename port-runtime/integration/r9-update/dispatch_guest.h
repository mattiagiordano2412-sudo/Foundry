#pragma once
#include "dispatch_vm.h"
#include "rt.h"
/* Startup only. Never hot-swap while guest frames are executing. */
bool dispatch_guest_install(const DispatchProgram*);
bool dispatch_guest_install_set(const DispatchSet*); /* startup only, entire selected record */
void dispatch_guest_clear(void);
bool dispatch_guest_try(uint32_t, Ctx*);
bool dispatch_guest_span(uint32_t addr,uint32_t len); /* native-only arena validation, no module access */

void dispatch_guest_pin_ctx(Ctx*);
bool dispatch_guest_failed(void);
uint64_t dispatch_guest_successful_calls(void);

void dispatch_guest_record_external(bool ok);
