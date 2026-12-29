#include "session_paths.h"
#include "freeroam_session.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>
static void put(const char*p,const char*s){FILE*f=fopen(p,"wb");assert(f);fputs(s,f);fclose(f);}static void get(const char*p,const char*s){char b[128];FILE*f=fopen(p,"rb");assert(f);size_t n=fread(b,1,sizeof b-1,f);b[n]=0;fclose(f);assert(!strcmp(b,s));}
int main(int argc,char**argv){assert(argc==2);char dir[512],p[1024];snprintf(dir,sizeof dir,"%s/USM",argv[1]);assert(!mkdir(dir,0700));snprintf(p,sizeof p,"%s/settings.ini",dir);put(p,"user settings");snprintf(p,sizeof p,"%s/registry.txt",dir);put(p,"campaign registry");snprintf(p,sizeof p,"%s/Save0",dir);put(p,"campaign save");assert(usm_free_prepare_path(dir));const char*root=usm_free_prepared_path();assert(root&&strstr(root,"/USMFreeRoam/session-")&&!strstr(root,"/USM/session-"));snprintf(p,sizeof p,"%s/settings.ini",root);get(p,"user settings");snprintf(p,sizeof p,"%s/registry.txt",root);assert(access(p,F_OK));put(p,"free roam registry");snprintf(p,sizeof p,"%s/Save0",root);assert(access(p,F_OK));put(p,"free roam profile");snprintf(p,sizeof p,"%s/registry.txt",dir);get(p,"campaign registry");snprintf(p,sizeof p,"%s/Save0",dir);get(p,"campaign save");puts("Fresh sandbox sibling; prefs copied only; registry/profile not copied; writes preserve campaign bytes PASS");}
