#ifndef DEX7_RESUME_H
#define DEX7_RESUME_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
enum {D7_PHONE=1,D7_WATCH=2,D7_FRAME=154,D7_BIND=56,D7_NONCE=32,D7_SECRET=32};
typedef struct {uint8_t pair[16],phone[16],watch[16];uint64_t generation;} d7_binding;
/* Durable provisioning and monotonic generation verification intentionally outside this module.
 * alive must check exact pinned binding, consent, live local lease and revocation atomically.
 * random must supply qualified fresh bytes; no deterministic nonce across runs. */
typedef struct {void *ctx;bool(*alive)(void*,const d7_binding*);bool(*random)(void*,uint8_t*,size_t);
 bool storage_qualified,entropy_qualified,owner_qualified,local_tap_qualified;} d7_policy;
typedef struct {d7_binding bind;d7_policy p;uint8_t mac[32],kdf[32],na[32],nb[32],secret[32];
 uint32_t started;uint8_t role,stage;bool started_once,closed,ready;} d7_resume;
/* Root is long-term pair credential, never a V5/V6 traffic key. Input consumed.
 * Zero-initialized object is one attempt only, never re-initialize after close. */
bool d7_init(d7_resume*,const d7_policy*,const d7_binding*,unsigned,uint8_t root[32],uint32_t);
bool d7_phone_start(d7_resume*,uint8_t out[D7_FRAME],uint32_t);
bool d7_receive(d7_resume*,const uint8_t*,size_t,uint8_t out[D7_FRAME],size_t*,uint32_t);
bool d7_take(d7_resume*,uint8_t out[32],uint32_t);
bool d7_tick(d7_resume*,uint32_t);
void d7_close(d7_resume*);
#endif
