#pragma once
#include "duo_rules.h"
#define DRS_PACKET 1188u
#define DRS_TAG_OFF 1156u
typedef bool (*DRSMac)(const uint8_t key[32],const void*,size_t,uint8_t out[32]);
typedef enum {DRS_OFF,DRS_NEGOTIATING,DRS_READY,DRS_INCOMPATIBLE,DRS_EXPIRED} DRSStatus;
typedef struct {DRRules rules; DRState state; uint8_t room[16],binding[32],digest[32],key[32]; DRSMac mac; uint64_t start,clock,peer_last; uint32_t tx,rx,session; uint8_t role; bool hello,ack; DRSStatus status; uint32_t remote_score; bool remote_complete,remote_expired;} DRSession;
bool drs_init(DRSession*,const DRRules*,const uint8_t room[16],const uint8_t challenge_binding[32],const uint8_t digest[32],const uint8_t key[32],unsigned role,uint32_t session,uint64_t now,DRSMac);
void drs_reset(DRSession*);
void drs_tick(DRSession*,uint64_t);
bool drs_send(DRSession*,uint8_t out[DRS_PACKET],uint64_t);
bool drs_receive(DRSession*,const uint8_t*,size_t,uint64_t);
bool drs_pose(DRSession*,unsigned role,uint32_t seq,const float pos[3],bool validated_city,uint64_t now);
