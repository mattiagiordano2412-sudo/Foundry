#import "USMGLSurface.h"
#import <QuartzCore/CAEAGLLayer.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES3/gl.h>
#include <pthread.h>
#include <math.h>
static void usm_drawable_layout_change(CAEAGLLayer*);
@interface USMGLView ()
@property(nonatomic) CGSize lastDrawableLayout;
@property(nonatomic) CGFloat lastDrawableScale;
@end
@implementation USMGLView
+ (Class)layerClass{return CAEAGLLayer.class;}
- (instancetype)initWithFrame:(CGRect)f{if((self=[super initWithFrame:f])){self.opaque=YES;self.contentScaleFactor=UIScreen.mainScreen.scale;CAEAGLLayer *l=(CAEAGLLayer*)self.layer;l.opaque=YES;l.drawableProperties=@{kEAGLDrawablePropertyRetainedBacking:@NO,kEAGLDrawablePropertyColorFormat:kEAGLColorFormatRGBA8};}return self;}
-(void)layoutSubviews{
 [super layoutSubviews];CGSize size=self.bounds.size;CGFloat scale=self.contentScaleFactor;
 if(!CGSizeEqualToSize(size,self.lastDrawableLayout)||scale!=self.lastDrawableScale){self.lastDrawableLayout=size;self.lastDrawableScale=scale;usm_drawable_layout_change((CAEAGLLayer*)self.layer);}
}
-(void)didMoveToWindow{[super didMoveToWindow];usm_drawable_layout_change((CAEAGLLayer*)self.layer);}
@end
static pthread_mutex_t stateLock=PTHREAD_MUTEX_INITIALIZER;
static CAEAGLLayer *activeLayer;static bool isActive;static uint64_t generation=1;
static EAGLContext *ctx;static uint64_t drawableGen;
static GLuint drawableFBO,drawableColor,sceneFBO,sceneColor,sceneDepth;
static GLint drawableW,drawableH;static int sceneW,sceneH;
bool usm_ios_gl_drawable_size(int *w,int *h){if(!w||!h||drawableW<=0||drawableH<=0)return false;*w=drawableW;*h=drawableH;return true;}
static void usm_drawable_layout_change(CAEAGLLayer*layer){pthread_mutex_lock(&stateLock);if(layer==activeLayer)generation++;pthread_mutex_unlock(&stateLock);}
void usm_ios_gl_set_view(USMGLView *v){
 // Capture UIKit layer on main; renderer only receives retained CAEAGLLayer.
 if(!NSThread.isMainThread)return;CAEAGLLayer*layer=(CAEAGLLayer*)v.layer;
 pthread_mutex_lock(&stateLock);activeLayer=layer;generation++;pthread_mutex_unlock(&stateLock);
}
void usm_ios_gl_set_active(bool active){pthread_mutex_lock(&stateLock);if(isActive!=active){isActive=active;generation++;}pthread_mutex_unlock(&stateLock);}
static void free_drawable(void){if(drawableFBO)glDeleteFramebuffers(1,&drawableFBO);if(drawableColor)glDeleteRenderbuffers(1,&drawableColor);drawableFBO=drawableColor=0;drawableW=drawableH=0;}
static void free_scene(void){if(sceneFBO)glDeleteFramebuffers(1,&sceneFBO);if(sceneColor)glDeleteRenderbuffers(1,&sceneColor);if(sceneDepth)glDeleteRenderbuffers(1,&sceneDepth);sceneFBO=sceneColor=sceneDepth=0;}
static bool sync_drawable(void){
 // The view reference is retained for the duration of this transaction; do not hold the state mutex during GL calls.
 pthread_mutex_lock(&stateLock);CAEAGLLayer*layer=activeLayer;bool active=isActive;uint64_t gen=generation;pthread_mutex_unlock(&stateLock);
 if(!active||!layer)return false;if(drawableFBO&&gen==drawableGen)return true;
 free_drawable();glGenFramebuffers(1,&drawableFBO);glBindFramebuffer(GL_FRAMEBUFFER,drawableFBO);glGenRenderbuffers(1,&drawableColor);glBindRenderbuffer(GL_RENDERBUFFER,drawableColor);
 if(![ctx renderbufferStorage:GL_RENDERBUFFER fromDrawable:layer]){free_drawable();return false;}
 glGetRenderbufferParameteriv(GL_RENDERBUFFER,GL_RENDERBUFFER_WIDTH,&drawableW);glGetRenderbufferParameteriv(GL_RENDERBUFFER,GL_RENDERBUFFER_HEIGHT,&drawableH);glFramebufferRenderbuffer(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_RENDERBUFFER,drawableColor);
 if(drawableW<=0||drawableH<=0||glCheckFramebufferStatus(GL_FRAMEBUFFER)!=GL_FRAMEBUFFER_COMPLETE){free_drawable();return false;}
 pthread_mutex_lock(&stateLock);bool stillReady=isActive&&generation==gen&&activeLayer==layer;pthread_mutex_unlock(&stateLock);
 if(!stillReady){free_drawable();return false;}drawableGen=gen;return true;
}
bool usm_ios_gl_open(int w,int h){@autoreleasepool{
 if(w<1||h<1||w>4096||h>4096)return false;
 if(!ctx)ctx=[[EAGLContext alloc]initWithAPI:kEAGLRenderingAPIOpenGLES3];if(!ctx||![EAGLContext setCurrentContext:ctx])return false;
 if(!sync_drawable())return false;
 if(sceneFBO&&sceneW==w&&sceneH==h){glBindFramebuffer(GL_FRAMEBUFFER,sceneFBO);return true;}
 free_scene();sceneW=w;sceneH=h;
 glGenFramebuffers(1,&sceneFBO);glBindFramebuffer(GL_FRAMEBUFFER,sceneFBO);
 glGenRenderbuffers(1,&sceneColor);glBindRenderbuffer(GL_RENDERBUFFER,sceneColor);glRenderbufferStorage(GL_RENDERBUFFER,GL_RGBA8,w,h);glFramebufferRenderbuffer(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_RENDERBUFFER,sceneColor);
 glGenRenderbuffers(1,&sceneDepth);glBindRenderbuffer(GL_RENDERBUFFER,sceneDepth);glRenderbufferStorage(GL_RENDERBUFFER,GL_DEPTH24_STENCIL8,w,h);glFramebufferRenderbuffer(GL_FRAMEBUFFER,GL_DEPTH_STENCIL_ATTACHMENT,GL_RENDERBUFFER,sceneDepth);
 if(glCheckFramebufferStatus(GL_FRAMEBUFFER)!=GL_FRAMEBUFFER_COMPLETE){free_scene();return false;}glViewport(0,0,w,h);return true;
}}
unsigned usm_ios_gl_backbuffer(void){return sceneFBO;}
bool usm_ios_gl_present(void){@autoreleasepool{
 if(!ctx||!sceneFBO||![EAGLContext setCurrentContext:ctx])return false;
 // Preserve renderer GL bindings before sync_drawable can reallocate the display target.
 GLint draw=0,read=0,rb=0;glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING,&draw);glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING,&read);glGetIntegerv(GL_RENDERBUFFER_BINDING,&rb);GLuint oldFBO=drawableFBO,oldRB=drawableColor;bool ready=sync_drawable();if(oldFBO&&oldFBO!=drawableFBO){if((GLuint)draw==oldFBO)draw=(GLint)sceneFBO;if((GLuint)read==oldFBO)read=(GLint)sceneFBO;}if(oldRB&&oldRB!=drawableColor&&(GLuint)rb==oldRB)rb=0;if(!ready){glBindFramebuffer(GL_DRAW_FRAMEBUFFER,(GLuint)draw);glBindFramebuffer(GL_READ_FRAMEBUFFER,(GLuint)read);glBindRenderbuffer(GL_RENDERBUFFER,(GLuint)rb);return false;}GLboolean scissor=glIsEnabled(GL_SCISSOR_TEST);GLboolean color[4];GLfloat clear[4];glGetBooleanv(GL_COLOR_WRITEMASK,color);glGetFloatv(GL_COLOR_CLEAR_VALUE,clear);
 glDisable(GL_SCISSOR_TEST);glColorMask(GL_TRUE,GL_TRUE,GL_TRUE,GL_TRUE);glBindFramebuffer(GL_DRAW_FRAMEBUFFER,drawableFBO);glClearColor(0,0,0,1);glClear(GL_COLOR_BUFFER_BIT);
 glBindFramebuffer(GL_READ_FRAMEBUFFER,sceneFBO);double scale=fmin((double)drawableW/sceneW,(double)drawableH/sceneH);GLint w=(GLint)lround(sceneW*scale),h=(GLint)lround(sceneH*scale),x=(drawableW-w)/2,y=(drawableH-h)/2;
 glBlitFramebuffer(0,0,sceneW,sceneH,x,y,x+w,y+h,GL_COLOR_BUFFER_BIT,GL_LINEAR);
 glBindRenderbuffer(GL_RENDERBUFFER,drawableColor);bool ok=[ctx presentRenderbuffer:GL_RENDERBUFFER];
 glBindFramebuffer(GL_DRAW_FRAMEBUFFER,(GLuint)draw);glBindFramebuffer(GL_READ_FRAMEBUFFER,(GLuint)read);glBindRenderbuffer(GL_RENDERBUFFER,(GLuint)rb);glClearColor(clear[0],clear[1],clear[2],clear[3]);glColorMask(color[0],color[1],color[2],color[3]);if(scissor)glEnable(GL_SCISSOR_TEST);
 return ok;
}}
void usm_ios_gl_close(void){@autoreleasepool{if(ctx&&[EAGLContext setCurrentContext:ctx]){free_scene();free_drawable();[EAGLContext setCurrentContext:nil];}ctx=nil;}}
