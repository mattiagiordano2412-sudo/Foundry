#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/ES3/gl.h>
#import "USMGLSurface.h"
#import "USMTouchView.h"
#include "ios_platform_api.h"
#include "mod_preset.h"
#include "pad.h"

static BOOL fixtureStarted,pathsOK,renderOK,active,dimensionsOK;
bool usm_ios_game_start(const char *gameDir,const char *saveDir,int w,int h) {
    NSFileManager *fm=NSFileManager.defaultManager;
    NSString *g=[NSString stringWithUTF8String:gameDir],*s=[NSString stringWithUTF8String:saveDir];
    NSString *probe=[NSString stringWithContentsOfFile:[g stringByAppendingPathComponent:@"USM.exe"] encoding:NSUTF8StringEncoding error:nil];
    BOOL isDir=NO;
    pathsOK=[probe isEqualToString:@"SYNTHETIC TEST FIXTURE"]&&[fm fileExistsAtPath:s isDirectory:&isDir]&&isDir;
    dimensionsOK=(w==1280&&h==720);
    fixtureStarted=YES;
    usm_visual_preset_lock();
    renderOK=usm_ios_gl_open(640,360);
    if(renderOK){glClearColor(.15,.23,.38,1);glClear(GL_COLOR_BUFFER_BIT|GL_DEPTH_BUFFER_BIT|GL_STENCIL_BUFFER_BIT);renderOK=usm_ios_gl_present();}
    return pathsOK&&renderOK&&dimensionsOK;
}
void usm_ios_game_set_active(bool a,float refresh){(void)refresh;active=a;}
static UIView *find(UIView *v,Class cls){
    if(!v)return nil;
    if([v isKindOfClass:cls])return v;
    for(UIView *c in v.subviews){UIView *r=find(c,cls);if(r)return r;}
    return nil;
}
static void writeResult(NSDictionary *r){
    NSURL *url=[[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"shell-test.json"];
    [[NSJSONSerialization dataWithJSONObject:r options:NSJSONWritingPrettyPrinted error:nil] writeToURL:url atomically:YES];
}
@interface TestObserver : NSObject
@end
@implementation TestObserver
+(void)load{
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(launched:) name:UIApplicationDidFinishLaunchingNotification object:nil];
}
+(void)launched:(NSNotification*)n {
    (void)n;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
        id delegate=UIApplication.sharedApplication.delegate;
        UIViewController *vc=[delegate window].rootViewController;
        UISegmentedControl *segments=(UISegmentedControl *)find(vc.view,UISegmentedControl.class);
        UIButton *play=nil;
        for(UIView *v in segments.superview.subviews)if([v isKindOfClass:UIButton.class]){play=(UIButton *)v;break;}
        BOOL controls=segments.numberOfSegments==3&&play!=nil;
        BOOL missing=![[NSFileManager defaultManager]fileExistsAtPath:[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"game/USM.exe"]];
        if(!controls){writeResult(@{@"controls":@NO});return;}
        segments.selectedSegmentIndex=2;
        [play sendActionsForControlEvents:UIControlEventTouchUpInside];
        if(missing){
            BOOL error=NO;
            for(UIView *v in segments.superview.subviews)if([v isKindOfClass:UILabel.class]&&[((UILabel*)v).text containsString:@"incomplete"])error=YES;
            writeResult(@{@"controls":@(controls),@"missing_rejected":@((BOOL)(error&&!fixtureStarted)),@"scope":@"actual app shell, missing-resource case"});
            return;
        }
        BOOL preset=usm_visual_preset_current()==USM_VISUAL_COMIC&&[NSUserDefaults.standardUserDefaults integerForKey:@"USMVisualPreset"]==2;
        BOOL visible=segments.superview.hidden;
        USMTouchView *overlay=(USMTouchView*)find(vc.view,USMTouchView.class);
        BOOL iconsReady=overlay.loadedComicIconCount==10;
        if(overlay&&!overlay.hidden){
            [overlay layoutIfNeeded];
            UIGraphicsImageRenderer *rr=[[UIGraphicsImageRenderer alloc]initWithSize:overlay.bounds.size];
            NSData *png=[rr PNGDataWithActions:^(UIGraphicsImageRendererContext *ctx){
                [[UIColor colorWithRed:.07 green:.1 blue:.18 alpha:1] setFill];UIRectFill(overlay.bounds);
                [overlay.layer renderInContext:ctx.CGContext];
            }];
            NSURL *url=[[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"touch-controls.png"];
            [png writeToURL:url atomically:YES];
        }
        BOOL contextOK=overlay.visibleActionCount==10;
        usm_pad_context_scene(true,false);contextOK=contextOK&&overlay.visibleActionCount==5;
        usm_pad_context_movie(true);contextOK=contextOK&&overlay.visibleActionCount==3;
        usm_pad_menu_set_open(true);contextOK=contextOK&&overlay.visibleActionCount==0;
        usm_pad_menu_set_open(false);usm_pad_context_movie(false);usm_pad_context_scene(false,false);
        contextOK=contextOK&&overlay.visibleActionCount==10;
        usm_pad_button(2,USM_SWING,true);
        [delegate applicationWillResignActive:UIApplication.sharedApplication];
        BOOL paused=!active&&usm_pad_snapshot().buttons==0;
        [delegate applicationDidBecomeActive:UIApplication.sharedApplication];
        BOOL resumed=active;
        usm_ios_session_end("Synthetic session completed");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/4),dispatch_get_main_queue(),^{
            BOOL ended=!segments.superview.hidden&&!segments.enabled;
            writeResult(@{@"controls":@(controls),@"fixture_start":@((BOOL)(fixtureStarted&&pathsOK&&dimensionsOK)),@"preset":@(preset),@"surface":@((BOOL)(renderOK&&visible)),@"pause":@(paused),@"resume":@(resumed),@"end_session":@(ended),@"icons_loaded":@(iconsReady),@"context_visibility":@(contextOK),@"scope":@"actual app shell, synthetic engine fixture only"});
        });
    });
}
@end
