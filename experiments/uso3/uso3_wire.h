#ifndef USO3_WIRE_H
#define USO3_WIRE_H
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

#define USO3_SLOTS 3u
#define USO3_SIZE 72u
#define USO3_UPSTREAM 255u
#define USO3_MEMBER_TTL_MS UINT64_C(2000)
#define USO3_MAX_ROOM_MS UINT64_C(1800000)
enum { USO3_JOIN=1, USO3_SAMPLE=2, USO3_BYE=3 };

typedef struct {
 uint8_t kind,sender,target;
 uint8_t room[16];
 uint64_t seq; /* Never wraps: retire room before reusing a sequence. */
 uint32_t sample; /* Synthetic marker, NOT a pose or production game state. */
} USO3Frame;
typedef struct { uint8_t ip[4]; uint16_t port; } USO3Endpoint;
typedef struct {
 USO3Endpoint endpoint;
 uint8_t key[32]; /* Unique for each participant, supplied privately. */
 bool live,seen;
 uint64_t last_seq,last_seen;
} USO3Member;
typedef struct {
 uint8_t room[16];
 USO3Member member[USO3_SLOTS];
 uint64_t deadline,last_clock;
 bool configured;
} USO3Router;
typedef struct { USO3Endpoint target; uint8_t packet[USO3_SIZE]; } USO3Delivery;
typedef struct {
 USO3Endpoint host;
 uint8_t room[16],key[32],slot;
 bool configured,seen[USO3_SLOTS];
 uint64_t last_seq[USO3_SLOTS],deadline,last_clock;
} USO3Peer;

/* New experimental wire. The old USO2 protocol is not changed. */
bool uso3_encode(const USO3Frame*,const uint8_t key[32],uint8_t out[USO3_SIZE]);
bool uso3_decode(const uint8_t*,size_t,const uint8_t key[32],const uint8_t room[16],USO3Frame*);
/* Three pre-authorized endpoints and separate 256-bit keys. No discovery, dynamic
   admission, endpoint migration or public matchmaking. Clock comes from the host,
   never from the packet. Caller must provision fresh room and keys each session. */
bool uso3_router_init(USO3Router*,const uint8_t room[16],const USO3Endpoint endpoints[3],const uint8_t keys[3][32],uint64_t now,uint64_t room_ms);
/* Return -1 on rejection; otherwise number of deliveries (0..2).
   Outputs are reauthenticated for EACH recipient using its own key. */
int uso3_route(USO3Router*,const uint8_t*,size_t,const USO3Endpoint *actual_source,uint64_t now,USO3Delivery out[2]);
bool uso3_peer_init(USO3Peer*,uint8_t slot,const uint8_t room[16],const uint8_t key[32],USO3Endpoint host,uint64_t now,uint64_t room_ms);
/* Receivers accept only host-originated, individually authenticated fan-out;
   retain independent high-water marks for the other two senders. */
bool uso3_peer_receive(USO3Peer*,const uint8_t*,size_t,const USO3Endpoint *actual_source,uint64_t now,USO3Frame*);
#endif
