#pragma once
#include <stdatomic.h>
#include "usm_update.h"
#include "logic_vm.h"
/* Owner-independent C ABI. Exact storage and address-to-index mapping live
 * only in the private AOT link provider; source-only SDK archive intentionally
 * has unresolved symbols. Existing private generated entries still address
 * the same _usm_entry_bits array. */
#define USM_ENTRY_CAPACITY 65536u
#define USM_ENTRY_MAX_WORDS (USM_ENTRY_CAPACITY/32u)
extern _Atomic uint32_t usm_entry_bits[];
extern const uint32_t usm_private_entry_word_count;
bool usm_private_entry_index(uint32_t address,unsigned *index);
static inline bool usm_entry_active(unsigned i){
 uint32_t w=atomic_load_explicit(&usm_entry_bits[i>>5],memory_order_relaxed);
 if(!(w&(UINT32_C(1)<<(i&31))))return false;
 atomic_thread_fence(memory_order_acquire);return true;
}
#define USM_ENTRY_ACTIVE(i) usm_entry_active(i)
/* Startup only. Candidate is authenticated parser output; no untrusted raw caller. */
bool core_prepare_verified(const USMUpdateView*);
bool core_abort_prestart(void);
bool core_seal_workers(void);
bool core_running(void);
bool usm_entry_try(uint32_t,Ctx*);
void core_pin_game_ctx(Ctx*);
float core_swing_value(float,bool);
USMLogicVM *core_lua_vm(void);
