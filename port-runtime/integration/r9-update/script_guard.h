#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
/* Native private reviewed descriptors only. No descriptor may come from an
 * unsigned data. Authenticated ID15 descriptors are publisher-reviewed;
 * the VM cannot prove mission semantics. One descriptor per exact script row. */
typedef struct {
 char path[192]; uint8_t pack_sha256[32],script_sha256[32];
 uint32_t resource_hash,resource_size,literal_offset,old_bits,new_bits,semantic;
 float minimum,maximum;
} USMScriptApproval;
bool usm_script_is_pcpack(const char *path);
bool usm_script_approval_valid(const USMScriptApproval*);
bool usm_script_check_other_asset(const char*,int,int);
bool usm_script_guard_fd(const char *path,int base,int output,const uint8_t *signed_base_sha,
                         const USMScriptApproval *approvals,size_t count);
