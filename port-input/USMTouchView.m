#import "USMTouchView.h"
#include "pad.h"
#include "menu_layout.h"
#include "touch_layout.h"
#include "profile_keyboard.h"
extern bool usm_direct_menu_active(void);
extern bool usm_tutorial_pointer_active(void);
extern bool usm_loading_active(void);
extern bool usm_press_start_active(void);
extern bool usm_press_start_request(void);
extern bool usm_mini_hint_active(void);
extern float usm_mini_hint_left(void);
#include <time.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>

typedef struct { int action; CGRect box; } Key;
typedef NS_ENUM(NSInteger, Role){RoleStart,RoleEscape,RoleButton,RoleMove,RoleCamera,RoleMenu,RoleUiTap,RoleNativePointer,RoleProfileKeyboard};
@interface USMTouchToken : NSObject
@property(nonatomic) uint64_t ident,escapeTag;
@property(nonatomic) Role role;
@property(nonatomic) int action;
@property(nonatomic) CGPoint anchor;
@end
@implementation USMTouchToken
@end
@interface USMTouchView () <UIKeyInput> { Key keys[USM_UI_MAX_KEYS]; NSUInteger keyCount; CGRect moveZone, cameraZone; CGPoint moveAnchor,moveKnob; CGFloat radius; NSMapTable<UITouch*,USMTouchToken*> *tokens; uint64_t nextID; uint64_t moveOwner,cameraOwner; BOOL menuShown,directUI,loadingUI,modalUI,startUI; USMTouchMode contextMode; NSTimer *modeTimer; UIImpactFeedbackGenerator *feedback; NSArray *comicIcons; BOOL alternateBank,toolsOpen; uint32_t promptMask; uint64_t cameraLastMove; CGFloat guestWidth,guestHeight; CGRect nativeFallback, lastSafeLayout; BOOL didLayout; NSArray *qteIcons; uint64_t meterTag,lastTap; float needle; CGRect meterBox; unsigned gestureCue; }
@end
@implementation USMTouchView
- (instancetype)initWithFrame:(CGRect)frame {
 if((self=[super initWithFrame:frame])){
  self.opaque=NO;self.backgroundColor=UIColor.clearColor;self.multipleTouchEnabled=YES;tokens=[NSMapTable strongToStrongObjectsMapTable];nextID=1;guestWidth=1280;guestHeight=720;feedback=[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleLight];
  NSArray *names=@[@"jump",@"action",@"punch",@"kick",@"zip",@"swing",@"pause",@"map",@"center",@"options"];
  NSMutableArray *loaded=[NSMutableArray arrayWithCapacity:names.count];
  for(NSString *name in names){NSString *path=[NSBundle.mainBundle pathForResource:name ofType:@"png" inDirectory:@"touch-icons"];UIImage *im=path?[UIImage imageWithContentsOfFile:path]:nil;[loaded addObject:im?:NSNull.null];}
  comicIcons=[loaded copy];
  NSMutableArray *qte=[NSMutableArray arrayWithCapacity:6];
  for(NSString *name in @[@"qte-hand",@"qte-burst",@"qte-pulse",@"qte-arrow",@"qte-trail",@"qte-target"]){NSString *path=[NSBundle.mainBundle pathForResource:name ofType:@"png" inDirectory:@"touch-icons"];UIImage *im=path?[UIImage imageWithContentsOfFile:path]:nil;[qte addObject:im?:NSNull.null];}qteIcons=[qte copy];
  [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(onInactive:) name:UIApplicationWillResignActiveNotification object:nil];
 }
 return self;
}
- (NSUInteger)loadedComicIconCount{NSUInteger n=0;for(id im in comicIcons)if([im isKindOfClass:UIImage.class])n++;return n;}
- (NSUInteger)visibleActionCount{[self syncMenuMode];return menuShown?0:keyCount;}
- (void)dealloc{[modeTimer invalidate];[NSNotificationCenter.defaultCenter removeObserver:self];usm_pad_reset();}
- (void)onInactive:(NSNotification*)note{(void)note;[self resetInput];}
- (void)didMoveToWindow{[super didMoveToWindow];[modeTimer invalidate];modeTimer=nil;if(!self.window){[self resetInput];return;}__weak USMTouchView *weakSelf=self;modeTimer=[NSTimer scheduledTimerWithTimeInterval:0.033 repeats:YES block:^(NSTimer*t){USMTouchView *v=weakSelf;if(!v){[t invalidate];return;}[v syncMenuMode];}];}
static uint64_t touchNow(void){struct timespec t;if(clock_gettime(CLOCK_MONOTONIC,&t))return 0;return (uint64_t)t.tv_sec*1000000000ull+(uint64_t)t.tv_nsec;}
- (void)setGuestCanvasWidth:(int)width height:(int)height {if(width>0&&height>0){guestWidth=width;guestHeight=height;}}
- (BOOL)nativePointerPoint:(CGPoint)p clamp:(BOOL)clamp x:(float*)x y:(float*)y {CGRect b=self.bounds;return usm_native_map_point(b.origin.x,b.origin.y,b.size.width,b.size.height,guestWidth,guestHeight,p.x,p.y,clamp,x,y);}
- (BOOL)buttonIsHeld{for(USMTouchToken*v in tokens.objectEnumerator)if(v.role==RoleButton)return YES;return NO;}
- (void)rebuildKeys {
 CGRect b=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);keyCount=0;
 if(loadingUI||modalUI||startUI||(contextMode==USM_TOUCH_NATIVE_MENU&&directUI&&!toolsOpen))return;
 if(CGRectIsEmpty(b))return;
 USMUIKey layout[USM_UI_MAX_KEYS];
 size_t n=usm_ui_layout(layout,b.origin.x,b.origin.y,b.size.width,b.size.height,contextMode,alternateBank,toolsOpen,promptMask);
 for(size_t i=0;i<n;i++){
   // Verified original touch menus need no emulator action grid. Keep a discreet
   // Back/Tools escape route and reveal all raw fallback controls on request.
   if(contextMode==USM_TOUCH_NATIVE_MENU&&directUI&&!toolsOpen&&layout[i].action!=USM_PAUSE&&layout[i].action!=USM_UI_TOOLS)continue;
   keys[keyCount++]=(Key){layout[i].action,CGRectMake(layout[i].x,layout[i].y,layout[i].w,layout[i].h)};
 }
 [self setNeedsDisplay];
}
- (void)syncMenuMode{
 BOOL m=usm_pad_menu_is_open();USMTouchMode c=usm_pad_context_mode();
 BOOL loading=usm_loading_active(),modal=usm_tutorial_pointer_active(),start=usm_press_start_active();
 BOOL direct=c==USM_TOUCH_NATIVE_MENU&&(usm_direct_menu_active()||modal);
 if(m!=menuShown||c!=contextMode||loading!=loadingUI||modal!=modalUI||start!=startUI){
  menuShown=m;contextMode=c;directUI=direct;loadingUI=loading;modalUI=modal;startUI=start;
  for(USMTouchToken*v in tokens.objectEnumerator)usm_pad_cancel(v.ident);
  [tokens removeAllObjects];moveOwner=cameraOwner=0;moveKnob=CGPointZero;cameraLastMove=0;
  toolsOpen=NO;promptMask=0;[self rebuildKeys];
 }
 if(direct!=directUI&&tokens.count==0){directUI=direct;[self rebuildKeys];}
 if(self.isFirstResponder&&!usm_profile_active()){[self resignFirstResponder];usm_profile_clear_keys();}
 uint64_t now=touchNow();
 float level=0;uint64_t epoch=(!m&&c==USM_TOUCH_WORLD&&!toolsOpen&&[qteIcons[0] isKindOfClass:UIImage.class])?usm_pad_escape_target(&level):0;
 if(epoch!=meterTag||needle!=level){meterTag=epoch;needle=level;[self setNeedsDisplay];}
 if(meterTag)[self setNeedsDisplay];
 unsigned cue=(!m&&c==USM_TOUCH_WORLD&&!toolsOpen&&!meterTag)?usm_pad_gesture_hint_at(now):0;
 if(cue!=gestureCue||cue){gestureCue=cue;[self setNeedsDisplay];}
 uint32_t p=usm_pad_prompt_at(now);
 // Never move a hit target beneath a held finger; promote requested actions after releases.
 if(!menuShown&&p!=promptMask&&![self buttonIsHeld]){promptMask=p;[self rebuildKeys];}
}
- (CGRect)menuCanvas{CGFloat w=self.bounds.size.width,h=self.bounds.size.height;CGFloat q=MIN(w/USM_MENU_WIDTH,h/USM_MENU_HEIGHT);return CGRectMake((w-USM_MENU_WIDTH*q)/2,(h-USM_MENU_HEIGHT*q)/2,USM_MENU_WIDTH*q,USM_MENU_HEIGHT*q);}
- (void)resetTouchGeometry { [tokens removeAllObjects];moveOwner=cameraOwner=0;moveKnob=CGPointZero;cameraLastMove=0;toolsOpen=NO;promptMask=0;usm_pad_reset(); }
- (void)resetInput { if(self.isFirstResponder)[self resignFirstResponder];usm_profile_clear_keys();[self resetTouchGeometry];[self rebuildKeys]; }
- (void)layoutSubviews {
 [super layoutSubviews];CGRect b=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);if(CGRectIsEmpty(b))return;
 // UIKit may relayout to show the keyboard without changing any touch geometry.
 // Do not resign the active native profile keyboard or discard already queued keys.
 if(didLayout&&CGRectEqualToRect(lastSafeLayout,b))return;
 didLayout=YES;lastSafeLayout=b;[self resetTouchGeometry];
 if(self.isFirstResponder&&!usm_profile_active()){[self resignFirstResponder];usm_profile_clear_keys();}
 CGFloat l=CGRectGetMinX(b),r=CGRectGetMaxX(b),t=CGRectGetMinY(b),bot=CGRectGetMaxY(b),w=b.size.width,h=b.size.height;
 radius=MIN(52,MAX(36,h*.14));CGFloat split=l+w*.50;
 moveZone=CGRectMake(l,t+h*.29,split-l,h*.71);cameraZone=CGRectMake(split,t,r-split,h);
 moveAnchor=CGPointMake(l+radius+12,bot-radius-12);nativeFallback=CGRectMake(l+4,bot-68,64,64);[self rebuildKeys];
}
static CGPoint vector(CGPoint p,CGPoint a,CGFloat rad){CGFloat x=(p.x-a.x)/rad,y=(a.y-p.y)/rad;CGFloat m=hypot(x,y);if(m>1){x/=m;y/=m;}return CGPointMake(x,y);}
- (CGRect)escapeBox {
 CGRect safe=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);
 for(int i=0;i<6;i++){
  CGFloat x=CGRectGetMinX(safe)+CGRectGetWidth(safe)*(.70-.08*(i%3));
  CGFloat y=CGRectGetMinY(safe)+CGRectGetHeight(safe)*(i<3?.40:.59);
  CGRect b=CGRectMake(x-40,y-40,80,80);BOOL ok=CGRectContainsRect(safe,b);
  for(NSUInteger j=0;j<keyCount;j++)if(CGRectIntersectsRect(keys[j].box,CGRectInset(b,-6,-6)))ok=NO;
  if(ok)return b;
 }return CGRectZero;
}
- (BOOL)insideEscape:(CGPoint)p {return meterTag&&!CGRectIsEmpty(meterBox)&&hypot(p.x-CGRectGetMidX(meterBox),p.y-CGRectGetMidY(meterBox))<=40;}
- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev {
 (void)ev;[self syncMenuMode];if(loadingUI)return;for(UITouch *touch in touches){CGPoint p=[touch locationInView:self];USMTouchToken *v=[USMTouchToken new];v.ident=nextID++;BOOL hit=NO;
  if(startUI){v.role=RoleStart;v.anchor=p;[tokens setObject:v forKey:touch];continue;}
  if(menuShown){if(CGRectContainsPoint([self menuCanvas],p)){v.role=RoleMenu;v.anchor=p;[tokens setObject:v forKey:touch];}continue;}
  if([self insideEscape:p]){v.role=RoleEscape;v.escapeTag=meterTag;v.anchor=p;[tokens setObject:v forKey:touch];continue;}
  for(NSUInteger i=0;i<keyCount;i++)if(CGRectContainsPoint(keys[i].box,p)){
    int a=keys[i].action;
    if(a>=USM_ACTION_COUNT){v.role=RoleUiTap;v.action=a;v.anchor=p;hit=YES;break;}
    if(!usm_pad_action_allowed(contextMode,(USMAction)a))continue;
    v.role=RoleButton;v.action=a;usm_pad_button(v.ident,(USMAction)a,true);
    if(usm_pad_haptics_enabled()&&v.action<=USM_SWING){[feedback impactOccurred];[feedback prepare];}hit=YES;break;
  }
  if(!hit&&contextMode==USM_TOUCH_NATIVE_MENU&&usm_profile_active()){
    float x=0,y=0;
    if([self nativePointerPoint:p clamp:NO x:&x y:&y]&&usm_profile_keyboard_hit(x,y)){
     v.role=RoleProfileKeyboard;v.anchor=p;[tokens setObject:v forKey:touch];continue;
    }
    if(self.isFirstResponder)[self resignFirstResponder];
  }
  if(!hit&&contextMode==USM_TOUCH_NATIVE_MENU&&((directUI&&!toolsOpen)||!CGRectContainsPoint(nativeFallback,p))){
    float x=0,y=0;
    if([self nativePointerPoint:p clamp:NO x:&x y:&y]&&usm_pad_native_pointer_begin(v.ident,x,y,(uint32_t)(touchNow()/1000000ull))){v.role=RoleNativePointer;v.anchor=p;[tokens setObject:v forKey:touch];}
    continue; // direct native menu touch: never send a gameplay stick on the same finger.
  }
  if(!hit && !moveOwner && usm_pad_stick_allowed(contextMode,0) && CGRectContainsPoint(moveZone,p)){v.role=RoleMove;v.anchor=p;moveAnchor=p;moveOwner=v.ident;usm_pad_stick(v.ident,0,0,0);hit=YES;}
  if(!hit && !cameraOwner && usm_pad_stick_allowed(contextMode,1) && CGRectContainsPoint(cameraZone,p)){v.role=RoleCamera;v.anchor=p;cameraOwner=v.ident;usm_pad_camera_begin(v.ident);hit=YES;}
  if(hit)[tokens setObject:v forKey:touch];
 }[self setNeedsDisplay];
}
- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev {
 (void)ev;[self syncMenuMode];for(UITouch *touch in touches){USMTouchToken *v=[tokens objectForKey:touch];if(!v||v.role==RoleStart||v.role==RoleButton||v.role==RoleMenu||v.role==RoleUiTap||v.role==RoleProfileKeyboard)continue;CGPoint p=[touch locationInView:self];
  if(v.role==RoleEscape){if(![self insideEscape:p])v.escapeTag=0;continue;}
  if(v.role==RoleNativePointer){float x=0,y=0;if([self nativePointerPoint:p clamp:YES x:&x y:&y])usm_pad_native_pointer_move(v.ident,x,y,(uint32_t)(touchNow()/1000000ull));continue;}
  if(v.role==RoleMove){CGPoint d=vector(p,v.anchor,radius);usm_pad_stick(v.ident,0,d.x,d.y);moveKnob=d;}
  else {CGPoint d=CGPointMake(p.x-v.anchor.x,v.anchor.y-p.y);v.anchor=p;usm_pad_camera_delta(v.ident,d.x,d.y,touchNow());}
 }[self setNeedsDisplay];
}
- (void)finish:(NSSet<UITouch*>*)touches commit:(BOOL)commit {
 [self syncMenuMode];BOOL rebuild=NO;
 for(UITouch *touch in touches){
  USMTouchToken *v=[tokens objectForKey:touch];if(!v)continue;
  if(v.role==RoleEscape&&commit&&v.escapeTag==meterTag&&[self insideEscape:[touch locationInView:self]]&&usm_pad_escape_tap(v.escapeTag)){lastTap=touchNow();if(usm_pad_haptics_enabled()){[feedback impactOccurred];[feedback prepare];}}
  if(v.role==RoleStart&&commit&&startUI){CGPoint p=[touch locationInView:self];if(hypot(p.x-v.anchor.x,p.y-v.anchor.y)<30)usm_press_start_request();}
  if(v.role==RoleCamera){
   if(commit){CGPoint p=[touch locationInView:self];usm_pad_camera_delta(v.ident,p.x-v.anchor.x,v.anchor.y-p.y,touchNow());}
   usm_pad_camera_end(v.ident,commit);
  }
  if(v.role==RoleMenu&&commit&&usm_pad_menu_is_open()){
   CGRect c=[self menuCanvas];CGPoint p=[touch locationInView:self];CGFloat dy=p.y-v.anchor.y,dx=p.x-v.anchor.x;
   int scroll=fabs(dy)>30&&fabs(dy)>fabs(dx)?(int)MAX(-8,MIN(8,lround(-dy/35))):0;
   if(CGRectContainsPoint(c,p)&&(scroll||hypot(dx,dy)<20))usm_pad_menu_enqueue((p.x-c.origin.x)/c.size.width,(p.y-c.origin.y)/c.size.height,scroll);
  }
  if(v.role==RoleProfileKeyboard&&commit&&usm_profile_active()){
   float x=0,y=0;if([self nativePointerPoint:[touch locationInView:self] clamp:NO x:&x y:&y]&&usm_profile_keyboard_hit(x,y))[self becomeFirstResponder];
  }
  if(v.role==RoleNativePointer){float x=0,y=0;BOOL inside=[self nativePointerPoint:[touch locationInView:self] clamp:NO x:&x y:&y];usm_pad_native_pointer_finish(v.ident,x,y,commit&&inside,(uint32_t)(touchNow()/1000000ull));}
  if(v.role==RoleUiTap&&commit){
   CGPoint p=[touch locationInView:self];BOOL inside=NO;
   for(NSUInteger i=0;i<keyCount;i++)if(keys[i].action==v.action&&CGRectContainsPoint(keys[i].box,p)){inside=YES;break;}
   if(inside){
    if(v.action==USM_UI_BANK)alternateBank=!alternateBank;
    else if(v.action==USM_UI_TOOLS)toolsOpen=!toolsOpen;
    rebuild=YES;
   }
  }
  if(v.role==RoleButton&&(v.action==USM_MAP||v.action==USM_CENTER||v.action==USM_OPTIONS)){toolsOpen=NO;rebuild=YES;}
  if(commit)usm_pad_release(v.ident);else usm_pad_cancel(v.ident);
  if(v.ident==moveOwner){moveOwner=0;moveKnob=CGPointZero;}
  if(v.ident==cameraOwner){cameraOwner=0;cameraLastMove=0;}
  [tokens removeObjectForKey:touch];
 }
 if(rebuild)[self rebuildKeys];[self syncMenuMode];[self setNeedsDisplay];
}
- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev{(void)ev;[self finish:touches commit:YES];}
- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev{(void)ev;[self finish:touches commit:NO];}
- (void)circle:(CGRect)frame active:(BOOL)active {UIBezierPath *path=[UIBezierPath bezierPathWithOvalInRect:frame];[[UIColor colorWithWhite:active?.65:.10 alpha:active?.65:.35] setFill];[path fill];[[UIColor colorWithWhite:1 alpha:active?.85:.45] setStroke];path.lineWidth=1.5;[path stroke];}
// The original profile receives real native WM_KEYUP messages. The UIKit keyboard
// never owns a replacement profile or private name string.
- (BOOL)canBecomeFirstResponder{return usm_profile_active();}
- (BOOL)hasText{return YES;}
- (UIKeyboardType)keyboardType{return UIKeyboardTypeASCIICapable;}
- (UIReturnKeyType)returnKeyType{return UIReturnKeyDone;}
- (UITextAutocorrectionType)autocorrectionType{return UITextAutocorrectionTypeNo;}
- (UITextAutocapitalizationType)autocapitalizationType{return UITextAutocapitalizationTypeAllCharacters;}
- (UITextSpellCheckingType)spellCheckingType{return UITextSpellCheckingTypeNo;}
- (void)insertText:(NSString*)text{
 if(!usm_profile_active())return;
 NSUInteger n=MIN(text.length,8u);
 for(NSUInteger i=0;i<n;i++){
  unichar c=[text characterAtIndex:i];
  if(c=='\n'||c=='\r'){[self resignFirstResponder];break;}
  if(usm_profile_key_valid(c))usm_profile_key_enqueue(c);
 }
}
- (void)deleteBackward{if(usm_profile_active())usm_profile_key_enqueue(8);}
/* Short contextual teaching cues use the approved artwork; input and success
   are controlled solely by the original action. Not a simulated QTE meter. */
- (void)drawGestureCue {
 if(!gestureCue||meterTag||contextMode!=USM_TOUCH_WORLD||menuShown||toolsOpen)return;
 int action=-1;unsigned sprite=0;BOOL lateral=NO;
 switch(gestureCue){case 2:action=USM_JUMP;break;case 3:action=USM_ZIP;break;case 4:action=USM_SWING;break;case 5:lateral=YES;sprite=3;break;case 6:action=USM_PUNCH;sprite=4;break;case 7:action=USM_ACTION;sprite=1;break;default:return;}
 CGRect safe=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);CGPoint p=CGPointZero;BOOL found=NO;
 if(lateral){p=CGPointMake(CGRectGetMinX(safe)+100,CGRectGetMaxY(safe)-88);found=YES;}
 else for(NSUInteger i=0;i<keyCount;i++)if(keys[i].action==action){p=CGPointMake(CGRectGetMinX(keys[i].box)-26,CGRectGetMidY(keys[i].box));found=YES;break;}
 if(!found)return;
 double phase=fmod(touchNow()/1000000000.,1.2)/1.2;CGFloat opacity=.50+.32*sin(M_PI*phase);CGFloat shift=lateral?20*(phase-.5):0;
 id art=qteIcons[sprite];if([art isKindOfClass:UIImage.class])[(UIImage*)art drawInRect:CGRectMake(p.x-20+shift,p.y-20,40,40) blendMode:kCGBlendModeNormal alpha:opacity];
}
- (void)drawRect:(CGRect)rect {
 (void)rect;if(menuShown||loadingUI||modalUI||startUI||(contextMode==USM_TOUCH_NATIVE_MENU&&directUI&&!toolsOpen))return;
 meterBox=meterTag?[self escapeBox]:CGRectZero;
 if(!CGRectIsEmpty(meterBox)){
  CGPoint center=CGPointMake(CGRectGetMidX(meterBox),CGRectGetMidY(meterBox));
  UIBezierPath *track=[UIBezierPath bezierPathWithArcCenter:center radius:35 startAngle:-M_PI_2 endAngle:3*M_PI_2 clockwise:YES];
  [[UIColor colorWithWhite:.025 alpha:.80] setStroke];track.lineWidth=7;[track stroke];
  UIBezierPath *fill=[UIBezierPath bezierPathWithArcCenter:center radius:35 startAngle:-M_PI_2 endAngle:-M_PI_2+2*M_PI*MAX(0,MIN(1,needle)) clockwise:YES];[[UIColor colorWithRed:.98 green:.79 blue:.17 alpha:1] setStroke];fill.lineWidth=5;[fill stroke];
  uint64_t now=touchNow();CGFloat phase=(lastTap&&now>=lastTap)?MIN(1.,(now-lastTap)/210000000.):1.;
  id pulse=qteIcons[2];if([pulse isKindOfClass:UIImage.class])[(UIImage*)pulse drawInRect:CGRectMake(center.x-26,center.y-26,52,52) blendMode:kCGBlendModeNormal alpha:.9];
  id burst=qteIcons[1];if(phase<1&&[burst isKindOfClass:UIImage.class]){CGFloat z=30+20*phase;[(UIImage*)burst drawInRect:CGRectMake(center.x-z/2,center.y-z/2,z,z) blendMode:kCGBlendModeNormal alpha:1-phase];}
  id hand=qteIcons[0];CGFloat bump=phase<1?sin(M_PI*phase)*3:0;[(UIImage*)hand drawInRect:CGRectMake(center.x-10,center.y-43-bump,48,48) blendMode:kCGBlendModeNormal alpha:.96];
 }

 NSArray *icons=@[@"arrow.up",@"hand.tap.fill",@"hand.raised.fingers.spread.fill",@"figure.kickboxing",@"bolt.fill",@"point.topleft.down.to.point.bottomright.curvepath.fill",@"pause.fill",@"map.fill",@"scope",@"gearshape.fill"];
 NSArray *fallback=@[@"↑",@"A",@"P",@"K",@"Z",@"W",@"Ⅱ",@"M",@"◎",@"⚙"];
 for(NSUInteger i=0;i<keyCount;i++){
  Key k=keys[i];BOOL ui=k.action>=USM_ACTION_COUNT;
  if(!ui&&!usm_pad_action_allowed(contextMode,(USMAction)k.action))continue;
  BOOL active=NO;for(USMTouchToken*v in tokens.objectEnumerator)if((v.role==RoleButton||v.role==RoleUiTap)&&v.action==k.action){active=YES;break;}
  if(k.action==USM_UI_BANK){
   // Minimal local bank affordance; the actual move icons remain the approved artwork.
   NSString *s=alternateBank?@"‹":@"›";
   NSDictionary *attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:30 weight:UIFontWeightSemibold],NSForegroundColorAttributeName:[UIColor colorWithWhite:1 alpha:active?.9:.55]};
   CGSize z=[s sizeWithAttributes:attrs];[s drawAtPoint:CGPointMake(CGRectGetMidX(k.box)-z.width/2,CGRectGetMidY(k.box)-z.height/2) withAttributes:attrs];continue;
  }
  int a=k.action==USM_UI_TOOLS?USM_OPTIONS:k.action;
  if(a<0||a>=10)continue;
  BOOL hinted=contextMode==USM_TOUCH_WORLD&&((promptMask&(1u<<a))!=0);
  CGFloat opacity=active?1:hinted?.96:a>=USM_PAUSE?.62:.72;
  CGFloat d=k.box.size.width*(a>=USM_PAUSE?.64:.76);
  CGRect ink=CGRectMake(CGRectGetMidX(k.box)-d/2,CGRectGetMidY(k.box)-d/2,d,d);
  if(active)[self circle:CGRectInset(k.box,5,5) active:YES];
  id custom=comicIcons[a];
  if([custom isKindOfClass:UIImage.class]){[(UIImage *)custom drawInRect:ink blendMode:kCGBlendModeNormal alpha:opacity];continue;}
  UIImageSymbolConfiguration *cfg=[UIImageSymbolConfiguration configurationWithPointSize:d*.7 weight:UIImageSymbolWeightSemibold];
  UIImage *sym=[[UIImage systemImageNamed:icons[a] withConfiguration:cfg] imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
  if(sym){[sym drawInRect:ink blendMode:kCGBlendModeNormal alpha:opacity];}
  else {NSString *s=fallback[a];NSDictionary*attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:d*.65 weight:UIFontWeightSemibold],NSForegroundColorAttributeName:[UIColor colorWithWhite:1 alpha:opacity]};CGSize z=[s sizeWithAttributes:attrs];[s drawAtPoint:CGPointMake(CGRectGetMidX(k.box)-z.width/2,CGRectGetMidY(k.box)-z.height/2) withAttributes:attrs];}
 }
 [self drawGestureCue];
 if(!usm_pad_stick_allowed(contextMode,0)||(contextMode==USM_TOUCH_NATIVE_MENU&&directUI&&!toolsOpen))return;
 if(moveOwner){
  CGPoint inkAnchor=moveAnchor;
  if(usm_mini_hint_active()){CGFloat edge=self.bounds.origin.x+self.bounds.size.width*usm_mini_hint_left();CGRect safe=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);inkAnchor.x=MAX(CGRectGetMinX(safe)+radius+2,MIN(inkAnchor.x,edge-radius-8));}
  CGRect ring=CGRectMake(inkAnchor.x-radius,inkAnchor.y-radius,2*radius,2*radius);[self circle:ring active:NO];
  CGFloat k=radius*.38;CGPoint pnt=CGPointMake(inkAnchor.x+moveKnob.x*radius*.75,inkAnchor.y-moveKnob.y*radius*.75);
  [self circle:CGRectMake(pnt.x-k,pnt.y-k,2*k,2*k) active:YES];
 }else{
  // A small idle movement hint; the larger ring appears only under the player's thumb.
  CGRect b=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);CGPoint p=CGPointMake(CGRectGetMinX(b)+36,CGRectGetMaxY(b)-36);
  UIBezierPath* dot=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(p.x-12,p.y-12,24,24)];
  [[UIColor colorWithWhite:1 alpha:.22] setStroke];dot.lineWidth=1.5;[dot stroke];
 }
}
@end


