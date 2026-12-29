#define USM_GL_ADAPTER_IMPL 1
#include "compat/EGL/egl.h"
#include "compat/android/native_window.h"
#include "compat/glad/glad.h"
#import "USMGLSurface.h"
#include <stdbool.h>
static int display_token,context_token,config_token,surface_token;
static ANativeWindow* win;
static _Thread_local EGLint last_error=0x3000;
static EGLBoolean fail(EGLint e){last_error=e;return 0;}
EGLDisplay eglGetDisplay(void*n){return n==EGL_DEFAULT_DISPLAY?&display_token:NULL;}
EGLBoolean eglInitialize(EGLDisplay d,EGLint*maj,EGLint*min){if(d!=&display_token)return fail(0x3008);if(maj)*maj=1;if(min)*min=4;return 1;}
EGLBoolean eglBindAPI(EGLenum api){return api==EGL_OPENGL_ES_API?1:fail(0x300c);}
EGLBoolean eglChooseConfig(EGLDisplay d,const EGLint*a,EGLConfig*c,EGLint cap,EGLint*n){if(n)*n=0;if(d!=&display_token||!a||!c||cap<1)return fail(0x300c);for(size_t i=0;i<32&&a[i]!=EGL_NONE;i+=2){int k=a[i],v=a[i+1];if((k==EGL_DEPTH_SIZE&&v>24)||(k==EGL_STENCIL_SIZE&&v>8)||((k==EGL_RED_SIZE||k==EGL_GREEN_SIZE||k==EGL_BLUE_SIZE||k==EGL_ALPHA_SIZE)&&v>8))return 1;}*c=&config_token;if(n)*n=1;return 1;}
EGLBoolean eglGetConfigAttrib(EGLDisplay d,EGLConfig c,EGLint k,EGLint*out){if(d!=&display_token||c!=&config_token||!out||k!=EGL_NATIVE_VISUAL_ID)return fail(0x3004);*out=0;return 1;}
EGLContext eglCreateContext(EGLDisplay d,EGLConfig c,EGLContext share,const EGLint*a){if(d!=&display_token||c!=&config_token||share||!a||a[0]!=EGL_CONTEXT_CLIENT_VERSION||a[1]!=3)return NULL;return &context_token;}
int ANativeWindow_setBuffersGeometry(ANativeWindow*w,int x,int y,int fmt){(void)fmt;if(!w||x<1||y<1||x>4096||y>4096)return -1;w->width=x;w->height=y;return 0;}
EGLSurface eglCreateWindowSurface(EGLDisplay d,EGLConfig c,EGLNativeWindowType w,const EGLint*a){(void)a;if(d!=&display_token||c!=&config_token||!w)return NULL;win=w;return &surface_token;}
EGLBoolean eglMakeCurrent(EGLDisplay d,EGLSurface draw,EGLSurface read,EGLContext c){if(d!=&display_token)return fail(0x3008);if(!draw&&!read&&c==&context_token)return 1; // keep the render-thread context while drawable generation changes
 if(draw!=&surface_token||read!=&surface_token||c!=&context_token||!win)return fail(0x300d);return usm_ios_gl_open(win->width,win->height)?1:fail(0x3003);}
EGLBoolean eglDestroySurface(EGLDisplay d,EGLSurface s){if(d!=&display_token||s!=&surface_token)return fail(0x300d);win=NULL;return 1;}
EGLBoolean eglSwapInterval(EGLDisplay d,EGLint interval){if(d!=&display_token)return fail(0x3008);return interval==1?1:fail(0x300c);}
EGLBoolean eglSwapBuffers(EGLDisplay d,EGLSurface s){return d==&display_token&&s==&surface_token&&win&&usm_ios_gl_present()?1:fail(0x300d);}
EGLint eglGetError(void){EGLint e=last_error;last_error=0x3000;return e;}
EGLProc eglGetProcAddress(const char*name){(void)name;return NULL;}
void usm_gl_bind_framebuffer(GLenum target,GLuint name){glBindFramebuffer(target,name?name:(GLuint)usm_ios_gl_backbuffer());}
void usm_gl_invalidate_framebuffer(GLenum target,GLsizei count,const GLenum*att){if(count<0||count>16||!att)return;GLint bound=0;glGetIntegerv(target==GL_READ_FRAMEBUFFER?GL_READ_FRAMEBUFFER_BINDING:GL_DRAW_FRAMEBUFFER_BINDING,&bound);if((GLuint)bound!=usm_ios_gl_backbuffer()){glInvalidateFramebuffer(target,count,att);return;}GLenum mapped[16];for(GLsizei i=0;i<count;i++)mapped[i]=att[i]==GL_COLOR?GL_COLOR_ATTACHMENT0:att[i]==GL_DEPTH?GL_DEPTH_ATTACHMENT:att[i]==GL_STENCIL?GL_STENCIL_ATTACHMENT:att[i];glInvalidateFramebuffer(target,count,mapped);}
