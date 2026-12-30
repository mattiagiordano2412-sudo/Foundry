#pragma once
#include "usm_update.h"
/* Private app storage. Main thread only; immutable view lifetime until process exit. */
typedef bool (*USMUpdatePreflight)(const USMUpdateView*,void*);
typedef struct { USMUpdatePreflight preflight;void*preflight_ctx; char root[1024];uint32_t baseline;USMUpdateVerify verify;void*key;uint8_t*bytes;size_t bytes_length;USMUpdateView selected;bool candidate; } USMUpdateStore;
bool usm_update_store_open(USMUpdateStore*,const char*,uint32_t,USMUpdateVerify,void*);
void usm_update_store_set_preflight(USMUpdateStore*,USMUpdatePreflight,void*);
bool usm_update_store_stage(USMUpdateStore*,const uint8_t*,size_t);
/* 0 invalid/failed/replay; 1 staged or same pending version; 2 installed version >= signed release. */
int usm_update_store_check_stage(USMUpdateStore*,const uint8_t*,size_t);
/* File descriptor of completed local download, read-only snapshot with exact length. Does not close fd or change its cursor. */
int usm_update_store_check_stage_fd(USMUpdateStore*,int fd,uint64_t expected_length);
bool usm_update_store_boot_good(USMUpdateStore*);
/* Prestart only, after disposing any VM consuming candidate bytes. Retains watermark. */
bool usm_update_store_reject_candidate(USMUpdateStore*);
/* Main thread/current store only: durably request rollback on NEXT launch. Never swaps live pointers. */
bool usm_update_store_mark_rollback(USMUpdateStore*);
void usm_update_store_close(USMUpdateStore*);
/* immutable selected data; available to renderer after prestart bind */
void usm_update_bind(const USMUpdateView*);
const USMUpdateView*usm_update_selected(void);
