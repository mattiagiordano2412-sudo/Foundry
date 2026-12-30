#pragma once
#include "script_guard.h"
#define USM_PATCH_MISSION_SCRIPT_ID 15u
#define USM_SCRIPT_MAX 64u
typedef struct {uint32_t version,count;USMScriptApproval item[USM_SCRIPT_MAX];} USMScriptSet;
/* Only called on authenticated outer USMDATA2 record. Exact version required. */
bool usm_script_record_decode(const uint8_t*,size_t,uint32_t,USMScriptSet*);
bool usm_script_policy(const char*,int,int,const uint8_t*,const USMScriptSet*);
