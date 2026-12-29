"""Optional save path continuity and missing-language safeguards. Separate from R6 core patch.
All reads remain within user's existing game and save trees. No data downloads."""
from progression_safety import once

_RESOLVE='''/* iOS save storage may be case-sensitive, Win32 save paths are not. Resolve
   an existing parent/slot component, preserve an unmatched suffix for new files.
   Never cache mutable save paths or pick between ambiguous existing spellings. */
static void resolve_save_case(char*path,unsigned cap){
    if(cap<=6||strncmp(path,"save:/",6))return;
    char resolved[512]="save:/";const char*cur=path+6;
    while(*cur=='/')cur++;
    while(*cur){
        const char*slash=strchr(cur,'/');size_t len=slash?(size_t)(slash-cur):strlen(cur);
        if(!len||len>=128)return;
        char seg[128],matched[128];memcpy(seg,cur,len);seg[len]=0;
        if(!strcmp(seg,".")||!strcmp(seg,".."))return;
        int found=0,ambiguous=0;
        if(!strchr(seg,'*')&&!strchr(seg,'?')){
            DIR*d=opendir(resolved);
            if(d){struct dirent*e;while((e=readdir(d))){
                if(strcmp(e->d_name,seg)==0){snprintf(matched,sizeof matched,"%s",seg);found=1;ambiguous=0;break;}
                if(!strcasecmp(e->d_name,seg)){if(found)ambiguous=1;else{snprintf(matched,sizeof matched,"%s",e->d_name);found=1;}}
            }closedir(d);}
        }
        if(ambiguous)return;
        size_t used=strlen(resolved);
        if(used&&resolved[used-1]!='/'){if(used+1>=sizeof resolved)return;resolved[used++]='/';resolved[used]=0;}
        if(!found){size_t rem=strlen(cur);if(used+rem>=sizeof resolved)return;memcpy(resolved+used,cur,rem+1);break;}
        size_t add=strlen(matched);if(used+add>=sizeof resolved)return;memcpy(resolved+used,matched,add+1);
        cur+=len;while(*cur=='/')cur++;
    }
    if(strlen(resolved)<cap)strcpy(path,resolved);
}
'''

def paths(s):
    s=once(s,'void map_path(const char* game, char* out, unsigned n) {',_RESOLVE+'\nvoid map_path(const char* game, char* out, unsigned n) {')
    s=once(s,'        if (!strncmp(out, "romfs:/", 7)) resolve_romfs_case(out);\n        return;',
           '        if (!strncmp(out,"romfs:/",7))resolve_romfs_case(out);else resolve_save_case(out,n);\n        return;')
    s=once(s,'    } else if (!strncasecmp(s, "save", 4)) {','    } else if (!strcasecmp(s,"save")||!strncasecmp(s,"save/",5)) {')
    s=once(s,'            snprintf(cand, sizeof cand, "save:/%s", sub);\n            struct stat st;',
           '            snprintf(cand,sizeof cand,"save:/%s",sub);resolve_save_case(cand,sizeof cand);\n            struct stat st;')
    s=once(s,'                snprintf(flat, sizeof flat, "save:/%s", fname);\n                if (stat(flat, &st) == 0)',
           '                snprintf(flat,sizeof flat,"save:/%s",fname);resolve_save_case(flat,sizeof flat);\n                if (stat(flat, &st) == 0)')
    s=once(s,'    } else if (!strncmp(out, "save:/", 6)) {\n        struct stat st;',
           '    } else if(!strncmp(out,"save:/",6)){\n        resolve_save_case(out,n);\n        struct stat st;')
    return s

def language(s):
    i=s.index('    /* <save>/language.txt');j=s.index('    /* <save>/resolution.txt',i)
    return s[:i]+'''    /* The owner's installed text decides which language can safely boot. The
       registry can outlive an old language pack or a previous launcher choice. */
    {
        static const char* path="HKCU\\\\Software\\\\Activision\\\\Ultimate Spider-Man\\\\Settings\\\\Language";
        RegVal*v=reg_find(path);int n=0,requested=0;
        if(v&&v->type==4&&v->size==4){uint32_t val;memcpy(&val,v->data,4);if(val<=4)n=(int)val;requested=(int)val;}
        FILE*lf=fopen(USM_DIR "language.txt","r");if(lf){int val;if(fscanf(lf,"%d",&val)==1){requested=val;n=val>=0&&val<=4?val:0;}fclose(lf);}
        if(n){char raw[96],file[96];snprintf(raw,sizeof raw,"Data/usm_lt%c.usm","efgsi"[n]);map_path(raw,file,sizeof file);
            FILE*check=fopen(file,"rb");if(!check){vlog("language: missing installed text; using English\\n");n=0;}else fclose(check);}
        extern char g_lang_letter;g_lang_letter="efgsi"[n];
        if(!v&&g_nreg<256){v=&g_reg[g_nreg++];strcpy(v->path,path);}
        if(v){v->type=4;v->size=4;memset(v->data,0,4);v->data[0]=(uint8_t)n;if(requested!=n)g_reg_dirty=1;}
    }
''' +s[j:]
