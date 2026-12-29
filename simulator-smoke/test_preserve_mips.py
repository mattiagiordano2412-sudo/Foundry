from pathlib import Path
import subprocess,tempfile
O=Path(__file__).resolve().parent
s=(O.parent/'ios-runtime-draft/gl.c').read_text();f=s[s.index('static void upload_mod_('):s.index('static GLenum wrap(',s.index('static void upload_mod_('))]
stub=r'''
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <assert.h>
#include <stdlib.h>
typedef unsigned GLenum;
#define TM_RGBA8 1
#define TM_DXT1 2
#define TM_DXT3 3
#define TM_DXT5 4
#define FMT_DXT1 0x31545844
#define GL_TEXTURE_2D 1
#define GL_TEXTURE_SWIZZLE_A 2
#define GL_ALPHA 3
#define GL_TEXTURE_MAX_LEVEL 4
#define GL_RGBA 5
#define GL_UNSIGNED_BYTE 6
#define GL_COMPRESSED_RGBA_S3TC_DXT1_EXT 7
#define GL_COMPRESSED_RGBA_S3TC_DXT3_EXT 8
#define GL_COMPRESSED_RGBA_S3TC_DXT5_EXT 9
typedef struct{uint32_t kind,w,h,levels,size[16];const void*data[16];} TmTex;
typedef struct {uint32_t w,h,levels,gl,usage,fmt,cube,uploaded,gl_bytes,tp[5];} Res;
static unsigned g_has_s3tc=1,g_has_dxt1=1,g_tex_live;
static int maxlevel=-1,gen,uploads,free_count;
static TmTex tm;
static void vlog(const char*f,...){(void)f;}
static TmTex*texmod_load(int idx){(void)idx;return &tm;}
static void texmod_free(TmTex*m){assert(m==&tm);free_count++;}
static unsigned lvl(unsigned w,unsigned l){return w>>l?w>>l:1;}
static void glBindTexture(unsigned t,unsigned g){(void)t;(void)g;}
static void glTexParameteri(unsigned t,unsigned k,int v){(void)t;if(k==GL_TEXTURE_MAX_LEVEL)maxlevel=v;}
static void glGenTextures(unsigned n,unsigned*g){assert(n==1);*g=1;}
static void glTexImage2D(unsigned t,unsigned l,unsigned f,unsigned w,unsigned h,int b,unsigned f2,unsigned ty,const void*d){(void)t;(void)l;(void)f;(void)w;(void)h;(void)b;(void)f2;(void)ty;(void)d;uploads++;}
static void glCompressedTexImage2D(unsigned t,unsigned l,unsigned f,unsigned w,unsigned h,int b,unsigned n,const void*d){(void)t;(void)l;(void)f;(void)w;(void)h;(void)b;(void)n;(void)d;uploads++;}
static void glGenerateMipmap(unsigned t){(void)t;gen++;}
static void upload_(Res*r,unsigned l,const void*d){(void)r;(void)l;(void)d;assert(0);}
'''
main=r'''
static void run(int orig,int repl,int kind,int wantmax,int wantgen,int wantuploaded,unsigned wantbytes){
 tm=(TmTex){.kind=kind,.w=128,.h=64,.levels=repl};
 for(int i=0;i<repl;i++)tm.size[i]=lvl(tm.w,i)*lvl(tm.h,i)*(kind==TM_RGBA8?4:1);
 Res r={.levels=orig,.gl_bytes=800,.gl=1};g_tex_live=800;
 maxlevel=-1;gen=uploads=free_count=0;upload_mod_(&r,41);
 assert(maxlevel==wantmax&&gen==wantgen&&r.uploaded==wantuploaded&&r.gl_bytes==wantbytes&&g_tex_live==wantbytes&&uploads==repl&&free_count==1);
}
int main(){
 run(1,1,TM_RGBA8,0,0,1,32768);  /* stock one-level UI */
 run(4,1,TM_RGBA8,1000,1,3,43690); /* world replacement generates mips when original has mips */
 run(4,4,TM_RGBA8,3,0,3,43520); /* explicit world chain retained */
 run(1,2,TM_RGBA8,1,0,3,40960); /* explicitly authored mips remain */
 run(1,1,TM_DXT1,0,0,1,8192); /* compressed original path unchanged */
 puts("PASS actual transformed upload_mod_: 5 routes, max-level/filter flags, upload counts, exact ownership/live byte accounting");
}
'''
with tempfile.TemporaryDirectory() as td:
 t=Path(td);c=t/'test-preserve-mips.c';c.write_text(stub+f+main)
 subprocess.run(['cc','-O2','-Wall','-Werror',str(c),'-o',str(t/'test-preserve-mips')],check=True)
 subprocess.run([str(t/'test-preserve-mips')],check=True)
