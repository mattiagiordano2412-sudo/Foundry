#pragma once
#include <stdbool.h>
typedef enum { USM_VISUAL_ORIGINAL=0, USM_VISUAL_RESTORED=1, USM_VISUAL_COMIC=2, USM_VISUAL_RESTORED_HD_SIGNS=3 } USMVisualPreset;
/* Selection is immutable for one game session; no reload of live textures. */
bool usm_visual_preset_select(USMVisualPreset p);
void usm_visual_preset_lock(void);
USMVisualPreset usm_visual_preset_current(void);
const char *usm_visual_common_dir(void);
const char *usm_visual_skin_dir(void);
const char *usm_visual_world_dir(void);
