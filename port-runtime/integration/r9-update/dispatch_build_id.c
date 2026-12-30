#include "dispatch_build_id.h"
#include <string.h>
static uint8_t build[32];static bool ready;
void usm_dispatch_set_build_id(const uint8_t hash[32]){if(!hash||ready)return;memcpy(build,hash,32);ready=true;}
const uint8_t*usm_dispatch_build_id(void){return ready?build:0;}
