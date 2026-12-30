#!/usr/bin/env python3
"""Patch exact platform wrapper source; no native game binaries/data are modified."""
from pathlib import Path
import sys
args=sys.argv[1:];prestart="--prestart" in args
if prestart:args.remove("--prestart")
a,b=map(Path,args);s=a.read_text()
def replace(old,new):
 global s
 if s.count(old)!=1: raise ValueError('expected exactly one platform anchor: '+old[:100])
 s=s.replace(old,new)
replace('static const char* map_dev(', '#include "update_store.h"\n#include "content_overlay.h"\n#include "external_catalog.h"\n#include <errno.h>\nstatic const char* map_dev(')
old='FILE* usm_fopen(const char* p, const char* m) { char b[1024]; return fopen(map_dev(p, b, sizeof b), m); }'
replace(old,'''FILE* usm_fopen(const char* p, const char* m) {
    char b[1024]; int flags=m&&m[0]=='r'&&!strchr(m,'+')?O_RDONLY:O_RDWR;
    int fd=usm_resource_open(p,flags);
    if(fd>=0){FILE*f=fdopen(fd,m);if(!f)close(fd);return f;}
    if(fd==-1)return NULL;
    return fopen(map_dev(p,b,sizeof b),m);
}''')
replace('int usm_stat(const char* p, struct stat* s) { char b[1024]; return stat(map_dev(p, b, sizeof b), s); }','''int usm_stat(const char* p, struct stat* s) {
    char b[1024];int fd=usm_resource_probe(p,O_RDONLY);
    if(fd>=0){int rc=fstat(fd,s);close(fd);return rc;}
    if(fd==-1)return -1;return stat(map_dev(p,b,sizeof b),s);
}''')
replace('int usm_access(const char* p, int m) { char b[1024]; return access(map_dev(p, b, sizeof b), m); }','''int usm_access(const char* p,int m){
    char b[1024];int fd=usm_resource_probe(p,O_RDONLY);
    if(fd>=0){close(fd);if(m&(W_OK|X_OK)){errno=EACCES;return -1;}return 0;}
    if(fd==-1)return -1;return access(map_dev(p,b,sizeof b),m);
}''')
replace('return open(map_dev(p, b, sizeof b), flags, mode);','int fd=usm_resource_open(p,flags);\n    if(fd!=-2)return fd;\n    return open(map_dev(p, b, sizeof b), flags, mode);')
# Mutators must neither stage nor change the matching base asset when overlay is present.
for api,call in (("mkdir","mkdir(map_dev(p, b, sizeof b), m)"),("remove","remove(map_dev(p, b, sizeof b))"),("unlink","unlink(map_dev(p, b, sizeof b))")):
 replace("return "+call+";", "if(usm_resource_open(p,O_WRONLY)!=-2){errno=EROFS;return -1;}return "+call+";")
replace("return rename(map_dev(a, b1, sizeof b1), map_dev(c, b2, sizeof b2));","if(usm_resource_open(a,O_WRONLY)!=-2||usm_resource_open(c,O_WRONLY)!=-2){errno=EROFS;return -1;}return rename(map_dev(a, b1, sizeof b1), map_dev(c, b2, sizeof b2));")
# Initialization at existing save root creation (before engine threads); callers handle false on next patch boot.
old='mkdirs(g_save_dir);'
if not prestart:replace(old,'''mkdirs(g_save_dir);
    const USMUpdateView *content_view=usm_update_selected();
    char stage_root[1024];int stage_len=snprintf(stage_root,sizeof stage_root,"%s/ResourceStage",g_save_dir);
    if(stage_len<0||(size_t)stage_len>=sizeof stage_root||(content_view&&!usm_content_prepare(&content_view->content,g_game_dir,stage_root))){
        fprintf(stderr,"[USM] signed content base/stage mismatch; refusing candidate\\n");
        abort();
    }''')
b.write_text(s)
