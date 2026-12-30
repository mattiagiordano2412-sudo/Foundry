#pragma once
#include <stdint.h>
typedef enum { USM_UPDATE_IDLE=0,USM_UPDATE_CHECKING,USM_UPDATE_AVAILABLE,USM_UPDATE_DOWNLOADING,USM_UPDATE_STAGED,USM_UPDATE_FAILED,USM_UPDATE_CURRENT } USMUpdateStatus;
typedef struct {USMUpdateStatus state;uint64_t received,total;} USMUpdateBadge;
/* Calls are from main/UI thread, updates monotonically progress for a single download. */
int usm_update_badge_progress(USMUpdateBadge *b,uint64_t received,uint64_t total);
float usm_update_badge_green(const USMUpdateBadge *b);
