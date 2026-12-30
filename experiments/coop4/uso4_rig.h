#ifndef USO4_RIG_H
#define USO4_RIG_H
#include "uso4_wire.h"
#define USO4_RIG_SIZE 1204u
#define USO4_RIG_BONES 66u
#define USO4_RIG_BYTES 924u
typedef struct {
 uint8_t sender,target,room[16];uint64_t seq,rig;
 USO2Frame pose;float root[16];uint8_t payload[USO4_RIG_BYTES];
} USO4RigFrame;
typedef struct {uint8_t room[16];bool initialized,seen[3];uint64_t last_seq[3],last_clock;} USO4RigReplay;
typedef struct {USO4Endpoint target;uint8_t packet[USO4_RIG_SIZE];} USO4RigDelivery;
/* Only original rigid codec. Full-float fragmentation and web-path packets
   remain separate future work. Rig fingerprint is caller-provisioned/verified. */
bool uso4_rig_encode(const USO4RigFrame*,const uint8_t key[32],uint8_t out[USO4_RIG_SIZE]);
bool uso4_rig_decode(const uint8_t*,size_t,const uint8_t key[32],const uint8_t room[16],uint64_t expected_rig,USO4RigFrame*);
bool uso4_rig_world(const USO4RigFrame*,float world[USO4_RIG_BONES][16]);
bool uso4_rig_replay_init(USO4RigReplay*,const uint8_t room[16]);
/* Control room must already be joined. This separate rig channel does not
   refresh JOIN liveness. Keep replay state for whole room (including rejoin). */
int uso4_rig_route(const USO4Router*,USO4RigReplay*,const uint8_t*,size_t,const USO4Endpoint*,uint64_t now,const uint64_t expected_rig[3],USO4RigDelivery out[2]);
bool uso4_rig_peer_receive(const USO4Peer*,USO4RigReplay*,const uint8_t*,size_t,const USO4Endpoint*,uint64_t now,uint64_t expected_rig,USO4RigFrame*);
#endif
