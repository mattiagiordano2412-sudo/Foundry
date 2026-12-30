#import <UIKit/UIKit.h>
#import "USMGLSurface.h"
#import "USMTouchView.h"
#ifdef USM_UPDATE_ENABLED
#import "UpdateCoordinator.h"
extern bool usm_update_title_visible(void);
#endif
#include "ios_platform_api.h"
#include "mod_preset.h"
#include "quality_profile.h"
#include <math.h>
#include "pad.h"
#import "USMDuoLobby.h"
#include "duo_config.h"
#include <time.h>

/* Read the same atomically saved mobile settings before guest memory initialization.
   Unknown/malformed values retain the validated default; no settings file is mutated here. */
static NSInteger USMSavedOption(NSURL *save, NSString *key, NSInteger max, NSInteger fallback) {
 NSString *body=[NSString stringWithContentsOfURL:[save URLByAppendingPathComponent:@"settings.ini"] encoding:NSUTF8StringEncoding error:nil];
 NSString *prefix=[key stringByAppendingString:@"="];NSInteger result=fallback;
 for(NSString *line in [body componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]){
  if(![line hasPrefix:prefix])continue;
  NSString *value=[[line substringFromIndex:prefix.length] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
  if(!value.length||[value characterAtIndex:0]<'0'||[value characterAtIndex:0]>'9')continue;
  NSScanner *scanner=[NSScanner scannerWithString:value];NSInteger v=-1;
  if([scanner scanInteger:&v]&&scanner.isAtEnd&&v>=0&&v<=max)result=v;
 }return result;
}

/* Landscape aspect adapted to the actual display, with a conservative scene-pixel budget.
   This is independent of the native-resolution UIKit controls. */
static BOOL USMRenderConfig(UIView *surface, NSURL *save, int *outW, int *outH, NSError **err) {
 CGSize b=surface.bounds.size; if(!isfinite(b.width)||!isfinite(b.height)||b.width<b.height||b.height<90)return NO;
 double native=UIScreen.mainScreen.scale;
 NSInteger quality=USMSavedOption(save,@"mobile_resolution",2,USM_QUALITY_DEFAULT);
 USMQualitySize q;if(!usm_quality_config(b.width,b.height,native,(int)quality,&q))return NO;
 int w=q.w,h=q.h;
 UIEdgeInsets ins=surface.safeAreaInsets; double safeW=b.width-2*fmax(ins.left,ins.right);
 double hud=fmax(4./3.,fmin((double)w/h,safeW/b.height));
 NSString *res=[NSString stringWithFormat:@"%dx%d\n",w,h];
 NSString *hudText=[NSString stringWithFormat:@"%.6f\n",hud];
 if(![res writeToURL:[save URLByAppendingPathComponent:@"resolution.txt"] atomically:YES encoding:NSASCIIStringEncoding error:err]||![hudText writeToURL:[save URLByAppendingPathComponent:@"hud_ar.txt"] atomically:YES encoding:NSASCIIStringEncoding error:err])return NO;
 surface.contentScaleFactor=native; *outW=w;*outH=h;return YES;
}

@interface USMController : UIViewController
@property(nonatomic,strong) USMGLView *surface;
@property(nonatomic,strong) NSTimer *duoTimer;
@property(nonatomic,strong) USMTouchView *touch;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) NSURL *saveURL;
#ifdef USM_UPDATE_ENABLED
@property(nonatomic,strong) USMUpdateCoordinator *updates;
@property(nonatomic,strong) NSTimer *updateTimer;
#endif
@property(nonatomic) BOOL appeared;
@property(nonatomic) BOOL started;
@property(nonatomic) BOOL starting;
@property(nonatomic) BOOL geometryPending;
@property(nonatomic) NSUInteger geometryRetries;
@property(nonatomic) BOOL ended;
@property(nonatomic) BOOL playing;
-(void)startIfReady;
-(void)showError:(NSString *)reason;
-(void)pause;
-(void)resume;
-(void)endSession:(NSString *)reason;
-(void)copyDiagnostics:(UIGestureRecognizer *)gesture;
-(void)launchPhase:(NSString*)phase;
@end
static __weak USMController *activeController;
@implementation USMController
-(BOOL)prefersStatusBarHidden { return YES; }
// During the active game, protect long two-thumb gestures from an accidental
// Home swipe. UIKit keeps the system escape gesture available on a second swipe.
-(BOOL)prefersHomeIndicatorAutoHidden { return self.playing; }
-(UIRectEdge)preferredScreenEdgesDeferringSystemGestures {return self.playing?UIRectEdgeBottom:UIRectEdgeNone;}
-(void)setPlaying:(BOOL)value {
 if(_playing==value)return;_playing=value;
 UIApplication.sharedApplication.idleTimerDisabled=value;
 [self setNeedsUpdateOfHomeIndicatorAutoHidden];
 [self setNeedsUpdateOfScreenEdgesDeferringSystemGestures];
}
-(UIInterfaceOrientationMask)supportedInterfaceOrientations {return UIInterfaceOrientationMaskLandscape;}
-(void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.blackColor;activeController=self;
 // Native configuration is requested by an exact original title Host/Join
 // touch, never automatically opened while playing or on loading screens.
 __weak USMController *weakController=self;
 self.duoTimer=[NSTimer scheduledTimerWithTimeInterval:.10 repeats:YES block:^(NSTimer*t){
   USMController*c=weakController;if(!c){[t invalidate];return;}
   if(!c.playing||!usm_pad_native_pointer_enabled())return;
   USMDuoLobbyPump(c,^(NSUInteger role){
     // One typed role request. Guest title navigation and original New Game
     // confirmation happen on the game thread, never via a synthetic tap.
     extern bool duo_title_confirm_request(unsigned);
     if(!weakController.playing||role>1||!duo_title_confirm_request((unsigned)role))duo_config_clear();
   });
 }];

 self.surface=[[USMGLView alloc]initWithFrame:self.view.bounds];
 self.surface.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
 [self.view addSubview:self.surface];self.surface.hidden=YES;
 self.touch=[[USMTouchView alloc]initWithFrame:self.view.bounds];
 self.touch.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
 [self.view addSubview:self.touch];self.touch.hidden=YES;
 // The translated game renders its own original title screen; UIKit is only a surface and touch layer.
 self.status=[UILabel new];self.status.textColor=[UIColor colorWithWhite:.8 alpha:1];
 self.status.font=[UIFont systemFontOfSize:15];
 self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=0;self.status.hidden=YES;
 self.status.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.status];
 self.status.userInteractionEnabled=YES;
 [self.status addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(copyDiagnostics:)]];
 UILongPressGestureRecognizer *diag=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(copyDiagnostics:)];diag.numberOfTouchesRequired=3;diag.minimumPressDuration=1.2;diag.cancelsTouchesInView=NO;[self.view addGestureRecognizer:diag];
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
 self.ended=YES;self.starting=NO;self.playing=NO;[self.touch resetInput];usm_ios_gl_set_active(false);usm_ios_game_set_active(false,0);
 self.touch.hidden=YES;self.surface.hidden=YES;self.status.hidden=NO;
 self.status.text=[NSString stringWithFormat:@"%@\nTocca per copiare il log. Chiudi e riapri l'app per una nuova sessione.",reason?:@"Sessione terminata."];
}
-(void)copyDiagnostics:(UIGestureRecognizer *)gesture {
 if([gesture isKindOfClass:UILongPressGestureRecognizer.class] && gesture.state!=UIGestureRecognizerStateBegan)return;
 if(!self.saveURL)return;
 NSMutableString *report=[NSMutableString stringWithString:@"USM mobile diagnostic\n"];
 for(NSString *name in @[@"launch-state.txt",@"launch-state-previous.txt",@"diagnostic-stall.txt",@"diagnostic-stall-previous.txt",@"diagnostic.txt",@"diagnostic-previous.txt"]){
  NSURL *file=[self.saveURL URLByAppendingPathComponent:name];
  NSString *s=[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:nil];
  if(!s.length)continue;
  if(s.length>32000)s=[s substringFromIndex:s.length-32000];
  [report appendFormat:@"\n--- %@ ---\n%@\n",name,s];
 }
 if(report.length<=22)return;
 UIPasteboard.generalPasteboard.string=report;
 NSString *old=self.status.text;BOOL wasHidden=self.status.hidden;
 self.status.text=@"Log copiato";self.status.hidden=NO;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.2*NSEC_PER_SEC)),dispatch_get_main_queue(),^{self.status.text=old;self.status.hidden=self.ended?NO:wasHidden;});
}
-(void)launchPhase:(NSString*)phase{
 if(!self.saveURL)return;
 NSString*s=[NSString stringWithFormat:@"%.3f %@\n",NSDate.date.timeIntervalSince1970,phase];
 [s writeToURL:[self.saveURL URLByAppendingPathComponent:@"launch-state.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
-(void)startIfReady {
 if(!self.appeared||!self.view.window||self.started||self.starting||self.ended||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 [self.view layoutIfNeeded];
 CGSize b=self.surface.bounds.size;
 if(!isfinite(b.width)||!isfinite(b.height)||b.width<b.height||b.height<90){
  if(self.geometryRetries>=40){[self showError:@"Schermo non pronto. Riapri in orizzontale."];return;}
  if(!self.geometryPending){self.geometryPending=YES;self.geometryRetries++;
   __weak USMController*weakSelf=self;
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.05*NSEC_PER_SEC)),dispatch_get_main_queue(),^{USMController*c=weakSelf;if(c){c.geometryPending=NO;[c startIfReady];}});
  }
  return;
 }
 self.starting=YES;
 NSFileManager *fm=NSFileManager.defaultManager;
 NSURL *game=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"game" isDirectory:YES];
 NSURL *exe=[game URLByAppendingPathComponent:@"USM.exe"];
 BOOL directory=NO;NSURL *data=[game URLByAppendingPathComponent:@"Data" isDirectory:YES];
 if(![fm fileExistsAtPath:exe.path]||![fm fileExistsAtPath:data.path isDirectory:&directory]||!directory){[self showError:@"Risorse del gioco incomplete."];return;}
 NSError *error=nil;NSURL *base=[fm URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appropriateForURL:nil create:YES error:&error];
 NSURL *save=[base URLByAppendingPathComponent:@"USM" isDirectory:YES];
 if(!base||![fm createDirectoryAtURL:save withIntermediateDirectories:YES attributes:nil error:&error]){[self showError:@"Impossibile creare i salvataggi."];return;}
 self.saveURL=save;
 NSURL*launch=[save URLByAppendingPathComponent:@"launch-state.txt"];
 NSURL*previous=[save URLByAppendingPathComponent:@"launch-state-previous.txt"];
 if([fm fileExistsAtPath:launch.path]){[fm removeItemAtURL:previous error:nil];[fm moveItemAtURL:launch toURL:previous error:nil];}
 [self launchPhase:@"prestart"];
#ifdef USM_UPDATE_ENABLED
 self.updates=[[USMUpdateCoordinator alloc]initWithController:self support:base];
 [self launchPhase:@"updater-ready"];
 __weak USMController *weakSelf=self;
 self.updateTimer=[NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer*t){USMController*c=weakSelf;if(!c){[t invalidate];return;}[c.updates syncTitle:c.playing&&!c.ended&&usm_update_title_visible()];}];
#endif
 NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
 NSInteger prior=[defaults objectForKey:@"USMVisualPreset"]?[defaults integerForKey:@"USMVisualPreset"]:USM_VISUAL_RESTORED;
 NSInteger p=USMSavedOption(save,@"visual_preset",3,prior);
 if(p<USM_VISUAL_ORIGINAL||p>USM_VISUAL_RESTORED_HD_SIGNS)p=USM_VISUAL_RESTORED;
 if(!usm_visual_preset_select((USMVisualPreset)p)){[self showError:@"Impossibile selezionare lo stile grafico."];return;}
 [defaults setInteger:p forKey:@"USMVisualPreset"];
 [self launchPhase:@"visual-ready"];
 self.status.hidden=YES;self.surface.hidden=NO;self.touch.hidden=NO;[self.view layoutIfNeeded];
 int rw=0,rh=0;if(!USMRenderConfig(self.surface,save,&rw,&rh,&error)){[self showError:@"Impossibile configurare la risoluzione mobile."];return;}
 [self.touch setGuestCanvasWidth:rw height:rh];
 [self launchPhase:@"drawable-request"];
 usm_ios_gl_set_view(self.surface);usm_ios_gl_set_active(true);
 usm_ios_game_set_active(true,(float)UIScreen.mainScreen.maximumFramesPerSecond);
 BOOL ok=usm_ios_game_start(game.fileSystemRepresentation,save.fileSystemRepresentation,rw,rh);
 if(!ok){[self showError:@"Avvio non riuscito."];return;}
 self.started=YES;self.starting=NO;self.playing=YES;[self launchPhase:@"native-thread-created"];
}
-(void)pause {self.playing=NO;if(!self.started||self.ended)return;[self.touch resetInput];usm_ios_game_set_active(false,0);usm_ios_gl_set_active(false);}
-(void)resume {if(self.ended)return;if(!self.started){[self startIfReady];return;}usm_ios_gl_set_active(true);usm_ios_game_set_active(true,(float)UIScreen.mainScreen.maximumFramesPerSecond);self.playing=YES;}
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


