"""Keep every GL operation on its EGL owner thread; fail closed on invalid programs."""

def transform(s):
 def rep(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
 rep('    gl_warm_step(2500);\n','')
 rep('    egl_sync_window(0);\n    if (g_fb) glBindFramebuffer(GL_FRAMEBUFFER, g_fb = 0);','    egl_sync_window(0);\n    extern void gl_warm_step(int budget_us);\n    if(s_context!=EGL_NO_CONTEXT && s_surface!=EGL_NO_SURFACE) gl_warm_step(2500);\n    if (g_fb) glBindFramebuffer(GL_FRAMEBUFFER, g_fb = 0);')
 rep('    static int cursor, done, linked, failed;','    static int done, linked, failed;\n    int cursor=0;')
 rep('''        if (!v || !f) {
            free(vs), free(ps);  /* the empty program leaks: only when a shader fails, which is logged */
            return NULL;
        }''','''        if (!v || !f || !pr) {
            if(v) glDeleteShader(v); if(f) glDeleteShader(f); if(pr) glDeleteProgram(pr);
            free(vs);free(ps);return NULL;
        }''')
 rep('''            vlog("gl: program link failed: %s\\n", log);
        }
        cache_save(pr, bin);''','''            vlog("gl: program link failed: %s\\n", log);
            glDeleteShader(v);glDeleteShader(f);glDeleteProgram(pr);
            free(vs);free(ps);return NULL;
        }
        glDetachShader(pr,v);glDetachShader(pr,f);glDeleteShader(v);glDeleteShader(f);
        cache_save(pr, bin);''')
 rep('static Prog g_progs[1024];','''static Prog g_progs[1024];
typedef struct ProgOverflow{Prog p;struct ProgOverflow* next;} ProgOverflow;
static ProgOverflow* prog_overflow[256];''')
 rep('    if (p->used) return p->prog ? p : NULL;', '''    if(p->used&&memcmp(&p->k,k,len)) {
        ProgOverflow** bucket=&prog_overflow[h&255];ProgOverflow* n=*bucket;
        while(n&&memcmp(&n->p.k,k,len))n=n->next;
        if(!n){n=calloc(1,sizeof *n);if(!n){vlog("gl: shader table overflow allocation failed\\n");return NULL;}
            n->next=*bucket;*bucket=n;static int notified;if(!notified++){vlog("gl: shader table expanded beyond 1024 entries\\n");}}
        p=&n->p;
    }
    if (p->used) return p->prog ? p : NULL;''')
 rep('    int cap = 0;\n    for (struct dirent* e;','    int cap = 0;size_t total=0;\n    for (struct dirent* e;')
 rep('        void* d = n > 0 ? malloc(n) : NULL;','        void* d=n>8&&n<=8*1024*1024&&total+(size_t)n<=64u*1024u*1024u?malloc((size_t)n):NULL;')
 rep('''            if (g_ncache == cap) g_cache = realloc(g_cache, (cap = cap ? 2 * cap : 256) * sizeof *g_cache);
            CacheEnt* c = &g_cache[g_ncache++];''','''            if(g_ncache==cap){int next=cap?2*cap:256;CacheEnt* grown=realloc(g_cache,(size_t)next*sizeof *g_cache);if(!grown){free(d);fclose(f);break;}g_cache=grown;cap=next;}
            total+=(size_t)n;CacheEnt* c = &g_cache[g_ncache++];''')
 rep('    if (n <= 0) return;\n    void* d = malloc(n + 64);','    if(n<=0||n>8*1024*1024)return;\n    void*d=malloc((size_t)n+64);if(!d)return;')
 rep('''        FILE* f = fopen(path, "wb");
        uint32_t fm = (uint32_t)fmt;
        if (f) fwrite(&fm, 4, 1, f), fwrite(d, 1, w, f), fclose(f);''','''        char tmp[160];int n=snprintf(tmp,sizeof tmp,"%s.tmp",path);uint32_t fm=(uint32_t)fmt;
        if(n>0&&n<(int)sizeof tmp){FILE*f=fopen(tmp,"wb");if(f){int ok=fwrite(&fm,4,1,f)==1&&fwrite(d,1,w,f)==(size_t)w;ok=fflush(f)==0&&ok;ok=fclose(f)==0&&ok;if(!ok||rename(tmp,path)!=0)remove(tmp);}}''')
 rep('        if (rc != 0) vlog("gl: render thread not created (%d)\\n", rc);','        if(rc!=0){vlog("gl: render thread not created (%d)\\n",rc);fatal("Render thread could not start");}')
 rep('static void init_post_shaders(void) {\n    if (s_post_prog) return;','''static GLuint checked_quad_link(GLuint v,GLuint f){
    GLuint p=0;GLint ok=0;if(v&&f&&(p=glCreateProgram())){glAttachShader(p,v);glAttachShader(p,f);glLinkProgram(p);glGetProgramiv(p,GL_LINK_STATUS,&ok);}
    if(v)glDeleteShader(v);if(f)glDeleteShader(f);if(!ok){if(p){char log[512]={0};glGetProgramInfoLog(p,sizeof log,NULL,log);vlog("gl quad link error: %s\\n",log);glDeleteProgram(p);}return 0;}return p;
}
static void init_post_shaders(void) {
    static int attempted;if(attempted)return;attempted=1;''')
 for prog,v,f in [('s_post_prog','v1','f1'),('s_framegen_prog','v2','f2')]:
  rep(f'''    {prog} = glCreateProgram();
    glAttachShader({prog}, {v});
    glAttachShader({prog}, {f});
    glLinkProgram({prog});
    glDeleteShader({v});
    glDeleteShader({f});''',f'    {prog}=checked_quad_link({v},{f});')
 return s
