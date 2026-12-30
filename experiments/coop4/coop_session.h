#ifndef USM_COOP_SESSION_H
#define USM_COOP_SESSION_H
#include "uso4_wire.h"
#include "uso4_rig.h"
#include "shared_objective.h"
typedef enum { USM_COOP_LOCKED, USM_COOP_WAITING_EVENT, USM_COOP_MATCHED_OBJECTIVE } USMCoopStatus;
/* A real original-game adapter must bind these callbacks on the game thread.
 * Native readiness is never inferred from packet data. Remote pose callback is
 * telemetry only; no actor spawning, damage or mission mutation is authorized. */
typedef struct {
 bool (*native_ready)(void *ctx);
 bool (*verify_source)(void *ctx,const USMObjObservation *event);
 bool (*match_original_event)(void *ctx,uint64_t event_id,uint8_t type);
 void (*remote_pose_telemetry)(void *ctx,uint8_t slot,const USO2Frame *pose);
 void *ctx;
 /* The actual original loader supplies each verified compatible rig identity;
  * never use a network-provided fingerprint as its own proof. */
 uint64_t (*expected_rig)(void *ctx,uint8_t slot);
 void (*remote_rig)(void *ctx,const USO4RigFrame *authenticated,
                    const float world[USO4_RIG_BONES][16],uint64_t now_ms);
} USMCoopNativeHooks;
typedef struct {
 USO4Peer peer;
 USO4RigReplay rig_replay;
 USMObjState objective;
 USMCoopNativeHooks hooks;
 uint64_t tx_seq,rig_tx_seq,last_snapshot_ms;
 bool active,dirty,has_sent;
} USMCoopSession;
bool usm_coop_bind(USMCoopSession*,uint8_t slot,const uint8_t room[16],const uint8_t key[32],USO4Endpoint router,uint64_t now,uint64_t room_ms,const USMCoopNativeHooks*);
void usm_coop_unbind(USMCoopSession*);
USMCoopStatus usm_coop_status(const USMCoopSession*);
bool usm_coop_join(USMCoopSession*,uint8_t out[USO4_SIZE]);
bool usm_coop_receive(USMCoopSession*,const uint8_t*,size_t,const USO4Endpoint*,uint64_t now);
bool usm_coop_host_source(USMCoopSession*,const USMObjObservation*);
bool usm_coop_snapshot(USMCoopSession*,uint64_t now,uint8_t out[USO4_SIZE]);
bool usm_coop_guest_request(USMCoopSession*,uint8_t action,uint16_t checkpoint,uint8_t out[USO4_SIZE]);
bool usm_coop_send_pose(USMCoopSession*,const USO2Frame*,uint8_t out[USO4_SIZE]);
bool usm_coop_receive_rig(USMCoopSession*,const uint8_t*,size_t,const USO4Endpoint*,uint64_t now);
bool usm_coop_send_rig(USMCoopSession*,const USO4RigFrame*,uint8_t out[USO4_RIG_SIZE]);
#endif
