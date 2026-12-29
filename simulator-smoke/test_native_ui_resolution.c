#include "native_ui_resolution.h"
#include <assert.h>
#include <stdio.h>
int main(void){USMUiSize p=usm_ui_render_size(1140,526,100,2048,945,true);assert(p.w==2048&&p.h==944);p=usm_ui_render_size(1140,526,100,2048,945,false);assert(p.w==1140&&p.h==526);p=usm_ui_render_size(1140,526,75,2048,945,false);assert(p.w==854&&p.h==394);p=usm_ui_render_size(1140,526,100,945,2048,true);assert(p.w==1140&&p.h==526);p=usm_ui_render_size(1140,526,100,9999,9999,true);assert(p.w==1140&&p.h==526);p=usm_ui_render_size(0,0,100,0,0,false);assert(p.w==160&&p.h==90);puts("native UI size / fallback guards pass");}
