#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#define USM_RIGID_PACKET_MTU 1200
#define USM_RIGID_PACKET_HEADER 50
#define USM_RIGID_PACKET_TAG 16
#define USM_RIGID_PACKET_MAX_BONES 80
typedef struct {uint8_t room[16];uint64_t session_nonce,rig_fingerprint;uint32_t mesh_id;uint16_t bones;uint8_t slot,skin;} USMRigidRoom;
/* One exact verified rigid palette packet. Other matrices use exact float
   fallback. The receiver supplies locally validated selected skin, mesh,
   bone count and full runtime rig fingerprint; never trust packet resources. */
bool usm_rigid_packet_encode(const USMRigidRoom*,uint32_t seq,const float (*bones)[16],const uint8_t key[32],uint8_t *out,size_t cap,size_t *written);
bool usm_rigid_packet_decode(const USMRigidRoom*,const uint8_t *packet,size_t size,const uint8_t key[32],uint32_t last,bool seen,uint32_t *seq,float (*bones)[16]);
