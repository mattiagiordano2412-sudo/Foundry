#import <UIKit/UIKit.h>
#import "USMGLSurface.h"
#import "USMTouchView.h"
#include "ios_platform_api.h"
#include "mod_preset.h"

@interface USMController : UIViewController
@property(nonatomic,strong) USMGLView *surface;
@property(nonatomic,strong) USMTouchView *touch;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic) BOOL appeared;
@property(nonatomic) BOOL started;
@property(nonatomic) BOOL ended;
-(void)startIfReady;
-(void)showError:(NSString *)reason;
-(void)pause;
-(void)resume;
-(void)endSession:(NSString *)reason;
@end
static __weak USMController *activeController;
@implementation USMController
-(BOOL)prefersStatusBarHidden { return YES; }
-(UIInterfaceOrientationMask)supportedInterfaceOrientations {return UIInterfaceOrientationMaskLandscape;}
-(void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.blackColor;activeController=self;
 self.surface=[[USMGLView alloc]initWithFrame:self.view.bounds];
 self.surface.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
 [self.view addSubview:self.surface];self.surface.hidden=YES;
 self.touch=[[USMTouchView alloc]initWithFrame:self.view.bounds];
 self.touch.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
 [self.view addSubview:self.touch];self.touch.hidden=YES;
 // The translated game renders its own original title screen; UIKit is only a surface and touch layer.
 self.status=[UILabel new];self.status.textColor=[UIColor colorWithWhite:.8 alpha:1];
 self.status.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
 self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=0;self.status.hidden=YES;
 self.status.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.status];
 UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[
   [self.status.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
   [self.status.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
   [self.status.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:24],
   [self.status.trailingAnchor constraintLessThanOrEqualToAnchor:safe.trailingAnchor constant:-24]
 ]];
}
-(void)viewDidAppear:(BOOL)animated {
 [super viewDidAppear:animated];self.appeared=YES;[self startIfReady];
}
-(void)showError:(NSString *)reason {
 self.ended=YES;[self.touch resetInput];usm_ios_gl_set_active(false);usm_ios_game_set_active(false,0);
 self.touch.hidden=YES;self.surface.hidden=YES;self.status.hidden=NO;
 self.status.text=[NSString stringWithFormat:@"%@\nChiudi e riapri l'app per una nuova sessione.",reason?:@"Sessione terminata."];
}
-(void)startIfReady {
 if(!self.appeared||!self.view.window||self.started||self.ended||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 NSFileManager *fm=NSFileManager.defaultManager;
 NSURL *game=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"game" isDirectory:YES];
 NSURL *exe=[game URLByAppendingPathComponent:@"USM.exe"];
 BOOL directory=NO;NSURL *data=[game URLByAppendingPathComponent:@"Data" isDirectory:YES];
 if(![fm fileExistsAtPath:exe.path]||![fm fileExistsAtPath:data.path isDirectory:&directory]||!directory){[self showError:@"Risorse del gioco incomplete."];return;}
 NSError *error=nil;NSURL *base=[fm URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appropriateForURL:nil create:YES error:&error];
 NSURL *save=[base URLByAppendingPathComponent:@"USM" isDirectory:YES];
 if(!base||![fm createDirectoryAtURL:save withIntermediateDirectories:YES attributes:nil error:&error]){[self showError:@"Impossibile creare i salvataggi."];return;}
 NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
 NSInteger p=[defaults objectForKey:@"USMVisualPreset"]?[defaults integerForKey:@"USMVisualPreset"]:USM_VISUAL_RESTORED;
 if(p<USM_VISUAL_ORIGINAL||p>USM_VISUAL_COMIC)p=USM_VISUAL_RESTORED;
 if(!usm_visual_preset_select((USMVisualPreset)p)){[self showError:@"Impossibile selezionare lo stile grafico."];return;}
 [defaults setInteger:p forKey:@"USMVisualPreset"];
 self.status.hidden=YES;self.surface.hidden=NO;self.touch.hidden=NO;[self.view layoutIfNeeded];
 usm_ios_gl_set_view(self.surface);usm_ios_gl_set_active(true);
 usm_ios_game_set_active(true,(float)UIScreen.mainScreen.maximumFramesPerSecond);
 BOOL ok=usm_ios_game_start(game.fileSystemRepresentation,save.fileSystemRepresentation,1280,720);
 if(!ok){[self showError:@"Avvio non riuscito."];return;}
 self.started=YES;
}
-(void)pause {if(!self.started||self.ended)return;[self.touch resetInput];usm_ios_game_set_active(false,0);usm_ios_gl_set_active(false);}
-(void)resume {if(self.ended)return;if(!self.started){[self startIfReady];return;}usm_ios_gl_set_active(true);usm_ios_game_set_active(true,(float)UIScreen.mainScreen.maximumFramesPerSecond);}
-(void)endSession:(NSString*)reason { [self showError:reason]; }
@end
void usm_ios_session_end(const char*reason){
 NSString *message=reason?[NSString stringWithUTF8String:reason]:@"Sessione terminata.";
 dispatch_async(dispatch_get_main_queue(),^{[activeController endSession:message];});
}
@interface USMAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic,strong) USMController *controller;
@end
@implementation USMAppDelegate
-(BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)options {
 (void)app;(void)options;
 self.window=[[UIWindow alloc]initWithFrame:UIScreen.mainScreen.bounds];
 self.controller=[USMController new];self.window.rootViewController=self.controller;[self.window makeKeyAndVisible];return YES;
}
-(void)applicationWillResignActive:(UIApplication*)app {(void)app;[self.controller pause];}
-(void)applicationDidBecomeActive:(UIApplication*)app {(void)app;[self.controller resume];}
@end
int main(int argc,char**argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(USMAppDelegate.class));}}
