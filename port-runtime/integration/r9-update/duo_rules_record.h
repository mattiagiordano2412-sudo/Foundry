#ifndef USM_R10_DUO_RULES_RECORD_SHARED_H
#define USM_R10_DUO_RULES_RECORD_SHARED_H
#include "duo_rules.h"
#define USM_PATCH_DUO_RULE_ID 16u
#ifndef USM_DUO_RULES_DEV_ENABLE
#define USM_DUO_RULES_DEV_ENABLE 0
#endif
typedef struct {bool present;DRRules rules;const uint8_t*canonical;} USMDuoRuleRecord;
static inline bool usm_duo_rule_record_decode(const uint8_t*p,size_t n,USMDuoRuleRecord*out){
 if(!out)return false;
 *out=(USMDuoRuleRecord){0};
#if USM_DUO_RULES_DEV_ENABLE
 if(!dr_decode(p,n,&out->rules))return false;
 out->canonical=p;out->present=true;return true;
#else
 (void)p;(void)n;return false;
#endif
}

#endif /* USM_R10_DUO_RULES_RECORD_SHARED_H */
