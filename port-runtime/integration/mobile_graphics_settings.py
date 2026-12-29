"""Append mobile graphics settings without shifting the original ten row indices.
Apply after progression_safety.options and existing R5 transforms. Settings save remains atomic.
"""
from progression_safety import once

_PARSE='''/* New mobile settings are a strict, bounded appendix to the existing settings.ini. */
#define MOBILE_RES_ROW 10
#define MOBILE_STYLE_ROW 11
#define MOBILE_GRADE_ROW 12
static const char* const mobile_keys[3]={"mobile_resolution","visual_preset","color_grade"};
static const int mobile_max[3]={2,2,1},mobile_default[3]={0,1,0};
static int parse_mobile_option(const char*line,int*idx,int*value){
    for(int k=0;k<3;k++){
        size_t n=strlen(mobile_keys[k]);
        if(strncmp(line,mobile_keys[k],n)||line[n]!='=')continue;
        const char*p=line+n+1;char*end=NULL;
        while(*p==' '||*p=='\\t')p++;
        if(*p<'0'||*p>'9')return 0;
        errno=0;long v=strtol(p,&end,10);
        if(errno||end==p||v<0||v>mobile_max[k])return 0;
        while(*end==' '||*end=='\\t'||*end=='\\r'||*end=='\\n')end++;
        if(*end)return 0;
        *idx=k;*value=(int)v;return 1;
    }return 0;
}
int options_startup_mobile_value(const char*key){
    if(!key)return -1;
    int k=0;while(k<3&&strcmp(key,mobile_keys[k]))k++;
    if(k==3)return -1;
    int result=mobile_default[k];FILE*f=fopen(USM_DIR "settings.ini","r");
    if(!f)f=fopen("romfs:/settings.ini","r");
    if(f){char line[128];while(fgets(line,sizeof line,f)){int idx,v;if(parse_mobile_option(line,&idx,&v)&&idx==k)result=v;}fclose(f);}
    return result;
}
/* Called by renderer as a saved-restart option. Cache once, not file I/O per frame. */
int options_get_color_grade(void){
    static _Atomic int stored=-1;int v=atomic_load(&stored);
    if(v<0){v=options_startup_mobile_value("color_grade");int expected=-1;atomic_compare_exchange_strong(&stored,&expected,v);v=atomic_load(&stored);}
    return v==1;
}
'''

def options(s):
    s=once(s,'#include "options_menu.h"','#include "options_menu.h"\n#include <stdatomic.h>\n#include <errno.h>')
    s=once(s,'    {"Chrome reflections", 0, 2, {"Off", "On"}, "Restart needed. The game\'s shiny reflection pass (untested)"}\n};',
           '''    {"Chrome reflections", 0, 2, {"Off", "On"}, "Restart needed. The game's shiny reflection pass (untested)"},
    {"Internal resolution", 0, 3, {"Balanced", "HD", "Max"}, "Save settings and reopen. Higher resolution uses more GPU memory."},
    {"Visual style", 1, 3, {"Original", "Restored", "Comic"}, "Save settings and reopen. Uses the installed visual pack."},
    {"Color grade", 0, 2, {"Off", "On"}, "Save settings and reopen. Optional extra post-processing pass."}
};''')
    s=once(s,'static MenuRow s_controls_rows[] = {',_PARSE+'\nstatic MenuRow s_controls_rows[] = {')
    s=once(s,'    s_graphics_rows[9].cur = 0; /* chrome: the game\'s own setting */',
           '    s_graphics_rows[9].cur = 0; /* chrome: the game\'s own setting */\n    for(int k=0;k<3;k++)s_graphics_rows[MOBILE_RES_ROW+k].cur=mobile_default[k];')
    s=once(s,'chrome=%d\\n\\n",\n            s_graphics_rows[0].cur',
           'chrome=%d\\nmobile_resolution=%d\\nvisual_preset=%d\\ncolor_grade=%d\\n\\n",\n            s_graphics_rows[0].cur')
    s=once(s,'s_graphics_rows[8].cur, s_graphics_rows[9].cur);',
           's_graphics_rows[8].cur,s_graphics_rows[9].cur,\n            s_graphics_rows[MOBILE_RES_ROW].cur,s_graphics_rows[MOBILE_STYLE_ROW].cur,s_graphics_rows[MOBILE_GRADE_ROW].cur);')
    # Scope the load hook to load_settings (several prior read-only scanners have similar loops).
    i=s.index('static void load_settings(void) {');j=s.index('static void init_gui_gl(void);',i)
    t=s[i:j];t=once(t,'        int v;\n        if (sscanf(line, "view_dist=%d", &v) == 1) {',
                  '''        int v,idx;
        if(parse_mobile_option(line,&idx,&v)){s_graphics_rows[MOBILE_RES_ROW+idx].cur=v;continue;}
        if (sscanf(line, "view_dist=%d", &v) == 1) {''');s=s[:i]+t+s[j:]
    # Reset is explicit but never destructive: write a replacement with defaults, or preserve disk file.
    s=once(s,'            remove(USM_DIR "settings.ini");\n            reset_defaults();\n            s_status_msg = "Player defaults restored";',
           '''            reset_defaults();
            s_status_msg=save_settings()?"Defaults saved; reopen to apply":"Defaults in memory only; previous settings kept";''')
    return s

def header(s):
    return once(s,'int options_startup_hq_caps(void);','int options_startup_mobile_value(const char* key); /* strict saved mobile option, -1 if unknown */\nint options_get_color_grade(void); /* saved-restart choice, cached */\nint options_startup_hq_caps(void);')
