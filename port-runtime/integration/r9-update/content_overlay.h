#pragma once
#include "script_record.h"
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/stat.h>
#define USM_PATCH_CONTENT_ID 10u
#define USM_CONTENT_MAX 32u
#define USM_CONTENT_PATH_MAX 191u
#define USM_CONTENT_OUTPUT_MAX (512u*1024u*1024u)
#define USM_CONTENT_BASE_MAX (1024u*1024u*1024u)
#define USM_CONTENT_OP_MAX 16384u
#define USM_CONTENT_TOTAL_OP_MAX 65536u
#define USM_CONTENT_DISK_RESERVE (64u*1024u*1024u)
typedef struct { const uint8_t *path,*base_digest,*data,*output_digest; uint32_t path_length,length,encoded_length,kind,ops; } USMContentItem;
typedef struct {uint32_t count;USMContentItem item[USM_CONTENT_MAX];} USMContentView;
/* ID10 CTN1 remains valid. CTN2 has length, stored length, kind, op-count, base and output SHA256; see README. */
bool usm_content_parse(const uint8_t*,size_t,USMContentView*);
/* On verified selected view, initialize once before game threads. Base must match every entry. */
bool usm_content_prepare(const USMContentView*,const char*game_dir,const char*private_root);
bool usm_content_prepare_scripts(const USMContentView*,const char*,const char*,const USMScriptSet*);
void usm_content_close(void);
/* root is app-owned dedicated ResourceStage directory, not arbitrary saves. */
bool usm_content_cleanup(const char*root);
bool usm_content_failed(void);
uint32_t usm_content_successful_reads(void);
/* Exact selected entries including tombstones, case-insensitive only for private namespace. */
bool usm_content_claimed(const char*romfs);
/* Tombstone-only signed releases have no descriptor to read before boot-good. */
bool usm_content_has_payload(const USMContentView*);
/* -2 absent, -1 found but rejected, >=0 independent read-only regular descriptor. */
int usm_content_open(const char*romfs,int flags);
/* Metadata-only checks never advance successful resource-read count. */
int usm_content_probe(const char*romfs,int flags);

/* Only canonical signed MP4 resources; fd stays open and local staged path is
 * stable for entire playback. -2 absent, -1 rejected, 0 acquired. */
typedef struct {int fd;char path[1100];struct stat pinned;} USMMovieLease;
int usm_content_movie_acquire(const char*romfs,USMMovieLease*);
bool usm_content_movie_check(const USMMovieLease*);
void usm_content_movie_release(USMMovieLease*);
bool usm_content_movie_claimed(const char*romfs,unsigned kind);
void usm_content_movie_fault(void);

/* Detached candidate verification; never changes active stage or movie lease. */
bool usm_content_preflight_scripts(const USMContentView*,const char*,const char*,const USMScriptSet*);
