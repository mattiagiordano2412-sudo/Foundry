#pragma once
#include <stdint.h>
#include <stddef.h>
typedef void* EGLDisplay;typedef void* EGLContext;typedef void* EGLSurface;typedef void* EGLConfig;typedef void* EGLNativeWindowType;typedef int EGLint;typedef unsigned EGLBoolean;typedef unsigned EGLenum;typedef void (*EGLProc)(void);
#define EGL_NO_DISPLAY ((EGLDisplay)0)
#define EGL_NO_CONTEXT ((EGLContext)0)
#define EGL_NO_SURFACE ((EGLSurface)0)
#define EGL_DEFAULT_DISPLAY ((void*)0)
#define EGL_NONE 0x3038
#define EGL_SURFACE_TYPE 0x3033
#define EGL_WINDOW_BIT 0x0004
#define EGL_RENDERABLE_TYPE 0x3040
#define EGL_OPENGL_ES3_BIT 0x0040
#define EGL_RED_SIZE 0x3024
#define EGL_GREEN_SIZE 0x3023
#define EGL_BLUE_SIZE 0x3022
#define EGL_ALPHA_SIZE 0x3021
#define EGL_DEPTH_SIZE 0x3025
#define EGL_STENCIL_SIZE 0x3026
#define EGL_NATIVE_VISUAL_ID 0x302e
#define EGL_CONTEXT_CLIENT_VERSION 0x3098
#define EGL_OPENGL_ES_API 0x30a0
EGLDisplay eglGetDisplay(void* native);EGLBoolean eglInitialize(EGLDisplay,EGLint*,EGLint*);EGLBoolean eglBindAPI(EGLenum);
EGLBoolean eglChooseConfig(EGLDisplay,const EGLint*,EGLConfig*,EGLint,EGLint*);EGLBoolean eglGetConfigAttrib(EGLDisplay,EGLConfig,EGLint,EGLint*);
EGLContext eglCreateContext(EGLDisplay,EGLConfig,EGLContext,const EGLint*);EGLSurface eglCreateWindowSurface(EGLDisplay,EGLConfig,EGLNativeWindowType,const EGLint*);
EGLBoolean eglMakeCurrent(EGLDisplay,EGLSurface,EGLSurface,EGLContext);EGLBoolean eglDestroySurface(EGLDisplay,EGLSurface);EGLBoolean eglSwapInterval(EGLDisplay,EGLint);EGLBoolean eglSwapBuffers(EGLDisplay,EGLSurface);EGLint eglGetError(void);EGLProc eglGetProcAddress(const char*);
