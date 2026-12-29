#ifndef P114_RAMKEY_H
#define P114_RAMKEY_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
typedef struct {
 void *ctx;
 bool (*serial)(void*);
 bool (*owner_live)(void*,uint64_t);
 bool (*consume_local_confirm)(void*,uint64_t);
 bool (*entropy)(void*,uint8_t*,size_t);
 uintptr_t (*critical_enter)(void*);
 void (*critical_exit)(void*,uintptr_t);
 bool recovery_verified,owner_link_verified,ram_private_verified,phone_csprng_verified,callbacks_verified,disconnect_revocation_verified,critical_verified,entropy_verified;
} p114_ramkey_policy;
typedef struct {p114_ramkey_policy p;uint64_t epoch,last_epoch;uint8_t key[32];bool ready,active,revoke_pending;} p114_ramkey;
void p114_wipe(void*,size_t);
bool p114_hmac_sha256(const uint8_t*,size_t,const uint8_t*,size_t,uint8_t[32]);
bool p114_ramkey_init(p114_ramkey*,const p114_ramkey_policy*);
bool p114_ramkey_provision(p114_ramkey*,uint64_t,uint8_t key32[32]);
/* False on nonserial: no erasure claimed. BSP must revoke live owner immediately and
   queue serialized revoke/tick, guaranteed before next session. */
void p114_ramkey_request_revoke(p114_ramkey*);
bool p114_ramkey_revoke(p114_ramkey*);
bool p114_ramkey_tick(p114_ramkey*);
bool p114_ramkey_hmac(void*,const uint8_t*,size_t,uint8_t[32]);
bool p114_ramkey_random(void*,uint8_t*,size_t);
#endif
