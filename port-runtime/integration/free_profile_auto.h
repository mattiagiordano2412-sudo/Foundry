#pragma once
#include <stdbool.h>
#include <stdint.h>
typedef enum { AUTO_NONE,AUTO_KEY_F,AUTO_KEY_R,AUTO_KEY_E,AUTO_POINTER_DOWN,AUTO_POINTER_UP,AUTO_POINTER_CANCEL } FreeProfileAction;
typedef enum { AUTO_IDLE,AUTO_WAIT_PROFILE,AUTO_KEYS,AUTO_POINTER_HELD,AUTO_DONE } FreeProfilePhase;
typedef struct { FreeProfilePhase phase; uint32_t actor; uint8_t expected; bool pending; uint64_t armed_at,last_action; } FreeProfileAuto;
/* All calls must run on guest UI thread. This controller never reads/writes guest memory. */
void free_profile_arm(FreeProfileAuto*,uint64_t);
FreeProfileAction free_profile_tick(FreeProfileAuto*,uint64_t,bool sandbox,bool stable,uint32_t actor,uint16_t selected,const uint8_t bytes[8],bool queues_idle);
void free_profile_action_result(FreeProfileAuto*,FreeProfileAction,bool success,uint64_t now);
