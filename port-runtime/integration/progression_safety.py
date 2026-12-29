"""Source-only R6 progression fixes. Apply after adapt.py's existing transforms.
Exact anchors are intentionally fail-closed. No game asset, save bytes or proprietary code included.
"""
def once(s,a,b):
    n=s.count(a)
    assert n==1,(a[:120],n)
    return s.replace(a,b)

def kernel32(s):
    # Save handles close durably, reads do not force disk flush. Track access explicitly.
    s=once(s,'    int overlapped;        /* H_FILE opened with FILE_FLAG_OVERLAPPED */',
           '    int overlapped;        /* H_FILE opened with FILE_FLAG_OVERLAPPED */\n    int writable;          /* flush only guest-writable files before close */')
    s=once(s,'    h_get(h)->fd = fd;\n    h_get(h)->overlapped',
           '''    if (!h) {close(fd);set_error(c,8);c->eax=INVALID_HANDLE;return;}
    h_get(h)->fd = fd;
    h_get(h)->writable=(fl & O_ACCMODE)!=O_RDONLY;
    h_get(h)->overlapped''')
    # Directory entries can disappear between readdir and stat. Never use uninitialized stat.
    s=once(s,'            int isdir = !stat(full, &st) && S_ISDIR(st.st_mode);',
           '            if (stat(full,&st)) continue;\n            int isdir=S_ISDIR(st.st_mode);')
    s=once(s,'        if (f->d) closedir(f->d);\n        set_error(c, 2);',
           '        if (f->d) closedir(f->d);\n        free(f);\n        set_error(c, 2);')
    s=once(s,'    uint32_t h = h_new(H_FIND);\n    h_get(h)->fd = (int)G(f);',
           '    uint32_t h = h_new(H_FIND);\n    if(!h){closedir(f->d);free(f);set_error(c,8);c->eax=INVALID_HANDLE;return;}\n    h_get(h)->fd = (int)G(f);')
    s=once(s,'    if (o && o->kind == H_FIND) closedir(((Find*)H((uint32_t)o->fd))->d), o->kind = H_FREE;\n    c->eax = 1;',
           '    if(!o||o->kind!=H_FIND){set_error(c,6);c->eax=0;return;}\n    Find*f=H((uint32_t)o->fd);closedir(f->d);free(f);o->kind=H_FREE;\n    c->eax=1;')
    # The old IO worker could leave pending forever if creation failed; also publish completion before unlocking.
    s=once(s,'    int n = r->write_ ? (int)pwrite(r->fd, H(r->buf), r->n, at) : (int)pread(r->fd, H(r->buf), r->n, at);\n        pthread_mutex_unlock(&g_io_busy);\n        if (n < 0) n = 0;\n        ST32(r->ov + 4, (uint32_t)n);\n        __sync_synchronize();  /* GetOverlappedResult on another core: the data and count before the status */\n        ST32(r->ov, 0);  /* Internal: STATUS_SUCCESS */\n        if (r->fn) apc_push(r->to, (Apc){r->fn, 0, (uint32_t)n, r->ov});\n        free(r);',
           '''    ssize_t n;
        do { n=r->write_?pwrite(r->fd,H(r->buf),r->n,at):pread(r->fd,H(r->buf),r->n,at); } while(n<0&&errno==EINTR);
        uint32_t err=0,status=0;
        if(n<0){err=errno==ENOSPC?112u:(r->write_?29u:30u);status=errno==ENOSPC?0xc000007fu:0xc0000001u;vlog("async I/O error: request=%u errno=%d\\n",r->h,errno);n=0;}
        ST32(r->ov+4,(uint32_t)n);
        __sync_synchronize();
        ST32(r->ov,status);
        if(r->fn)apc_push(r->to,(Apc){r->fn,err,(uint32_t)n,r->ov});
        free(r);
        /* CloseHandle must not return before the completion has been published. */
        pthread_mutex_unlock(&g_io_busy);''')
    # Protect one-worker startup (old static int was raced by sound and world-stream requests).
    start=s.index('static void io_start(void) {');end=s.index('static void file_ex(',start)
    s=s[:start]+'''static int io_start(void) {
    static int started;
    pthread_mutex_lock(&g_io_m);
    if(!started){
        pthread_t io;pthread_attr_t at;
        if(!pthread_attr_init(&at)){
            /* Honour host minimum stack, and leave the default if the requested size is rejected. */
            pthread_attr_setstacksize(&at,0x10000);
            started=pthread_create(&io,&at,io_main,NULL)==0;
            pthread_attr_destroy(&at);
            if(started)pthread_detach(io);
        }
        if(!started)vlog("ReadFileEx: no I/O thread; request rejected\\n");
    }
    int ok=started;pthread_mutex_unlock(&g_io_m);return ok;
}
'''+s[end:]
    s=once(s,'    io_start();\n    IoReq* r = malloc(sizeof *r);\n    *r = (IoReq){NULL, apc_queue(), ARG(0), ARG(1), ARG(2), ARG(3), ARG(4), o->fd, write_};',
           '''    if(!ARG(3)){set_error(c,87);c->eax=0;return;}
    if(!io_start()){set_error(c,8);c->eax=0;return;}
    IoReq* r=malloc(sizeof *r);
    if(!r){set_error(c,8);c->eax=0;return;}
    *r=(IoReq){NULL,apc_queue(),ARG(0),ARG(1),ARG(2),ARG(3),ARG(4),o->fd,write_};''')
    s=once(s,'    IoReq* r = malloc(sizeof *r);\n    *r = (IoReq){NULL, apc_queue(), ARG(0), ARG(1), ARG(2), ov, 0, o->fd, 0};\n    ST32(ov, 0x103), ST32(ov + 4, 0);  /* STATUS_PENDING */\n    io_start();',
           '''    if(!io_start()){set_error(c,8);c->eax=0;return;}
    IoReq* r=malloc(sizeof *r);
    if(!r){set_error(c,8);c->eax=0;return;}
    *r=(IoReq){NULL,apc_queue(),ARG(0),ARG(1),ARG(2),ov,0,o->fd,0};
    ST32(ov,0x103),ST32(ov+4,0);''')
    s=once(s,'    if (LD32(ov) == 0xc0000120u) { set_error(c, 995); c->eax = 0; return; }  /* cancelled */\n    ST32(ARG(2), LD32(ov + 4));',
           '''    uint32_t status=LD32(ov);
    if(ARG(2)) ST32(ARG(2),LD32(ov+4));
    if(status){set_error(c,status==0xc0000120u?995u:status==0xc000007fu?112u:31u);c->eax=0;return;}''')
    # Set explicit, observable failure for true synchronous reads instead of pretending EOF/success.
    s=once(s,'    if (n < 0) n = 0;\n    if (ARG(3)) ST32(ARG(3), (uint32_t)n);\n    if (ov) {\n        ST32(ov, 0), ST32(ov + 4, (uint32_t)n);',
           '''    int failed=n<0;
    if(failed)n=0;
    if (ARG(3)) ST32(ARG(3), (uint32_t)n);
    if (ov) {
        ST32(ov,failed?0xc0000001u:0),ST32(ov+4,(uint32_t)n);''')
    s=once(s,'        if (o->overlapped) { set_error(c, 997); c->eax = 0; return; }\n    }\n    c->eax = 1;\n}\nstatic void GetOverlappedResult_',
           '''        if (o->overlapped) { set_error(c, 997); c->eax = 0; return; }
    }
    if(failed){set_error(c,30);c->eax=0;return;}
    c->eax=1;
}
static void GetOverlappedResult_''')
    # Durable close for writes. Preserve original close result semantics on reads; report disk failure.
    s=once(s,'        pthread_mutex_lock(&g_io_busy), close(o->fd), pthread_mutex_unlock(&g_io_busy);\n        fsdevCommitDevice("save");',
           '''        pthread_mutex_lock(&g_io_busy);
        int ok=1;
        if(o->writable){int rc;do{rc=fsync(o->fd);}while(rc<0&&errno==EINTR);if(rc<0){ok=0;vlog("save: file sync failed errno=%d\\n",errno);}}
        if(close(o->fd)<0)ok=0;
        pthread_mutex_unlock(&g_io_busy);
        if(!ok){o->kind=H_FREE;set_error(c,29);c->eax=0;return;}
        fsdevCommitDevice("save");''')
    return s

_ATOMIC_HELPER='''/* Keep the last complete options file across termination or disk-full errors.
   Same-directory rename is atomic. Never remove the old file first. */
static int config_commit(FILE*f,const char*tmp,const char*dst){
    int ok=!ferror(f);
    if(fflush(f)!=0)ok=0;
    if(ok){int rc;do{rc=fsync(fileno(f));}while(rc<0&&errno==EINTR);if(rc<0)ok=0;}
    if(fclose(f)!=0)ok=0;
    if(ok&&rename(tmp,dst)==0)return 1;
    remove(tmp);return 0;
}
'''

def misc(s):
    s=once(s,'static void reg_save(void) {\n    FILE* f = fopen(REG_FILE, "w");\n    if (!f) return;\n    g_reg_dirty = 0;',
           _ATOMIC_HELPER+'''static void reg_save(void) {
    FILE* f=fopen(REG_FILE ".tmp","w");
    if(!f){vlog("registry: cannot create temporary save\\n");g_reg_dirty=1;return;}''')
    s=once(s,'    fclose(f);\n    fsdevCommitDevice("save");\n}\n/* the full path',
           '''    if(!config_commit(f,REG_FILE ".tmp",REG_FILE)){vlog("registry: save failed; prior file kept\\n");g_reg_dirty=1;return;}
    g_reg_dirty=0;
    fsdevCommitDevice("save");
}
/* the full path''')
    # Ensure dirty read is inside its own mutex, including quit/background flush.
    s=once(s,'    if (!g_reg_dirty) return;\n    pthread_mutex_lock(&g_reg_m);\n    reg_save();',
           '    pthread_mutex_lock(&g_reg_m);\n    if(g_reg_dirty)reg_save();')
    # RegCloseKey modifies a table used under g_reg_m by all others.
    s=once(s,'    if (ARG(0) - 0x1000u < 64) g_keys[ARG(0) - 0x1000u][0] = 0;\n    c->eax = 0;',
           '    pthread_mutex_lock(&g_reg_m);\n    if(ARG(0)-0x1000u<64)g_keys[ARG(0)-0x1000u][0]=0;\n    pthread_mutex_unlock(&g_reg_m);\n    c->eax=0;')
    return s

def options(s):
    s=once(s,'static void save_settings(void) {',_ATOMIC_HELPER+'static int save_settings(void) {')
    s=once(s,'    FILE* f = fopen(USM_DIR "settings.ini", "w");\n    if (!f) return;',
           '    FILE* f=fopen(USM_DIR "settings.ini.tmp","w");\n    if(!f){vlog("options: temporary save failed\\n");return 0;}')
    s=once(s,'    fclose(f);\n    fsdevCommitDevice("save");\n    vlog("options: settings saved to " USM_DIR "settings.ini\\n");',
           '''    if(!config_commit(f,USM_DIR "settings.ini.tmp",USM_DIR "settings.ini")){vlog("options: save failed; prior file kept\\n");return 0;}
    fsdevCommitDevice("save");
    vlog("options: settings saved to " USM_DIR "settings.ini\\n");return 1;''')
    old='            save_settings();\n            s_status_msg = '
    i=s.index(old);j=s.index(';',i+len(old));s=s[:i]+'            s_status_msg=save_settings()?"Settings saved":"Save failed; previous settings kept"'+s[j:]
    s=once(s,'            options_menu_cleanup();\n            svcExitProcess();',
           '            extern void reg_flush(void);reg_flush();\n            options_menu_cleanup();\n            svcExitProcess();')
    return s

def movie(s):
    # Native compact opener already checks pthread_create; older full-size Bink fallback did not.
    # If its worker never starts, the guest waits indefinitely in BinkWait. Clean setup and return open failure.
    return once(s,'    pthread_create(&g_mthread, &at, movie_main, NULL);\n    g_athread_on = g_ac && pthread_create(&g_athread, &at, audio_main, NULL) == 0;',
                '''    if(pthread_create(&g_mthread,&at,movie_main,NULL)!=0){
        pthread_attr_destroy(&at);g_mrun=0;g_mdone=1;
        pthread_mutex_destroy(&g_mlock);
        avcodec_free_context(&g_vc);avcodec_free_context(&g_ac);av_frame_free(&g_fr);
        for(int i=0;i<3;i++){free(g_ring[i]);g_ring[i]=NULL;}
        free(g_index);g_index=NULL;free(g_pkt);g_pkt=NULL;fclose(g_f);g_f=NULL;
        vlog("movie: cannot start decoder thread\\n");return 0;
    }
    g_athread_on = g_ac && pthread_create(&g_athread, &at, audio_main, NULL) == 0;''')
