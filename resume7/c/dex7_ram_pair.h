#ifndef DEX7_RAM_PAIR_H
#define DEX7_RAM_PAIR_H
#include "dex7_resume.h"
/* Optional powered-only credential, never NVM. External qualified serialized owner
 * must distinguish transient session loss from explicit pair revoke. */
typedef struct{
 void *ctx;bool(*owner_live)(void*,const d7_binding*);
 bool(*consume_local_tap)(void*,const d7_binding*);
 bool(*authorize_phone_wake)(void*,const d7_binding*);
 bool(*traffic_idle)(void*);bool(*phone_random)(void*,uint8_t*,size_t);
 bool ram_qualified,owner_qualified,local_tap_qualified,enrollment_qualified,
      monotonic_qualified,revoke_barrier_qualified,phone_rng_qualified,phone_wake_qualified;
} d7_ram_policy;
typedef struct{
 d7_binding binding;d7_ram_policy p;d7_resume attempt;
 uint8_t root[32];uint64_t counter;uint32_t last_attempt,rate_start;uint8_t role,rate_count;
 bool active,started_once;
} d7_ram_pair;
/* Fresh 32-byte root comes only from explicitly confirmed authenticated local enrollment.
 * It remains separate from all session keys. Provision consumes mutable input. */
bool d7_ram_provision(d7_ram_pair*,const d7_ram_policy*,const d7_binding*,unsigned,uint8_t root[32],bool);
bool d7_ram_open(d7_ram_pair*,uint32_t);
bool d7_ram_start(d7_ram_pair*,uint8_t out[D7_FRAME],uint32_t);
bool d7_ram_receive(d7_ram_pair*,const uint8_t*,size_t,uint8_t out[D7_FRAME],size_t*,uint32_t);
bool d7_ram_take(d7_ram_pair*,uint8_t out[32],uint32_t);
void d7_ram_end_attempt(d7_ram_pair*);
void d7_ram_revoke(d7_ram_pair*);
#endif
