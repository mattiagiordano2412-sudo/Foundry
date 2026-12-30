#ifndef USM_R10_OBJECTIVE_RUNTIME_SHARED_H
#define USM_R10_OBJECTIVE_RUNTIME_SHARED_H
#include "duo_rules.h"
#include "objective_store.h"
#include <stdint.h>
/* States are only display telemetry; no gameplay command or actor writes. */
enum {OBJ_HIDDEN,OBJ_WAITING,OBJ_ACTIVE,OBJ_COMPLETE,OBJ_EXPIRED,OBJ_INCOMPATIBLE,OBJ_STORAGE};
bool dr_obj_rule(DRRules*,uint8_t digest[32]);
bool dr_obj_enabled(void);
void dr_obj_reset(void);
void dr_obj_solo_pose(const float pos[3],uint64_t ns);
void dr_obj_publish(unsigned status,uint32_t score,const DRRules*,const float pos[3]);
bool dr_obj_text(char out[160]);

#endif /* USM_R10_OBJECTIVE_RUNTIME_SHARED_H */
