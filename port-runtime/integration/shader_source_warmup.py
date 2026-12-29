"""Private observed GLSL-pair prelink; no transported driver binaries or speculative rendering."""
CODE=r'''
#define SOURCE_WARM_LIMIT 64u
#define SOURCE_WARM_MAX 32768u
#define SOURCE_WARM_TOTAL 524288u
typedef struct {char *vs,*ps;char path[128];GLuint pr;int tried;} WarmSource;
static WarmSource warm_src[SOURCE_WARM_LIMIT];
static int warm_n=-1;
static uint64_t warm_next;
static EGLContext warm_context=EGL_NO_CONTEXT;
static int warm_u32(FILE*f,uint32_t*out){unsigned char b[4];if(fread(b,1,4,f)!=4)return 0;*out=(uint32_t)b[0]|((uint32_t)b[1]<<8)|((uint32_t)b[2]<<16)|((uint32_t)b[3]<<24);return 1;}
static char*warm_read(FILE*f,uint32_t n){if(!n||n>SOURCE_WARM_MAX)return NULL;char*s=malloc((size_t)n+1);if(!s)return NULL;if(fread(s,1,n,f)!=n||memchr(s,0,n)||n<15||memcmp(s,"#version 300 es",15)){free(s);return NULL;}s[n]=0;return s;}
static void warm_source_load(void){
 if(warm_n>=0)return;warm_n=0;if(!warm_on())return;
 FILE*f=fopen("romfs:/shaderwarmup.bin","rb");if(!f)return;
 char magic[8];uint32_t n,total=0;int good=fread(magic,1,8,f)==8&&!memcmp(magic,"USMWARM1",8)&&warm_u32(f,&n)&&n>0&&n<=SOURCE_WARM_LIMIT;
 if(good)for(uint32_t i=0;i<n;i++){
   uint32_t v,p;WarmSource*w=&warm_src[i];
   if(!warm_u32(f,&v)||!warm_u32(f,&p)||!v||!p||v>SOURCE_WARM_MAX||p>SOURCE_WARM_MAX||v+p>SOURCE_WARM_TOTAL-total){good=0;break;}total+=v+p;
   w->vs=warm_read(f,v);w->ps=w->vs?warm_read(f,p):NULL;
   if(!w->vs||!w->ps){good=0;break;}cache_path(w->path,w->vs,w->ps);warm_n++;
 }
 if(good&&(fgetc(f)!=EOF||ferror(f)))good=0;fclose(f);
 if(!good){for(unsigned i=0;i<SOURCE_WARM_LIMIT;i++){free(warm_src[i].vs);free(warm_src[i].ps);memset(&warm_src[i],0,sizeof warm_src[i]);}warm_n=0;vlog("gl: invalid source warm-up pack ignored\n");}
 else vlog("gl: source warm-up %d exact pairs loaded\n",warm_n);
}
static void warm_source_context(void){
 if(warm_context==s_context)return;
 /* Objects from a different/destroyed context cannot be consumed here. */
 warm_context=s_context;warm_next=0;
 for(int i=0;i<warm_n;i++){warm_src[i].pr=0;warm_src[i].tried=0;}
}
static GLuint link_sources(const char*vs,const char*ps){
 if(!vs||!ps)return 0;
 GLuint pr=glCreateProgram();GLuint v=compile(GL_VERTEX_SHADER,vs),f=compile(GL_FRAGMENT_SHADER,ps);
 if(!v||!f||!pr){if(v)glDeleteShader(v);if(f)glDeleteShader(f);if(pr)glDeleteProgram(pr);return 0;}
 glAttachShader(pr,v);glAttachShader(pr,f);for(int i=0;i<16;i++){char n[8];snprintf(n,sizeof n,"i%d",i);glBindAttribLocation(pr,i,n);}glLinkProgram(pr);
 int ok=link_ok(pr);if(!ok){char log[1024]="";glGetProgramInfoLog(pr,sizeof log,NULL,log);vlog("gl: program link failed: %s\n",log);}
 glDetachShader(pr,v);glDetachShader(pr,f);glDeleteShader(v);glDeleteShader(f);
 if(!ok){glDeleteProgram(pr);return 0;}return pr;
}
static GLuint warm_source_take(const char*vs,const char*ps,const char*path){
 if(!vs||!ps||!*path||!warm_on())return 0;warm_source_load();warm_source_context();
 for(int i=0;i<warm_n;i++){WarmSource*w=&warm_src[i];if(!strcmp(path,w->path)&&!strcmp(vs,w->vs)&&!strcmp(ps,w->ps)){GLuint pr=w->pr;w->pr=0;w->tried=1;return pr;}}
 return 0;
}
void gl_source_warm_step(int budget_us){
 if(!warm_on()||usm_pad_context_mode()==USM_TOUCH_WORLD||now_us()<warm_next)return;
 warm_source_load();warm_source_context();if(g_ncache<0)cache_preload();
 for(int i=0;i<warm_n;i++){WarmSource*w=&warm_src[i];if(w->tried)continue;w->tried=1;
   const char*name=strrchr(w->path,'/')+1;int cached=0;for(int j=0;j<g_ncache;j++)if(!strcmp(name,g_cache[j].name)&&(g_cache[j].d||g_cache[j].pr)){cached=1;break;}if(cached)continue;
   uint64_t t=now_us();w->pr=link_sources(w->vs,w->ps);uint64_t elapsed=now_us()-t;
   vlog("gl: source warm-up %s %s %.1f ms\n",name,w->pr?"linked":"deferred",elapsed/1000.0);
   warm_next=now_us()+(elapsed>100000?500000:elapsed>(uint64_t)budget_us?50000:0);return;
 }
}
'''
def transform(s):
 a='static Prog* program(const Key* k) {'
 assert s.count(a)==1
 s=s.replace(a,CODE+'\n'+a)
 start=s.index('    GLuint pr = cache_take(bin);')
 end=s.index('    free(vs), free(ps);',start)
 s=s[:start]+'''    GLuint pr=warm_source_take(vs,ps,bin);
    if(pr)cache_save(pr,bin);
    else {pr=cache_take(bin);if(!pr){pr=link_sources(vs,ps);if(!pr){free(vs);free(ps);return NULL;}cache_save(pr,bin);}}
'''+s[end:]
 a='    extern void gl_warm_step(int budget_us);\n    if(s_context!=EGL_NO_CONTEXT && s_surface!=EGL_NO_SURFACE) gl_warm_step(2500);'
 assert s.count(a)==1
 s=s.replace(a,'''    extern void gl_warm_step(int budget_us),gl_source_warm_step(int budget_us);
    if(s_context!=EGL_NO_CONTEXT && s_surface!=EGL_NO_SURFACE){gl_warm_step(2500);gl_source_warm_step(2500);}''')
 return s
