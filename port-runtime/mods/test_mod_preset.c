#include "mod_preset.h"
#include <assert.h>
#include <string.h>
int main(void) {
 assert(usm_visual_preset_current()==USM_VISUAL_RESTORED);
 assert(!usm_visual_preset_select((USMVisualPreset)99));
 assert(usm_visual_preset_select(USM_VISUAL_ORIGINAL));
 assert(!usm_visual_common_dir()&&!usm_visual_skin_dir()&&!usm_visual_world_dir());
 assert(usm_visual_preset_select(USM_VISUAL_COMIC));
 assert(strstr(usm_visual_skin_dir(),"comic"));
 assert(strstr(usm_visual_common_dir(),"common"));
 assert(usm_visual_preset_select(USM_VISUAL_RESTORED));
 assert(strstr(usm_visual_skin_dir(),"restored"));
 assert(!usm_visual_world_dir());
 assert(usm_visual_preset_select(USM_VISUAL_RESTORED_HD_SIGNS));
 assert(usm_visual_preset_current()==3&&strstr(usm_visual_skin_dir(),"restored")&&strstr(usm_visual_world_dir(),"world-hd"));
 assert(!usm_visual_preset_select((USMVisualPreset)4));
 assert(usm_visual_preset_select(USM_VISUAL_RESTORED));
 usm_visual_preset_lock();
 assert(!usm_visual_preset_select(USM_VISUAL_COMIC));
 assert(usm_visual_preset_current()==USM_VISUAL_RESTORED);
}
