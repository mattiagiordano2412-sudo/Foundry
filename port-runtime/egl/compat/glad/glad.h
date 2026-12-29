#pragma once
#include <OpenGLES/ES3/gl.h>
#include <OpenGLES/ES3/glext.h>
#ifndef GL_COMPRESSED_RGBA_S3TC_DXT1_EXT
#define GL_COMPRESSED_RGBA_S3TC_DXT1_EXT 0x83F1
#endif
#ifndef GL_COMPRESSED_RGBA_S3TC_DXT3_EXT
#define GL_COMPRESSED_RGBA_S3TC_DXT3_EXT 0x83F2
#endif
#ifndef GL_COMPRESSED_RGBA_S3TC_DXT5_EXT
#define GL_COMPRESSED_RGBA_S3TC_DXT5_EXT 0x83F3
#endif
#ifndef USM_GL_ADAPTER_IMPL
void usm_gl_bind_framebuffer(GLenum,GLuint);
void usm_gl_invalidate_framebuffer(GLenum,GLsizei,const GLenum*);
#define glBindFramebuffer usm_gl_bind_framebuffer
#define glInvalidateFramebuffer usm_gl_invalidate_framebuffer
#endif
