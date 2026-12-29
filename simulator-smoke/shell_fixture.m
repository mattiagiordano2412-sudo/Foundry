#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/ES3/gl.h>
#import "USMGLSurface.h"
#import "USMTouchView.h"
#include "ios_platform_api.h"
#include "mod_preset.h"
#include "quality_profile.h"
#include "pad.h"

/* Synthetic engine stub, actual production UIKit shell and input/view classes.
 * Deliberately never invokes guest code or requires original assets. */
static BOOL fixtureStarted,pathsOK,renderOK,active,dimensionsOK;
static BOOL loading,modal,direct,start;
char g_lang_letter='e';
bool usm_direct_menu_active(void){return direct;}
bool usm_tutorial_pointer_active(void){return modal;}
bool usm_loading_active(void){return loading;}
bool usm_press_start_active(void){return start;}
bool usm_press_start_request(void){if(!start)return false;start=false;return true;}
bool usm_mini_hint_active(void){return false;}
float usm_mini_hint_left(void){return 0;}
bool usm_profile_active(void){return false;}
bool usm_profile_keyboard_hit(float x,float y){(void)x;(void)y;return false;}
bool usm_profile_key_enqueue(uint32_t c){(void)c;return false;}
void usm_profile_clear_keys(void){}
static UIView *find(UIView *v,Class cls){
 if(!v)return nil;if([v isKindOfClass:cls])return v;
 for(UIView *c in v.subviews){UIView *r=find(c,cls);if(r)return r;}return nil;
}
bool usm_ios_game_start(const char *gameDir,const char *saveDir,int w,int h) {
 NSFileManager *fm=NSFileManager.defaultManager;
 NSString *g=[NSString stringWithUTF8String:gameDir],*s=[NSString stringWithUTF8String:saveDir];
 NSString *probe=[NSString stringWithContentsOfFile:[g stringByAppendingPathComponent:@"USM.exe"] encoding:NSUTF8StringEncoding error:nil];
 BOOL isDir=NO;
 pathsOK=[probe isEqualToString:@"SYNTHETIC TEST FIXTURE"]&&[fm fileExistsAtPath:s isDirectory:&isDir]&&isDir;
 UIViewController *vc=[UIApplication.sharedApplication.delegate window].rootViewController;
 UIView *surface=find(vc.view,USMGLView.class);
 USMQualitySize expected;
 dimensionsOK=usm_quality_config(surface.bounds.size.width,surface.bounds.size.height,UIScreen.mainScreen.scale,USM_QUALITY_DEFAULT,&expected)&&w==expected.w&&h==expected.h;
 NSString *res=[NSString stringWithContentsOfFile:[s stringByAppendingPathComponent:@"resolution.txt"] encoding:NSASCIIStringEncoding error:nil];
 dimensionsOK=dimensionsOK&&[res isEqualToString:[NSString stringWithFormat:@"%dx%d\n",w,h]];
 fixtureStarted=YES;
 usm_visual_preset_lock();
 renderOK=usm_ios_gl_open(w,h);
 if(renderOK){glClearColor(.15,.23,.38,1);glClear(GL_COLOR_BUFFER_BIT|GL_DEPTH_BUFFER_BIT|GL_STENCIL_BUFFER_BIT);renderOK=usm_ios_gl_present();usm_ios_gl_close();}
 // EAGL availability is a distinct metric; lifecycle runs even if simulator has no usable EAGL.
 return pathsOK&&dimensionsOK;
}
void usm_ios_game_set_active(bool a,float refresh){(void)refresh;active=a;}
static void writeResult(NSDictionary *r){
 NSURL *url=[[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"shell-test.json"];
 [[NSJSONSerialization dataWithJSONObject:r options:NSJSONWritingPrettyPrinted error:nil] writeToURL:url atomically:YES];
}
static BOOL protectedSession(UIViewController *vc,BOOL playing){
 return UIApplication.sharedApplication.idleTimerDisabled==playing&&[vc prefersHomeIndicatorAutoHidden]==playing&&[vc preferredScreenEdgesDeferringSystemGestures]==(playing?UIRectEdgeBottom:UIRectEdgeNone);
}
@interface TestObserver : NSObject
@end
@implementation TestObserver
+(void)load{[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(launched:) name:UIApplicationDidFinishLaunchingNotification object:nil];}
+(void)launched:(NSNotification*)n {
 (void)n;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{
  id delegate=UIApplication.sharedApplication.delegate;
  UIViewController *vc=[delegate window].rootViewController;
  USMTouchView *overlay=(USMTouchView*)find(vc.view,USMTouchView.class);
  UIView *surface=find(vc.view,USMGLView.class);
  UILabel *status=(UILabel*)find(vc.view,UILabel.class);
  BOOL controls=overlay&&surface&&status;
  BOOL missing=![[NSFileManager defaultManager]fileExistsAtPath:[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"game/USM.exe"]];
  if(missing){
   BOOL error=controls&&!status.hidden&&[status.text containsString:@"incomplete"]&&!fixtureStarted&&overlay.hidden&&surface.hidden;
   writeResult(@{@"controls":@(controls),@"missing_rejected":@(error),@"system_restored":@(protectedSession(vc,NO)),@"scope":@"actual app shell, missing-resource case"});return;
  }
  BOOL preset=usm_visual_preset_current()==USM_VISUAL_RESTORED;
  BOOL visible=!overlay.hidden&&!surface.hidden&&status.hidden;
  BOOL iconsReady=overlay.loadedComicIconCount==10;
  BOOL startedPolicy=protectedSession(vc,YES);
  [overlay layoutIfNeeded];
  BOOL contextOK=overlay.visibleActionCount==8;
  direct=YES;usm_pad_context_scene(true,false);contextOK=contextOK&&overlay.visibleActionCount==0;
  direct=NO;usm_pad_context_scene(false,false);usm_pad_context_movie(true);contextOK=contextOK&&overlay.visibleActionCount==1;
  usm_pad_menu_set_open(true);contextOK=contextOK&&overlay.visibleActionCount==0;
  usm_pad_menu_set_open(false);usm_pad_context_movie(false);usm_pad_context_scene(false,false);
  contextOK=contextOK&&overlay.visibleActionCount==8;
  loading=YES;contextOK=contextOK&&overlay.visibleActionCount==0;loading=NO;
  start=YES;contextOK=contextOK&&overlay.visibleActionCount==0;start=NO;
  contextOK=contextOK&&overlay.visibleActionCount==8;
  if(overlay&&!overlay.hidden){
   UIGraphicsImageRenderer *rr=[[UIGraphicsImageRenderer alloc]initWithSize:overlay.bounds.size];
   NSData *png=[rr PNGDataWithActions:^(UIGraphicsImageRendererContext *ctx){
    [[UIColor colorWithRed:.07 green:.1 blue:.18 alpha:1] setFill];UIRectFill(overlay.bounds);
    [overlay.layer renderInContext:ctx.CGContext];
   }];
   NSURL *url=[[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"touch-controls.png"];
   [png writeToURL:url atomically:YES];
  }
  usm_pad_button(2,USM_SWING,true);
  [delegate applicationWillResignActive:UIApplication.sharedApplication];
  BOOL paused=!active&&usm_pad_snapshot().buttons==0&&protectedSession(vc,NO);
  [delegate applicationDidBecomeActive:UIApplication.sharedApplication];
  BOOL resumed=active&&protectedSession(vc,YES);
  usm_ios_session_end("Synthetic session completed");
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/4),dispatch_get_main_queue(),^{
   BOOL ended=!status.hidden&&overlay.hidden&&surface.hidden&&!active&&protectedSession(vc,NO);
   writeResult(@{@"controls":@(controls),@"fixture_start":@((BOOL)(fixtureStarted&&pathsOK&&dimensionsOK)),@"preset":@(preset),@"surface":@(visible),@"eagl_present":@(renderOK),@"pause":@(paused),@"resume":@(resumed),@"end_session":@(ended),@"icons_loaded":@(iconsReady),@"context_visibility":@(contextOK),@"active_system_policy":@(startedPolicy),@"scope":@"actual app shell, synthetic engine fixture only"});
  });
 });
}
@end
