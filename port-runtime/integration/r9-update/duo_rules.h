#ifndef USM_R10_DUO_RULES_SHARED_H
#define USM_R10_DUO_RULES_SHARED_H
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
/* Declarative objective rules, decoded only from shell-authenticated module.
   No file/socket/guest pointer. Host owns state and monotonic clock. */
#define DR_RULE_BYTES 48u
#define DR_SAVE_BYTES 32u
typedef struct {uint32_t revision,objective,radius_cm,hold_ms,timeout_ms,reward,skin_mask;int32_t center[3];} DRRules;
typedef struct {uint32_t objective,revision,session,score,last[2];uint64_t started,clock,inside[2],last_seen[2];uint8_t seen,arrived,complete,required;bool active;} DRState;
typedef struct {uint32_t seq;int32_t pos[3];uint8_t role;bool authenticated,city,linked;} DRObservation;
bool dr_decode(const uint8_t*,size_t,DRRules*);
bool dr_name(const char*);
bool dr_skin(const DRRules*,unsigned);
bool dr_start(DRState*,const DRRules*,uint32_t session,uint64_t now);
bool dr_start_solo(DRState*,const DRRules*,uint32_t session,uint64_t now);
bool dr_observe(DRState*,const DRRules*,const DRObservation*,uint64_t host_now);
bool dr_tick(DRState*,const DRRules*,uint64_t host_now);
bool dr_save(const DRState*,uint8_t out[DR_SAVE_BYTES]);
bool dr_restore(DRState*,const DRRules*,const uint8_t*,size_t);

#endif /* USM_R10_DUO_RULES_SHARED_H */
