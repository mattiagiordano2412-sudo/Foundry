#import <UIKit/UIKit.h>
#import <OpenGLES/ES3/gl.h>
#import "USMTouchView.h"
#import "USMGLSurface.h"
#include "pad.h"
#include "pcm_ring.h"
@interface SmokeDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation SmokeDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)opts {
 (void)application;(void)opts;self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];UIViewController *vc=[UIViewController new];self.window.rootViewController=vc;
 USMGLView *surface=[[USMGLView alloc]initWithFrame:vc.view.bounds];surface.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[vc.view addSubview:surface];
 USMTouchView *touch=[[USMTouchView alloc]initWithFrame:vc.view.bounds];touch.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[vc.view addSubview:touch];
 UILabel*label=[[UILabel alloc]initWithFrame:CGRectMake(20,80,330,66)];label.text=@"iOS TECHNICAL SMOKE TEST\nNot game content";label.numberOfLines=2;label.textColor=UIColor.whiteColor;label.font=[UIFont boldSystemFontOfSize:17];label.userInteractionEnabled=NO;[vc.view addSubview:label];
 [self.window makeKeyAndVisible];usm_ios_gl_set_view(surface);usm_ios_gl_set_active(true);
 dispatch_async(dispatch_get_main_queue(),^{
  usm_pad_reset();usm_pad_swap_ab(false);usm_pad_stick(1,0,1,1);usm_pad_button(2,USM_SWING,true);USMPad p=usm_pad_snapshot();BOOL input=(p.lx==32767&&p.ly==32767&&(p.buttons&(1ull<<7)));usm_pad_reset();p=usm_pad_snapshot();input=input&&p.buttons==0&&p.lx==0;
  USMPcmRing r;BOOL pcm=!usm_pcm_init(&r);if(pcm){int16_t in[USM_GRAIN*2]={257},out[USM_GRAIN*2];usm_pcm_set_active(&r,true);pcm=usm_pcm_write(&r,in,0)&&usm_pcm_read(&r,out)&&out[0]==257;usm_pcm_close(&r);usm_pcm_destroy(&r);}
  BOOL gl=usm_ios_gl_open(640,360);if(gl){glClearColor(.08,.14,.24,1);glClear(GL_COLOR_BUFFER_BIT|GL_DEPTH_BUFFER_BIT|GL_STENCIL_BUFFER_BIT);gl=usm_ios_gl_present();}
  NSDictionary *result=@{@"input":@(input),@"pcm":@(pcm),@"gl_surface":@(gl),@"scope":@"synthetic controls, PCM queue and GL surface, no game"};
  NSData *json=[NSJSONSerialization dataWithJSONObject:result options:NSJSONWritingPrettyPrinted error:nil];NSURL *url=[[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"smoke.json"];[json writeToURL:url atomically:YES];
  label.text=[NSString stringWithFormat:@"TECHNICAL SMOKE TEST\nInput %@ • PCM %@ • GL %@",input?@"OK":@"FAIL",pcm?@"OK":@"FAIL",gl?@"OK":@"FAIL"];
 });return YES;
}
- (void)applicationWillResignActive:(UIApplication*)app{(void)app;usm_ios_gl_set_active(false);usm_pad_reset();}
@end
int main(int argc,char**argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(SmokeDelegate.class));}}
