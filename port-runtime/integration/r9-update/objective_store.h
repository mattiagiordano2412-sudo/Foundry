#ifndef USM_R10_OBJECTIVE_STORE_SHARED_H
#define USM_R10_OBJECTIVE_STORE_SHARED_H
#include "duo_rules.h"
#include <stdbool.h>
typedef struct {int dir;char filename[80];DRState old;} DRPersist;
/* App-owned sibling of campaign save root only; initialized from trusted
   ApplicationSupport path, never from rule or peer input. */
bool drp_install(const char*root);
bool drp_open(DRPersist*,const DRRules*,const uint8_t digest[32],bool duo);
bool drp_commit(DRPersist*,const DRRules*,DRState*);
void drp_close(DRPersist*);

#endif /* USM_R10_OBJECTIVE_STORE_SHARED_H */
