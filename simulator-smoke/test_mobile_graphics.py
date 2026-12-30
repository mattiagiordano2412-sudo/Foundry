"""Compile actual appended graphics parser and atomic settings save/load from transformed source."""
from pathlib import Path
import runpy,tempfile,subprocess,re,os
if os.environ.get('USM_GENERATED_RUNTIME'):
    s=(Path(os.environ['USM_GENERATED_RUNTIME'])/'options_menu.c').read_text()
else:
    import mobile_graphics_settings as g
    ns=runpy.run_path(str(Path(__file__).with_name('test_progression.py')))
    s=g.options(ns['o'])
    import quality_stability as quality
    s=quality.options(s)
assert s.index('"Chrome reflections"')<s.index('"Internal resolution"')<s.index('"Visual style"')<s.index('"Color grade"')
parts=[]
i=s.index('typedef struct {\n    const char* name;');j=s.index('static MenuRow* s_tab_rows[NUM_TABS]',i);parts.append(s[i:j])
i=s.index('static void reset_defaults(void)');j=s.index('static void init_gui_gl(void);',i);parts.append(s[i:j])
with tempfile.TemporaryDirectory(prefix='usm-mobile-setting-fixture-') as td:
 p=Path(td);code=r'''
#ifdef __APPLE__
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <assert.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#include <errno.h>
#include <unistd.h>
#include <stdarg.h>
#include "quality_profile.h"
#define usm_patch_value(id,fallback) (fallback)
#define USM_DIR "%s/"
#define CULL_ROW 5
#define ANIM_ROW 6
#define SMOKE_ROW 7
#define fsdevCommitDevice(x) ((void)0)
static void vlog(const char*f,...){(void)f;}
'''%td+''.join(parts)+r'''
int main(void){
 reset_defaults();
 assert(sizeof(s_graphics_rows)/sizeof(*s_graphics_rows)==13);
 assert(s_graphics_rows[9].cur==0&&s_graphics_rows[10].cur==USM_QUALITY_DEFAULT&&s_graphics_rows[11].cur==1&&s_graphics_rows[12].cur==0);
 assert(options_startup_mobile_value("mobile_resolution")==USM_QUALITY_DEFAULT&&options_startup_mobile_value("visual_preset")==1&&options_startup_mobile_value("color_grade")==0);
 assert(options_startup_mobile_value("badkey")==-1&&options_startup_mobile_value(NULL)==-1);
 int idx,v;unsigned n=0;
 const char*invalid[]={"mobile_resolution=3","mobile_resolution=-1","mobile_resolution=2x","mobile_resolution=","mobile_resolution=abc","mobile_resolution=99999999999999999999999999999","visual_preset=4","color_grade=4","color_grade=0.1","visual_preset =1","color_grade=1 #junk","other=1"};
 for(size_t k=0;k<sizeof invalid/sizeof *invalid;k++){assert(!parse_mobile_option(invalid[k],&idx,&v));n++;}
 assert(parse_mobile_option("mobile_resolution=2\n",&idx,&v)&&idx==0&&v==2);assert(parse_mobile_option("visual_preset= 1\r\n",&idx,&v)&&idx==1&&v==1);assert(parse_mobile_option("visual_preset=3", &idx,&v)&&idx==1&&v==3);assert(parse_mobile_option("color_grade=1",&idx,&v)&&idx==2&&v==1);
 assert(parse_mobile_option("color_grade=2",&idx,&v)&&idx==2&&v==2&&s_graphics_rows[12].num_opts==4);
 assert(parse_mobile_option("color_grade=3",&idx,&v)&&idx==2&&v==3);
 s_graphics_rows[10].cur=2;s_graphics_rows[11].cur=0;s_graphics_rows[12].cur=1;assert(save_settings());
 assert(options_startup_mobile_value("mobile_resolution")==2&&options_startup_mobile_value("visual_preset")==0&&options_startup_mobile_value("color_grade")==1);assert(options_get_color_grade()==1);
 reset_defaults();load_settings();assert(s_graphics_rows[10].cur==2&&s_graphics_rows[11].cur==0&&s_graphics_rows[12].cur==1);
 FILE*f=fopen(USM_DIR "settings.ini","a");assert(f);fputs("\nvisual_preset=2\nvisual_preset=9\nmobile_resolution=1junk\ncolor_grade=4\n",f);assert(!fclose(f));
 reset_defaults();load_settings();assert(s_graphics_rows[10].cur==2&&s_graphics_rows[11].cur==2&&s_graphics_rows[12].cur==1);
 assert(options_startup_mobile_value("visual_preset")==2);
 assert(s_graphics_rows[11].num_opts==4);
 s_graphics_rows[11].cur=3;assert(save_settings());
 reset_defaults();load_settings();assert(s_graphics_rows[11].cur==3);
 assert(options_startup_mobile_value("visual_preset")==3);
 assert(!parse_mobile_option("visual_preset=4",&idx,&v));

 FILE *old=fopen(USM_DIR "settings.ini","a");assert(old);fputs("\nfps_cap=2\nframe_gen=1\n",old);assert(!fclose(old));
 reset_defaults();load_settings();assert(s_perf_rows[0].cur==1&&s_perf_rows[1].cur==0);
 s_perf_rows[0].cur=2;assert(save_settings());reset_defaults();load_settings();assert(s_perf_rows[0].cur==2);
 s_perf_rows[0].cur=3;assert(save_settings());reset_defaults();load_settings();assert(s_perf_rows[0].cur==3);
 reset_defaults();assert(save_settings());assert(options_startup_mobile_value("visual_preset")==1&&options_startup_mobile_value("color_grade")==0);assert(options_get_color_grade()==1); /* explicitly saved/restart */
 printf("Appended rows, defaults, %u malformed lines rejected, settings atomic roundtrip, last valid duplicate, reset, cached saved grade PASS\n",n);return 0;
}
'''
 src=p/'gfx.c';src.write_text(code);exe=p/'gfx';subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-pthread','-I',str(Path(__file__).resolve().parents[1]/'port-runtime/integration'),str(src),'-lm','-o',str(exe)],check=True);subprocess.run([str(exe)],check=True,timeout=10)
