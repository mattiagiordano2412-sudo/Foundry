#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#define USO2_SIZE 144u
#define USO2_NAME_BYTES 32u
enum { USO2_JOIN=1,USO2_POSE=2,USO2_BYE=3,USO2_CITY=1 };
typedef struct {
 uint8_t kind,slot,skin,web_mask;
 uint8_t room[16];
 uint32_t seq,tick,world;
 float pos[3],quat[4];uint16_t anim;float phase,left_web[3],right_web[3];
 char name[USO2_NAME_BYTES];
} USO2Frame;
/* Canonical ASCII initial native client; UTF-8 usernames need explicit NFC
 validation in the native UI. No path, unbounded payload, or guest pointer. */
bool uso2_name_valid(const char name[USO2_NAME_BYTES]);
bool uso2_frame_valid(const USO2Frame *frame);
bool uso2_encode(const USO2Frame *frame,const uint8_t key[32],uint8_t out[USO2_SIZE]);
bool uso2_decode(const uint8_t *packet,size_t size,const uint8_t key[32],const uint8_t room[16],USO2Frame *out);
bool uso2_newer(uint32_t candidate,uint32_t last,bool seen);
