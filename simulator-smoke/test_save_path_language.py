"""Compile actual path and language helper code against disposable fixtures."""
from pathlib import Path
import tempfile,subprocess,os
root=Path(__file__).parent
if os.environ.get('USM_GENERATED_RUNTIME'):
    base=Path(os.environ['USM_GENERATED_RUNTIME']);p=(base/'util.c').read_text();m=(base/'shims_misc.c').read_text()
else:
    import save_path_language as l
    p=l.paths((root/'upstream/util.c').read_text());m=l.language((root/'upstream/shims_misc.c').read_text())
case=p[p.index('#define CASE_CACHE_SIZE'):p.index('char* gstrdup')]
paths=p[p.index('char g_lang_letter'):p.index('/* pread/pwrite:')]
lang=m[m.index('    /* The owner\'s installed text'):m.index('    /* <save>/resolution.txt')]
with tempfile.TemporaryDirectory(prefix='usm-savecase-build-') as td:
 p=Path(td);code=r'''
#ifdef __APPLE__
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <dirent.h>
#include <unistd.h>
#include <ctype.h>
#include <sys/stat.h>
#include <stdarg.h>
#include <pthread.h>
#define BASE "%s"
char real_path[1024];
static const char* mapped(const char*p){const char*rel=NULL;const char*sub=NULL;
 if(!strncmp(p,"save:/",6)){rel="save";sub=p+6;}else if(!strncmp(p,"romfs:/",7)){rel="game";sub=p+7;}else return p;
 snprintf(real_path,sizeof real_path,BASE "/%%s/%%s",rel,sub);return real_path;}
static int mock_stat(const char*p,struct stat*s){return stat(mapped(p),s);}
static DIR*mock_opendir(const char*p){return opendir(mapped(p));}
static FILE*mock_fopen(const char*p,const char*m){return fopen(mapped(p),m);}
#define stat(p,s) mock_stat((p),(s))
#define opendir mock_opendir
#define fopen mock_fopen
#define USM_DIR "save:/"
static void vlog(const char*f,...){(void)f;}
'''%td+case+paths+r'''
struct RegVal_{uint32_t type,size;unsigned char data[260];char path[200];};typedef struct RegVal_ RegVal;
static RegVal g_reg[256];static int g_nreg;static int g_reg_dirty;
static RegVal* reg_find(const char*p){for(int i=0;i<g_nreg;i++)if(!strcmp(g_reg[i].path,p))return &g_reg[i];return NULL;}
static void language_load(void){
'''+lang+r'''
}
#undef stat
#undef opendir
#undef fopen
static void file(const char*path,const char*bytes){FILE*f=fopen(path,"wb");assert(f);fputs(bytes,f);fclose(f);}
static void path(const char*in,const char*want){char b[512];map_path(in,b,sizeof b);if(strcmp(b,want)){fprintf(stderr,"got %s expected %s\n",b,want);abort();}}
int main(void){
 const char *legacy=BASE "/save/Save0";assert(!mkdir(BASE "/save",0700));assert(!mkdir(BASE "/game",0700));assert(!mkdir(BASE "/game/Data",0700));assert(!mkdir(BASE "/save/Activision",0700));assert(!mkdir(BASE "/save/Activision/Ultimate Spider-Man",0700));assert(!mkdir(BASE "/save/Activision/Ultimate Spider-Man/Save",0700));
 file(legacy,"old");file(BASE "/save/Activision/Ultimate Spider-Man/Save/Save1","one");
 path("C:\\USM\\SAVE\\activision\\ULTIMATE SPIDER-MAN\\save\\save1","save:/Activision/Ultimate Spider-Man/Save/Save1");
 path("C:\\USM\\SAVE\\activision\\ULTIMATE SPIDER-MAN\\save\\Save2","save:/Activision/Ultimate Spider-Man/Save/Save2");
 path("save:/activision/ultimate spider-man/save/save1","save:/Activision/Ultimate Spider-Man/Save/Save1");
 path("C:\\USM\\SAVE\\Activision\\Ultimate Spider-Man\\Save\\save0","save:/Save0");
 path("C:\\USM\\SAVE\\activision\\ULTIMATE SPIDER-MAN\\save\\Save*","save:/Activision/Ultimate Spider-Man/Save/Save*");
 file(BASE "/save/Activision/Ultimate Spider-Man/Save/SaveX","x");file(BASE "/save/Activision/Ultimate Spider-Man/Save/SAVEX","X");
 /* On case-insensitive volumes these are one file, not two ambiguous names. */
 struct stat physical;
 if(stat(BASE "/save/Activision/Ultimate Spider-Man/Save/savex",&physical)==0){
   char b[512];map_path("save:/Activision/Ultimate Spider-Man/Save/savex",b,sizeof b);
   struct stat got;assert(!stat(mapped(b),&got)&&got.st_dev==physical.st_dev&&got.st_ino==physical.st_ino);
 }else path("save:/Activision/Ultimate Spider-Man/Save/savex","save:/Activision/Ultimate Spider-Man/Save/savex");
 path("Savefile.dat","romfs:/Savefile.dat");
 strcpy(g_reg[0].path,"HKCU\\Software\\Activision\\Ultimate Spider-Man\\Settings\\Language");g_nreg=1;g_reg[0].type=4;g_reg[0].size=4;g_reg[0].data[0]=4;language_load();assert(g_lang_letter=='e'&&g_reg_dirty&&g_reg[0].data[0]==0);
 file(BASE "/game/Data/usm_lti.usm","synthetic test marker (not a game file)");file(BASE "/save/language.txt","4\n");g_reg_dirty=0;language_load();assert(g_lang_letter=='i'&&g_reg[0].data[0]==4);
 file(BASE "/save/language.txt","99\n");language_load();assert(g_lang_letter=='e'&&g_reg[0].data[0]==0&&g_reg_dirty);
 puts("Save-case existing/new/wildcard/legacy/ambiguous path fixtures and installed-language fallback PASS");return 0;
}
''';src=p/'test.c';src.write_text(code);exe=p/'run'
 extra=[]
 if 'content_overlay.h' in paths:
    content=root.parent/'port-runtime/update-native'
    extra=['-I',str(content.resolve()),str((content/'content_overlay.c').resolve())]
    if 'usm_resource_claimed' in paths:
        extra += [str((content/(f+'.c')).resolve()) for f in ('resource_overlay','external_catalog','shard_store','shard_manifest','script_guard','script_record','wbk_validate')]

 subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-Wno-format-truncation','-pthread',str(src),*extra,'-o',str(exe)],check=True)
 subprocess.run([str(exe)],check=True,timeout=10)

