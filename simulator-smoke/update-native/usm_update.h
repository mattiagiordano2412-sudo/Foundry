#pragma once
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#define USM_UPDATE_MAX_BYTES (64u*1024u*1024u)
#define USM_UPDATE_MAX_FILES 32u
#define USM_UPDATE_ABI 8u
#define USM_UPDATE_SIG_BYTES 256u
typedef bool (*USMUpdateVerify)(const uint8_t*,size_t,const uint8_t*,size_t,void*);
typedef struct {uint32_t hash;const uint8_t*dds;size_t length;} USMUpdateItem;
typedef struct {uint32_t version,count;USMUpdateItem item[USM_UPDATE_MAX_FILES];} USMUpdateView;
/* Fixed canonical envelope signed over every byte through final DDS. Signature callback must
 * use pinned release RSA-2048/SHA256 public key, and fail closed if unavailable. */
bool usm_update_parse(const uint8_t*,size_t,uint32_t minimum_version,USMUpdateVerify,void*,USMUpdateView*);
