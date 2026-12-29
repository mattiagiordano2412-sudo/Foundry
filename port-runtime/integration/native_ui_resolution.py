def transform(s):
 a='static void apply_render_scale(void) {';assert s.count(a)==1
 s=s.replace(a,'''#include "native_ui_resolution.h"
#if defined(USM_IOS) || defined(USM_NATIVE_UI_QA)
extern bool usm_ios_gl_drawable_size(int*,int*);
#endif
extern bool usm_direct_menu_active(void);
static unsigned native_ui_hold;
'''+a)
 a='''    int w = (s_base_w * pct / 100) & ~1, h = (s_base_h * pct / 100) & ~1;
    if (w < 160) w = 160;
    if (h < 90) h = 90;''';assert s.count(a)==1
 s=s.replace(a,'''    int dw=0,dh=0;
#if defined(USM_IOS) || defined(USM_NATIVE_UI_QA)
    usm_ios_gl_drawable_size(&dw,&dh);
#endif
    bool native_ui=usm_pad_menu_is_open()||(usm_pad_context_mode()==USM_TOUCH_NATIVE_MENU&&usm_direct_menu_active());
    if(native_ui)native_ui_hold=3;else if(native_ui_hold){native_ui_hold--;native_ui=true;}
    USMUiSize q=usm_ui_render_size(s_base_w,s_base_h,pct,dw,dh,native_ui);
    int w=q.w,h=q.h;''')
 return s
