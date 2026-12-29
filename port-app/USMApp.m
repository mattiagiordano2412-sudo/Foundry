#import <UIKit/UIKit.h>
#import "USMGLSurface.h"
#import "USMTouchView.h"
#include "ios_platform_api.h"
#include "mod_preset.h"

@interface USMController : UIViewController
@property(nonatomic,strong) USMGLView *surface;
@property(nonatomic,strong) USMTouchView *touch;
@property(nonatomic,strong) UIStackView *launcher;
@property(nonatomic,strong) UISegmentedControl *presets;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic) BOOL started;
@property(nonatomic) BOOL ended;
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
 UILabel *title=[UILabel new];title.text=@"ULTIMATE SPIDER-MAN";title.textColor=UIColor.whiteColor;title.font=[UIFont systemFontOfSize:25 weight:UIFontWeightHeavy];title.textAlignment=NSTextAlignmentCenter;
 UILabel *caption=[UILabel new];caption.text=@"Stile grafico";caption.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];caption.textColor=[UIColor colorWithWhite:.8 alpha:1];caption.textAlignment=NSTextAlignmentCenter;
 self.presets=[[UISegmentedControl alloc]initWithItems:@[@"Originale",@"Restaurato",@"Fumetto"]];
 NSInteger saved=[NSUserDefaults.standardUserDefaults objectForKey:@"USMVisualPreset"]?[NSUserDefaults.standardUserDefaults integerForKey:@"USMVisualPreset"]:1;
 self.presets.selectedSegmentIndex=MAX(0,MIN(2,saved));
 self.presets.selectedSegmentTintColor=[UIColor colorWithRed:.87 green:.15 blue:.19 alpha:1];
 self.presets.backgroundColor=[UIColor colorWithWhite:.18 alpha:1];[self.presets setTitleTextAttributes:@{NSForegroundColorAttributeName:UIColor.whiteColor,NSFontAttributeName:[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold]} forState:UIControlStateNormal];[self.presets.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;
 UIButton *play=[UIButton buttonWithType:UIButtonTypeSystem];[play setTitle:@"Gioca" forState:UIControlStateNormal];[play setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];play.titleLabel.font=[UIFont systemFontOfSize:20 weight:UIFontWeightBold];play.backgroundColor=[UIColor colorWithRed:.87 green:.15 blue:.19 alpha:1];play.layer.cornerRadius=10;[play.heightAnchor constraintEqualToConstant:52].active=YES;[play addTarget:self action:@selector(startGame) forControlEvents:UIControlEventTouchUpInside];
 self.status=[UILabel new];self.status.textColor=[UIColor colorWithWhite:.8 alpha:1];self.status.font=[UIFont systemFontOfSize:15];self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=0;
 self.launcher=[[UIStackView alloc]initWithArrangedSubviews:@[title,caption,self.presets,play,self.status]];
 self.launcher.axis=UILayoutConstraintAxisVertical;self.launcher.spacing=12;self.launcher.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.launcher];
 UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[[self.launcher.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],[self.launcher.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],[self.launcher.widthAnchor constraintLessThanOrEqualToConstant:410],[self.launcher.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-32],[self.launcher.widthAnchor constraintGreaterThanOrEqualToConstant:280]]];
}
-(void)startGame {
 if(self.started||self.ended)return;
 NSFileManager *fm=NSFileManager.defaultManager;
 NSURL *game=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"game" isDirectory:YES];
 NSURL *exe=[game URLByAppendingPathComponent:@"USM.exe"];
 BOOL directory=NO;NSURL *data=[game URLByAppendingPathComponent:@"Data" isDirectory:YES];
 if(![fm fileExistsAtPath:exe.path]||![fm fileExistsAtPath:data.path isDirectory:&directory]||!directory){self.status.text=@"Risorse del gioco incomplete.";return;}
 NSError *error=nil;NSURL *base=[fm URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appropriateForURL:nil create:YES error:&error];
 NSURL *save=[base URLByAppendingPathComponent:@"USM" isDirectory:YES];
 if(!base||![fm createDirectoryAtURL:save withIntermediateDirectories:YES attributes:nil error:&error]){self.status.text=@"Impossibile creare i salvataggi.";return;}
 NSInteger p=self.presets.selectedSegmentIndex;
 if(!usm_visual_preset_select((USMVisualPreset)p)){self.status.text=@"Preset non valido.";return;}
 [NSUserDefaults.standardUserDefaults setInteger:p forKey:@"USMVisualPreset"];
 self.launcher.hidden=YES;self.surface.hidden=NO;self.touch.hidden=NO;[self.view layoutIfNeeded];
 usm_ios_gl_set_view(self.surface);usm_ios_gl_set_active(true);
 usm_ios_game_set_active(true,(float)UIScreen.mainScreen.maximumFramesPerSecond);
 BOOL ok=usm_ios_game_start(game.fileSystemRepresentation,save.fileSystemRepresentation,1280,720);
 if(!ok){self.surface.hidden=YES;self.touch.hidden=YES;self.launcher.hidden=NO;self.status.text=@"Avvio non riuscito.";usm_ios_gl_set_active(false);usm_ios_game_set_active(false,0);return;}
 self.started=YES;
}
-(void)pause {if(!self.started||self.ended)return;[self.touch resetInput];usm_ios_game_set_active(false,0);usm_ios_gl_set_active(false);}
-(void)resume {if(!self.started||self.ended)return;usm_ios_gl_set_active(true);usm_ios_game_set_active(true,(float)UIScreen.mainScreen.maximumFramesPerSecond);}
-(void)endSession:(NSString*)reason {
 self.ended=YES;[self.touch resetInput];usm_ios_gl_set_active(false);self.touch.hidden=YES;self.surface.hidden=YES;self.launcher.hidden=NO;self.presets.enabled=NO;
 self.status.text=[NSString stringWithFormat:@"%@\nChiudi e riapri l'app per una nuova sessione.",reason?:@"Sessione terminata."];
}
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
