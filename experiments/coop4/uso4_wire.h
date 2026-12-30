#ifndef USO4_WIRE_H
#define USO4_WIRE_H
#include "uso2_wire.h"
#define USO4_SLOTS 3u
#define USO4_SIZE 208u
#define USO4_UPSTREAM 255u
#define USO4_HOST 0u
#define USO4_MEMBER_TTL_MS UINT64_C(2000)
#define USO4_MAX_ROOM_MS UINT64_C(1800000)
enum { USO4_JOIN=1, USO4_POSE=2, USO4_BYE=3, USO4_REQUEST=4, USO4_SNAPSHOT=5 };
enum { USO4_CRIME=1, USO4_RACE=2 };
enum { USO4_ACTIVE=1, USO4_COMPLETE=2, USO4_EXPIRED=3 };
enum { USO4_PROGRESS=1, USO4_FINISH=2 };
typedef struct {
 uint64_t event_id;
 uint32_t generation,host_seq;
 uint8_t type,status,member_mask,checkpoint_count,finish_order[3],disconnected_mask;
 uint16_t progress[3];
} USO4Objective;
typedef struct {uint64_t event_id;uint32_t generation;uint8_t action;uint16_t checkpoint;} USO4Request;
typedef struct {
 uint8_t kind,sender,target,room[16];uint64_t seq;
 USO2Frame pose; /* Used only for POSE; slot set to sender even at slot 2. */
 USO4Objective objective;
 USO4Request request;
} USO4Frame;
typedef struct {uint8_t ip[4];uint16_t port;} USO4Endpoint;
typedef struct {USO4Endpoint endpoint;uint8_t key[32];bool live,seen;uint64_t last_seq,last_seen;} USO4Member;
typedef struct {
 uint8_t room[16];USO4Member member[3];uint64_t deadline,last_clock;
 bool configured,has_snapshot;USO4Frame snapshot;
} USO4Router;
typedef struct {USO4Endpoint target;uint8_t packet[USO4_SIZE];} USO4Delivery;
typedef struct {
 USO4Endpoint host;uint8_t room[16],key[32],slot;
 bool configured,seen[3][3];uint64_t last_seq[3][3],deadline,last_clock;
} USO4Peer;
bool uso4_encode(const USO4Frame*,const uint8_t key[32],uint8_t out[USO4_SIZE]);
bool uso4_decode(const uint8_t*,size_t,const uint8_t key[32],const uint8_t room[16],USO4Frame*);
bool uso4_router_init(USO4Router*,const uint8_t room[16],const USO4Endpoint endpoints[3],const uint8_t keys[3][32],uint64_t now,uint64_t room_ms);
/* -1 rejects; 0..3 deliveries; JOIN may carry cached snapshot to joining guest.
   Guest REQUEST goes ONLY to slot 0, and cannot change cached state. */
int uso4_route(USO4Router*,const uint8_t*,size_t,const USO4Endpoint*,uint64_t now,USO4Delivery out[3]);
bool uso4_peer_init(USO4Peer*,uint8_t slot,const uint8_t room[16],const uint8_t key[32],USO4Endpoint host,uint64_t now,uint64_t room_ms);
bool uso4_peer_receive(USO4Peer*,const uint8_t*,size_t,const USO4Endpoint*,uint64_t now,USO4Frame*);
#endif
