#include "mod_preset.h"
#include <stdatomic.h>
#include <stddef.h>
/* Low two bits hold preset; bit 2 freezes choice before the game thread starts. */
static atomic_uint state = ATOMIC_VAR_INIT(USM_VISUAL_RESTORED);
bool usm_visual_preset_select(USMVisualPreset p) {
    if(p<USM_VISUAL_ORIGINAL || p>USM_VISUAL_RESTORED_HD_SIGNS) return false;
    unsigned old=atomic_load(&state);
    while(!(old&4U)) {
        if(atomic_compare_exchange_weak(&state,&old,(unsigned)p)) return true;
    }
    return false;
}
void usm_visual_preset_lock(void) { atomic_fetch_or(&state,4U); }
USMVisualPreset usm_visual_preset_current(void) { return (USMVisualPreset)(atomic_load(&state)&3U); }
const char *usm_visual_common_dir(void) {
    return usm_visual_preset_current()==USM_VISUAL_ORIGINAL?NULL:"romfs:/texmod/common/";
}
const char *usm_visual_skin_dir(void) {
    switch(usm_visual_preset_current()) {
        case USM_VISUAL_RESTORED_HD_SIGNS:
        case USM_VISUAL_RESTORED: return "romfs:/texmod/restored/";
        case USM_VISUAL_COMIC: return "romfs:/texmod/comic/";
        default: return NULL;
    }
}

const char *usm_visual_world_dir(void) {
    return usm_visual_preset_current()==USM_VISUAL_RESTORED_HD_SIGNS ? "romfs:/texmod/world-hd/" : NULL;
}
