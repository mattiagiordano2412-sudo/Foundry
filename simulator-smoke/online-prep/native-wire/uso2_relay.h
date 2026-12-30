#pragma once
#include "uso2_wire.h"
typedef struct {uint8_t family;uint8_t address[16];uint16_t port;} USO2Endpoint;
typedef struct {bool live,seq_seen;uint32_t last_seq;uint64_t seen_ms;USO2Endpoint endpoint;uint8_t skin;char name[32];} USO2Member;
typedef struct {uint8_t room[16],key[32];USO2Member member[2];uint64_t last_clock;} USO2Relay;
typedef enum { USO2_REJECT=0,USO2_ACCEPT_LOCAL=1,USO2_FORWARD=2 } USO2Route;
bool uso2_relay_init(USO2Relay*,const uint8_t room[16],const uint8_t key[32]);
/* addr is the actual datagram sender, not packet-provided. Only verified
   room members and exact identity/sequence may forward. No outbound socket. */
USO2Route uso2_relay_route(USO2Relay*,const uint8_t *packet,size_t n,const USO2Endpoint *addr,uint64_t monotonic_ms,USO2Endpoint *target);
