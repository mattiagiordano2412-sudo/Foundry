#pragma once
#include "shard_store.h"
#define USM_PATCH_SHARDS_ID 13u
typedef bool (*USMExternalProgress)(void *ctx,uint64_t verified,uint64_t total,uint32_t chunks,uint32_t total_chunks);
typedef bool (*USMExternalFetch)(void *ctx,const char digest_hex[65],uint32_t exact_bytes,int *completed_fd);
/* Trusted bundle catalog bytes only; bind before parser/store and keep for process. */
bool usm_catalog_install(const uint8_t*,size_t);
const uint8_t *usm_catalog_build_pin(void);
bool usm_catalog_allowed(uint32_t,void*);
bool usm_catalog_reserved_path(uint32_t,char*,size_t);
uint32_t usm_catalog_lookup(const char*);
const char *usm_catalog_path(uint32_t);
int usm_catalog_open_original(void*,uint32_t);
bool usm_external_fetch_ex(const USMReleaseManifest*,const char*,USMExternalFetch,USMExternalProgress,void*);
bool usm_external_fetch(const USMReleaseManifest*,const char*,USMExternalFetch,void*);
bool usm_external_ready(const USMReleaseManifest*,const char*,const char*);
bool usm_external_ready_scripts(const USMReleaseManifest*,const char*,const char*,const USMScriptSet*);
bool usm_external_prestart(const USMReleaseManifest*,const char*,const char*);
bool usm_external_prestart_scripts(const USMReleaseManifest*,const char*,const char*,const USMScriptSet*);
void usm_external_close(void);
bool usm_external_failed(void);
int usm_external_open(const char*,int);
int usm_external_probe(const char*,int);
/* Engine original path wrappers must call these in place of CTN-only hooks. */
int usm_resource_open(const char*,int);
int usm_resource_probe(const char*,int);

/* Explicit combined claim, including fail-closed invalid overlay. */
bool usm_resource_claimed(const char*);
