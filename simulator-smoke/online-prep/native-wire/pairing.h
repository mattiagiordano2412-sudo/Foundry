#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#define DUO_INVITE_TEXT 82u
#define DUO_PAIR_PACKET 88u
typedef struct {uint8_t ip[4];uint16_t port;uint8_t room[16],key[32];} DuoInvite;
typedef struct {uint32_t ipv4;uint16_t port;} DuoEndpoint;
enum {DUO_PAIR_HELLO=1, DUO_PAIR_CHALLENGE=2, DUO_PAIR_PROOF=3, DUO_PAIR_ACK=4};
typedef struct {
 DuoInvite invite;DuoEndpoint expected;uint8_t client[16],host[16];
 uint64_t deadline;unsigned role,phase;bool pinned;
} DuoPair;
bool duo_invite_valid(const DuoInvite*);
bool duo_invite_encode(const DuoInvite*,char out[DUO_INVITE_TEXT]);
bool duo_invite_decode(const char*,DuoInvite*);
void duo_pair_clear(DuoPair*);
bool duo_pair_begin(DuoPair*,const DuoInvite*,unsigned role,DuoEndpoint expected,const uint8_t freshNonce[16],uint64_t now);
bool duo_pair_hello(const DuoPair*,uint8_t out[DUO_PAIR_PACKET]);
bool duo_pair_retry(const DuoPair*,uint8_t out[DUO_PAIR_PACKET]);
/* Process a datagram from an actual source endpoint; returns true iff verified
   and a reply is generated. A valid final ACK sets pinned but has no reply.
   Host never pins before a valid challenge proof; no external discovery. */
bool duo_pair_receive(DuoPair*,DuoEndpoint,const uint8_t*,size_t,const uint8_t freshNonce[16],uint64_t now,uint8_t out[DUO_PAIR_PACKET]);
