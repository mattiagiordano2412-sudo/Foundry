#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#define USM_RELEASE_ABI 9u
#define USM_RELEASE_MAX_MANIFEST (1024u*1024u)
#define USM_RELEASE_MAX_SHARD (8u*1024u*1024u)
#define USM_RELEASE_MAX_BLOBS 4096u
#define USM_RELEASE_MAX_ASSETS 1024u
#define USM_RELEASE_MAX_REFS 65536u
#define USM_RELEASE_MAX_ASSET (1024ull*1024ull*1024ull)
#define USM_RELEASE_MAX_TOTAL (2ull*1024ull*1024ull*1024ull)
#define USM_RELEASE_SIGNATURE 256u
#define USM_RELEASE_REPLACE 1u
#define USM_RELEASE_ADD 2u
/* Engine-declared numeric banks; IDs remain independent of original catalog count. */
#define USM_RELEASE_RESERVED_FIRST 4096u
#define USM_RELEASE_RESERVED_BANKS 7u
#define USM_RELEASE_RESERVED_PER_BANK 128u
static inline bool usm_release_reserved(uint32_t id){return id>=USM_RELEASE_RESERVED_FIRST&&id<USM_RELEASE_RESERVED_FIRST+USM_RELEASE_RESERVED_BANKS*USM_RELEASE_RESERVED_PER_BANK;}
typedef bool (*USMReleaseVerify)(const uint8_t*,size_t,const uint8_t*,size_t,void*);
typedef bool (*USMReleaseAllowedAsset)(uint32_t numeric_id,void*);
typedef struct {const uint8_t*sha256;uint32_t size;} USMReleaseBlob;
typedef struct {uint32_t id,kind;uint64_t base_size,output_size;const uint8_t*base_sha256,*output_sha256,*ordered_refs;uint32_t part_count;} USMReleaseAsset;
typedef struct {uint32_t version,blob_count,asset_count,schema;uint64_t total_output,total_shards;const uint8_t*build,*blob_table,*asset_table,*end;} USMReleaseManifest;
/* Immutable input view, no copies/allocations, no arbitrary URLs/paths on wire. Signature before parsing. */
bool usm_release_parse(const uint8_t*,size_t,uint32_t min_version,const uint8_t build_pin[32],USMReleaseVerify,void*key,USMReleaseAllowedAsset,void*allowed_ctx,USMReleaseManifest*);
bool usm_release_blob(const USMReleaseManifest*,uint32_t index,USMReleaseBlob*);
bool usm_release_next_asset(const USMReleaseManifest*,const uint8_t**cursor,USMReleaseAsset*);
bool usm_release_part(const USMReleaseAsset*,uint32_t index,uint32_t*out);
