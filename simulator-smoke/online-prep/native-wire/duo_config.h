#pragma once
#include "pairing.h"
#include <stdbool.h>
#include <stdint.h>
typedef struct {unsigned role;uint64_t token;char name[32];DuoInvite invite;} DuoConfig;
typedef enum {DUO_CONFIG_IDLE,DUO_CONFIG_REQUESTED,DUO_CONFIG_READY,DUO_CONFIG_ACTIVE} DuoConfigState;
uint64_t duo_config_request(unsigned role);
bool duo_config_pending(uint64_t *token,unsigned *role);
bool duo_config_commit(uint64_t token,unsigned role,const char *name,const char *invite);
bool duo_config_take(unsigned role,DuoConfig*);
bool duo_config_cancel(uint64_t token);
void duo_config_clear(void);
DuoConfigState duo_config_state(unsigned *role);
