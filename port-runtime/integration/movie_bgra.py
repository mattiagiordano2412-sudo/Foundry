"""Optional lossless direct BGRA upload for *only* a Bink/compact-movie frame
that was just copied successfully to its exact D3D texture lock destination.
The movie decoder, guest texture bytes, render FIFO, timing, filtering and audio stay unchanged.
"""
def once(s,a,b):
 assert s.count(a)==1,(a,s.count(a));return s.replace(a,b)

def bink(s):
 old='static int g_open;'
 new='''static int g_open;
/* Single-use exact destination token: writer and recorder may be different threads.
   Width/height are <65536. Never infer a movie merely from a dynamic texture size. */
static _Atomic uint64_t g_movie_bgra_token;
int usm_movie_take_bgra_upload(uint32_t dest,uint32_t w,uint32_t h) {
    if(!dest||!w||!h||w>65535||h>65535)return 0;
    uint64_t expected=((uint64_t)dest<<32)|((uint64_t)w<<16)|h;
    return atomic_compare_exchange_strong(&g_movie_bgra_token,&expected,0);
}'''
 s=once(s,old,new)
 s=once(s,'    if (!g_open) return;\n    g_mrun = 0;','    if (!g_open) return;\n    atomic_store(&g_movie_bgra_token,0);\n    g_mrun = 0;')
 s=once(s,'static void copy_picture(uint32_t dest, uint32_t pitch, uint32_t height) {\n    pthread_mutex_lock(&g_mlock);','static void copy_picture(uint32_t dest, uint32_t pitch, uint32_t height) {\n    atomic_store(&g_movie_bgra_token,0);\n    pthread_mutex_lock(&g_mlock);')
 old='''        }
    }
    pthread_mutex_lock(&g_mlock);
    g_busy = -1;'''
 new='''        }
        /* Only tight, completely written BGRx planes: upload snapshots the exact same guest buffer. */
        if(dest && pitch==g_w*4 && g_w<=65535 && g_h<=65535)
            atomic_store(&g_movie_bgra_token,((uint64_t)dest<<32)|((uint64_t)g_w<<16)|g_h);
    }
    pthread_mutex_lock(&g_mlock);
    g_busy = -1;'''
 s=once(s,old,new)
 return s

HELPER=r'''/* The APPLE and EXT BGRA8888 extensions differ in valid internal format. Probe
   only an advertised format in the current GLES3 context and verify RGB order
   by exact readback on tiny temporary objects. A failed probe is a permanent
   fallback for this context. No guess, no frame-path texture formats changed. */
#ifndef GL_BGRA_EXT
#define GL_BGRA_EXT 0x80e1
#endif
#define USM_MOVIE_BGRA_LEVEL 0x80000000u
extern int usm_movie_take_bgra_upload(uint32_t dest,uint32_t w,uint32_t h);
static GLint g_movie_bgra_internal = -1;
static EGLContext g_movie_bgra_context=EGL_NO_CONTEXT;
static int usm_extension_token(const char* ext,const char* token) {
    if(!ext||!token||!*token)return 0;
    const size_t n=strlen(token);
    for(const char* p=ext;(p=strstr(p,token));p+=n)
        if((p==ext||p[-1]==' ')&&(p[n]=='\0'||p[n]==' '))return 1;
    return 0;
}
static int usm_movie_bgra_probe_format(GLint internal) {
    /* Preserve texture and both FBO bindings, pack/unpack buffer mappings and
       pixel alignments. The temporary readback uses 2x2 RGBA bytes only. */
    GLint texture=0,drawfb=0,readfb=0,packbuf=0,unpackbuf=0,pack=0,unpack=0;
    GLint pr=0,psr=0,psp=0,ur=0,usr=0,usp=0;
    glGetIntegerv(GL_TEXTURE_BINDING_2D,&texture);
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING,&drawfb);glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING,&readfb);
    glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING,&packbuf);glGetIntegerv(GL_PIXEL_UNPACK_BUFFER_BINDING,&unpackbuf);
    glGetIntegerv(GL_PACK_ALIGNMENT,&pack);glGetIntegerv(GL_UNPACK_ALIGNMENT,&unpack);
    glGetIntegerv(GL_PACK_ROW_LENGTH,&pr);glGetIntegerv(GL_PACK_SKIP_ROWS,&psr);glGetIntegerv(GL_PACK_SKIP_PIXELS,&psp);
    glGetIntegerv(GL_UNPACK_ROW_LENGTH,&ur);glGetIntegerv(GL_UNPACK_SKIP_ROWS,&usr);glGetIntegerv(GL_UNPACK_SKIP_PIXELS,&usp);
    /* This is the first flagged upload only. Do not use the fast route if the
       context already reported an error; return without touching its objects. */
    GLenum prior=glGetError();if(prior!=GL_NO_ERROR){vlog("movie BGRA probe: existing GL error 0x%x, retaining CPU path\n",prior);return 0;}
    const uint8_t input[16]={3,40,120,7, 99,23,11,190, 250,19,4,0, 6,8,90,255};
    const uint8_t expected[16]={120,40,3,7, 11,23,99,190, 4,19,250,0, 90,8,6,255};
    uint8_t readback[16]={0};GLuint tex=0,fb=0;int pass=0;
    glGenTextures(1,&tex);glBindTexture(GL_TEXTURE_2D,tex);
    glBindBuffer(GL_PIXEL_UNPACK_BUFFER,0);glBindBuffer(GL_PIXEL_PACK_BUFFER,0);
    glPixelStorei(GL_UNPACK_ALIGNMENT,1);glPixelStorei(GL_PACK_ALIGNMENT,1);
    glPixelStorei(GL_PACK_ROW_LENGTH,0);glPixelStorei(GL_PACK_SKIP_ROWS,0);glPixelStorei(GL_PACK_SKIP_PIXELS,0);
    glPixelStorei(GL_UNPACK_ROW_LENGTH,0);glPixelStorei(GL_UNPACK_SKIP_ROWS,0);glPixelStorei(GL_UNPACK_SKIP_PIXELS,0);
    glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_NEAREST);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_NEAREST);
    glTexImage2D(GL_TEXTURE_2D,0,internal,2,2,0,GL_BGRA_EXT,GL_UNSIGNED_BYTE,input);
    if(glGetError()==GL_NO_ERROR){
        glGenFramebuffers(1,&fb);glBindFramebuffer(GL_FRAMEBUFFER,fb);
        glFramebufferTexture2D(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_TEXTURE_2D,tex,0);
        if(glCheckFramebufferStatus(GL_FRAMEBUFFER)==GL_FRAMEBUFFER_COMPLETE){
            glReadPixels(0,0,2,2,GL_RGBA,GL_UNSIGNED_BYTE,readback);
            pass=glGetError()==GL_NO_ERROR && memcmp(input,expected,sizeof expected)!=0 && !memcmp(readback,expected,sizeof expected);
        }
    }
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER,(GLuint)drawfb);glBindFramebuffer(GL_READ_FRAMEBUFFER,(GLuint)readfb);
    glBindTexture(GL_TEXTURE_2D,(GLuint)texture);
    glBindBuffer(GL_PIXEL_PACK_BUFFER,(GLuint)packbuf);glBindBuffer(GL_PIXEL_UNPACK_BUFFER,(GLuint)unpackbuf);
    glPixelStorei(GL_PACK_ALIGNMENT,pack);glPixelStorei(GL_UNPACK_ALIGNMENT,unpack);
    glPixelStorei(GL_PACK_ROW_LENGTH,pr);glPixelStorei(GL_PACK_SKIP_ROWS,psr);glPixelStorei(GL_PACK_SKIP_PIXELS,psp);
    glPixelStorei(GL_UNPACK_ROW_LENGTH,ur);glPixelStorei(GL_UNPACK_SKIP_ROWS,usr);glPixelStorei(GL_UNPACK_SKIP_PIXELS,usp);
    if(fb)glDeleteFramebuffers(1,&fb);if(tex)glDeleteTextures(1,&tex);
    if(glGetError()!=GL_NO_ERROR)pass=0;
    return pass;
}
static int usm_movie_bgra_capability(void) {
    if(g_movie_bgra_context!=s_context){g_movie_bgra_context=s_context;g_movie_bgra_internal=-1;}
    if(g_movie_bgra_internal>=0)return g_movie_bgra_internal!=0;
    g_movie_bgra_internal=0;
    const char* ext=(const char*)glGetString(GL_EXTENSIONS);
    if(usm_extension_token(ext,"GL_APPLE_texture_format_BGRA8888")&&usm_movie_bgra_probe_format(GL_RGBA))g_movie_bgra_internal=GL_RGBA;
    else if(usm_extension_token(ext,"GL_EXT_texture_format_BGRA8888")&&usm_movie_bgra_probe_format(GL_BGRA_EXT))g_movie_bgra_internal=GL_BGRA_EXT;
    vlog("movie BGRA: %s (%s)\n",g_movie_bgra_internal?"direct upload verified":"CPU conversion retained",g_movie_bgra_internal==GL_RGBA?"APPLE RGBA internal":g_movie_bgra_internal==GL_BGRA_EXT?"EXT BGRA internal":"unsupported/probe failed");
    return g_movie_bgra_internal!=0;
}
static int usm_movie_upload_bgra(uint32_t w,uint32_t h,const uint8_t* p) {
    if(!usm_movie_bgra_capability())return 0;
    /* The caller has bound the destination resource, no unpack PBO is used by
       original uploads. All pixels remain identical; force X8 alpha to ONE. */
    glTexImage2D(GL_TEXTURE_2D,0,g_movie_bgra_internal,w,h,0,GL_BGRA_EXT,GL_UNSIGNED_BYTE,p);
    GLenum err=glGetError();
    if(err!=GL_NO_ERROR){g_movie_bgra_internal=0;vlog("movie BGRA upload failed 0x%x; CPU fallback\n",err);return 0;}
    glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_SWIZZLE_A,GL_ONE);
    if(glGetError()!=GL_NO_ERROR){g_movie_bgra_internal=0;vlog("movie BGRA alpha swizzle failed; CPU fallback\n");return 0;}
    return 1;
}
'''

def gl(s):
 marker='static void upload_(Res* r, uint32_t level, const uint8_t* p) {  /* a level, copied when the game unlocked it */'
 s=once(s,marker,HELPER+marker+'\n    int movie_bgra=(level&USM_MOVIE_BGRA_LEVEL)!=0;level&=~USM_MOVIE_BGRA_LEVEL;')
 old='case 21: case 22: { bpp=4; /* A8R8G8B8, X8R8G8B8: BGRA bytes */'
 new='''case 21: case 22: { bpp=4; /* A8R8G8B8, X8R8G8B8: BGRA bytes */
            if(movie_bgra && f==22 && r->usage==0x200 && !r->cube && r->levels<=1 && usm_movie_upload_bgra(w,h,p))break;'''
 s=once(s,old,new)
 old='''    u->level = b;
    u->pad = 0;
    memcpy((uint8_t*)(u + 1), r->bits[b], n);'''
 new='''    u->level = b;
    u->pad = 0;
    memcpy((uint8_t*)(u + 1), r->bits[b], n);
    /* The Bink/HEVC guest writer's exact copied pointer and dimensions are
       consumed once. This flag travels with the immutable FIFO upload. */
    if(!b && r->fmt==22 && r->usage==0x200 && !r->cube && r->levels<=1 &&
       usm_movie_take_bgra_upload(G(r->bits[0]),w,h))u->level|=USM_MOVIE_BGRA_LEVEL;'''
 s=once(s,old,new)
 # Dynamic source textures are excluded by original Texmod probe; if a future
 # renderer permits a replacement, reset the source movie alpha swizzle before
 # either the native or DXT-fallback replacement. Only after decode success.
 old='''    int dxt = m->kind != TM_RGBA8;
    int native = dxt && (m->kind == TM_DXT1 ? g_has_dxt1 : g_has_s3tc);'''
 new='''    if(r->gl && r->fmt==22 && r->usage==0x200 && !r->cube){
        glBindTexture(GL_TEXTURE_2D,r->gl);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_SWIZZLE_A,GL_ALPHA);
    }
'''+old
 s=once(s,old,new)
 return s
