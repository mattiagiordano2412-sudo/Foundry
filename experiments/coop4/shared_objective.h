#ifndef USM_SHARED_OBJECTIVE_H
#define USM_SHARED_OBJECTIVE_H
#include <stdint.h>
#include <stdbool.h>
/* Pure session-scoped reducer. No original game writes, awards, unlocks, or networking.
 * Host=authenticated slot 0. Caller serializes all operations on one owner thread.
 * Feature must remain unavailable until original-game evidence verifier exists. */
#define USM_OBJ_SLOTS 3u
#define USM_OBJ_ALL 7u
enum { USM_OBJ_NONE=0, USM_OBJ_CRIME=1, USM_OBJ_RACE=2 };
enum { USM_OBJ_HIDDEN=0, USM_OBJ_ACTIVE=1, USM_OBJ_COMPLETE=2, USM_OBJ_EXPIRED=3 };
enum { USM_OBJ_PROGRESS=1, USM_OBJ_FINISH=2, USM_OBJ_BEGIN=3,
       USM_OBJ_END=4, USM_OBJ_EXPIRE=5, USM_OBJ_DISCONNECT=6 };
typedef struct {
 uint64_t event_id;
 uint32_t generation,host_seq;
 uint8_t type,status,member_mask,checkpoint_count,finish_order[USM_OBJ_SLOTS],disconnected_mask;
 uint16_t progress[USM_OBJ_SLOTS];
} USMSharedObjective;
/* BEGIN: generation=0, event_id is actual stable stock event identity, type/member_mask/count supplied.
 * Other actions: generation/event_id match active event; slot is target participant.
 * PROGRESS is next exact per-participant checkpoint/contribution; FINISH after final checkpoint;
 * END is explicit observed stock completion, not inferred from counts. */
typedef struct {
 uint64_t event_id;
 uint32_t generation;
 uint8_t action,slot,type,member_mask,checkpoint_count;
 uint16_t checkpoint;
} USMObjObservation;
/* Must independently verify actual stock event/activity in current shared world; a peer packet,
 * pose proximity, timer or claimed checkpoint alone is NOT evidence. Reject when unbound.
 * For DISCONNECT, independently verified authenticated session member departure suffices. */
typedef bool (*USMObjVerify)(void *context,const USMObjObservation *event);
typedef struct {
 USMSharedObjective value;
 USMObjVerify verify;
 void *context;
 uint8_t local_slot;
 bool initialized;
} USMObjState;
bool usm_obj_init(USMObjState *,uint8_t local_slot,USMObjVerify,void *);
/* Adapter entry points: source observation is a host-side verified native event,
 * not a network command; untrusted peer requests are strictly progress/finish
 * for the authenticated sender's own slot and still require independent evidence. */
typedef struct {uint64_t event_id;uint32_t generation;uint8_t action;uint16_t checkpoint;} USMObjRequest;
bool usm_obj_host_source(USMObjState *,const USMObjObservation *);
bool usm_obj_host_request(USMObjState *,uint8_t authenticated_sender,const USMObjRequest *);
/* Shared verifier-backed implementation. Prefer the separate adapter entry points. */
bool usm_obj_host_observe(USMObjState *,uint8_t authenticated_sender,const USMObjObservation *);
bool usm_obj_snapshot_valid(const USMSharedObjective *);
bool usm_obj_apply_snapshot(USMObjState *,uint8_t authenticated_sender,const USMSharedObjective *);
#endif
