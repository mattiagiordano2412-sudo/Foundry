#!/usr/bin/env python3
"""Integrate signed exact new claims into native Win32 path resolution; never enumerate overlay."""
from pathlib import Path
import sys
a,b=map(Path,sys.argv[1:]);s=a.read_text()
def replace(old,new):
 global s
 if s.count(old)!=1:raise ValueError('expected anchor: '+old[:100])
 s=s.replace(old,new)
if a.name=='util.c':
 replace('void map_path(const char* game, char* out, unsigned n) {','#include "content_overlay.h"\n#include "external_catalog.h"\nvoid map_path(const char* game, char* out, unsigned n) {')
 replace('resolve_romfs_case(out);\n        struct stat st;\n        if (stat(out, &st) != 0)', 'resolve_romfs_case(out);\n        /* Signed custom tombstone may deliberately return ENOENT; never fall back to save storage. */\n        if(usm_resource_claimed(out))return;\n        struct stat st;\n        if (stat(out, &st) != 0)')
elif a.name=='shims_kernel32.c':
 replace('/* Mod Manager models: the launcher\'s patched copy of a pack is read instead of the game\'s file */','/* Mod Manager models: the launcher\'s patched copy of a pack is read instead of the game\'s file */')
 # Declaration at file scope, not within the CreateFile function.
 s='#include "content_overlay.h"\n#include "external_catalog.h"\n'+s
 replace('if (!(access & 0x40000000u) && len > 7 && len < 128 && !strcasecmp(base + len - 7, ".PCPACK")) {','if (!usm_resource_claimed(p) && !(access & 0x40000000u) && len > 7 && len < 128 && !strcasecmp(base + len - 7, ".PCPACK")) {')
 # Exact FindFirstFile on a signed entry may expose one metadata result (not directory enumeration).
 replace('static int find_next(Find* f, uint32_t out) {\n    struct dirent* e;','static int find_next(Find* f, uint32_t out) {\n    if(!f->d)return 0; /* exact signed claim handle is exhausted */\n    struct dirent* e;')
 replace("map_path(pattern, p, sizeof p);\n    char* slash = strrchr(p, '/');",'''map_path(pattern, p, sizeof p);
    if(usm_resource_claimed(p)){
        struct stat st;if(stat(p,&st)){set_error(c,2);c->eax=INVALID_HANDLE;return;}
        Find*f=guest_alloc(sizeof(Find));if(!f){set_error(c,8);c->eax=INVALID_HANDLE;return;}
        memset(f,0,sizeof *f);
        memset(H(out),0,320);ST32(out,0x80);
        uint64_t ft=(uint64_t)st.st_mtime*10000000ull+116444736000000000ull;
        for(int i=0;i<3;i++){ST32(out+4+8*i,(uint32_t)ft);ST32(out+8+8*i,(uint32_t)(ft>>32));}
        ST32(out+32,(uint32_t)st.st_size);
        const char*leaf=strrchr(p,'/');strncpy((char*)H(out+44),leaf?leaf+1:p,259);
        uint32_t h=h_new(H_FIND);if(!h){free(f);set_error(c,8);c->eax=INVALID_HANDLE;return;}
        h_get(h)->fd=(int)G(f);c->eax=h;set_error(c,0);return;
    }
    char* slash = strrchr(p, '/');''')
 replace('Find*f=H((uint32_t)o->fd);closedir(f->d);free(f);','Find*f=H((uint32_t)o->fd);if(f->d)closedir(f->d);free(f);')

else:raise ValueError('input basename must util.c or shims_kernel32.c')
b.write_text(s)
