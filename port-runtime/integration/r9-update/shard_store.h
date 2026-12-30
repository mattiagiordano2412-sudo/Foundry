#pragma once
#include "shard_manifest.h"
#include "script_record.h"
/* App-private designated root ExternalShards. Owner/main-thread import/prepare/close only.
   After complete prepare, read-only open/probe may be called by engine; close only after quiesce. */
typedef struct USMShardStore USMShardStore;
/* Trusted compiled/private catalog maps numeric original asset ID to exact read-only original FD.
 * It must use no-follow path traversal and own policy, not accept untrusted dynamic paths.
 * Caller returns a fresh independent fd; store closes it. */
/* Reserved ADD only: resolver returns this on proven absent exact path and all aliases. */
#define USM_SHARD_ORIGINAL_ABSENT (-2)
typedef int (*USMReleaseOpenOriginal)(void *ctx,uint32_t asset_id);
USMShardStore*usm_shards_open_ingestion(const char*external_shards_root);
USMShardStore*usm_shards_open_store(const char*external_shards_root);
/* View must be produced by authenticated usm_release_parse for exact installed build.
 * Source is completed regular fd, never mapped, never modified or closed; exact expected size.
 * Cache filename is digest-only. No independent release watermark or activation. */
bool usm_shards_has_blob(USMShardStore*,const USMReleaseManifest*,uint32_t);
bool usm_shards_import(USMShardStore*,const USMReleaseManifest*,uint32_t blob_index,int source_fd);
/* Optional preflight prior to staging outer release: checks every blob and every original. */
bool usm_shards_ready(USMShardStore*,const USMReleaseManifest*,USMReleaseOpenOriginal,void*);
/* Selected outer signed release only, before game threads. All outputs verified before ready flag. */
bool usm_shards_prepare(USMShardStore*,const USMReleaseManifest*,USMReleaseOpenOriginal,void*);
bool usm_shards_prepare_scripts(USMShardStore*,const USMReleaseManifest*,USMReleaseOpenOriginal,void*,const USMScriptSet*);
/* Numeric exact allowlist redirection by engine. -2 absent, -1 found but invalid/denied, or independent read-only fd. */
int usm_shards_open(USMShardStore*,uint32_t id,int flags);
int usm_shards_probe(USMShardStore*,uint32_t id,int flags);
bool usm_shards_failed(const USMShardStore*);
uint32_t usm_shards_successful_reads(const USMShardStore*);
void usm_shards_close_store(USMShardStore*);
void usm_shards_blob_hex(const USMReleaseBlob*,char out[65]);
