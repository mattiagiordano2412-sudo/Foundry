#import "USMTouchView.h"
#include "pad.h"
#include "menu_layout.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>

typedef struct { USMAction action; CGRect box; } Key;
typedef NS_ENUM(NSInteger, Role){RoleButton,RoleMove,RoleCamera,RoleMenu};
@interface USMTouchToken : NSObject
@property(nonatomic) uint64_t ident;
@property(nonatomic) Role role;
@property(nonatomic) USMAction action;
@property(nonatomic) CGPoint anchor;
@end
@implementation USMTouchToken
@end
@interface USMTouchView () { Key keys[10]; NSUInteger keyCount; CGRect moveZone, cameraZone; CGPoint moveAnchor,moveKnob; CGFloat radius; NSMapTable<UITouch*,USMTouchToken*> *tokens; uint64_t nextID; uint64_t moveOwner,cameraOwner; BOOL menuShown; USMTouchMode contextMode; NSTimer *modeTimer; UIImpactFeedbackGenerator *feedback; NSArray *comicIcons; }
@end
@implementation USMTouchView
- (instancetype)initWithFrame:(CGRect)frame {
 if((self=[super initWithFrame:frame])){
  self.opaque=NO;self.backgroundColor=UIColor.clearColor;self.multipleTouchEnabled=YES;tokens=[NSMapTable strongToStrongObjectsMapTable];nextID=1;feedback=[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleLight];
  NSArray *names=@[@"jump",@"action",@"punch",@"kick",@"zip",@"swing",@"pause",@"map",@"center",@"options"];
  NSMutableArray *loaded=[NSMutableArray arrayWithCapacity:names.count];
  for(NSString *name in names){NSString *path=[NSBundle.mainBundle pathForResource:name ofType:@"png" inDirectory:@"touch-icons"];UIImage *im=path?[UIImage imageWithContentsOfFile:path]:nil;[loaded addObject:im?:NSNull.null];}
  comicIcons=[loaded copy];
  [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(onInactive:) name:UIApplicationWillResignActiveNotification object:nil];
 }
 return self;
}
- (NSUInteger)loadedComicIconCount{NSUInteger n=0;for(id im in comicIcons)if([im isKindOfClass:UIImage.class])n++;return n;}
- (NSUInteger)visibleActionCount{[self syncMenuMode];if(menuShown)return 0;NSUInteger n=0;for(NSUInteger i=0;i<keyCount;i++)if(usm_pad_action_allowed(contextMode,keys[i].action))n++;return n;}
- (void)dealloc{[modeTimer invalidate];[NSNotificationCenter.defaultCenter removeObserver:self];usm_pad_reset();}
- (void)onInactive:(NSNotification*)note{(void)note;[self resetInput];}
- (void)didMoveToWindow{[super didMoveToWindow];[modeTimer invalidate];modeTimer=nil;if(!self.window){[self resetInput];return;}__weak USMTouchView *weakSelf=self;modeTimer=[NSTimer scheduledTimerWithTimeInterval:0.067 repeats:YES block:^(NSTimer*t){USMTouchView *v=weakSelf;if(!v){[t invalidate];return;}[v syncMenuMode];}];}
- (void)syncMenuMode{BOOL m=usm_pad_menu_is_open();USMTouchMode c=usm_pad_context_mode();if(m!=menuShown||c!=contextMode){menuShown=m;contextMode=c;for(USMTouchToken*v in tokens.objectEnumerator)usm_pad_release(v.ident);[tokens removeAllObjects];moveOwner=cameraOwner=0;moveKnob=CGPointZero;[self setNeedsDisplay];}}
- (CGRect)menuCanvas{CGFloat w=self.bounds.size.width,h=self.bounds.size.height;CGFloat q=MIN(w/USM_MENU_WIDTH,h/USM_MENU_HEIGHT);return CGRectMake((w-USM_MENU_WIDTH*q)/2,(h-USM_MENU_HEIGHT*q)/2,USM_MENU_WIDTH*q,USM_MENU_HEIGHT*q);}
- (void)resetInput { [tokens removeAllObjects]; moveOwner=cameraOwner=0;moveKnob=CGPointZero;usm_pad_reset();[self setNeedsDisplay]; }
- (void)layoutSubviews {
 [super layoutSubviews];[self resetInput];CGRect b=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);if(CGRectIsEmpty(b))return;
 CGFloat l=CGRectGetMinX(b),r=CGRectGetMaxX(b),t=CGRectGetMinY(b),bot=CGRectGetMaxY(b),w=b.size.width,h=b.size.height;
 radius=MIN(60,MAX(36,h*.16));CGFloat s=MIN(62,MAX(48,h*.14)),g=7;
 void (^put)(USMAction,CGFloat,CGFloat,CGFloat)=^(USMAction a,CGFloat x,CGFloat y,CGFloat d){ if(self->keyCount<10) self->keys[self->keyCount++]=(Key){a,CGRectMake(x-d*.5,y-d*.5,d,d)};};keyCount=0;
 CGFloat right=r-s*.55-9,y=bot-s*.55-9;
 put(USM_JUMP,right,y,s);put(USM_PUNCH,right-s-g,y,s);put(USM_KICK,right,y-s-g,s);put(USM_ACTION,right-s-g,y-s-g,s);
 put(USM_SWING,right-2*(s+g),y,s);put(USM_ZIP,right-2*(s+g),y-s-g,s);
 CGFloat sm=MAX(48,s*.76);put(USM_PAUSE,r-sm*.55-6,t+sm*.60,sm);put(USM_MAP,l+sm*.55+6,t+sm*.60,sm);put(USM_CENTER,r-sm*1.65-12,t+sm*.60,sm);put(USM_OPTIONS,l+sm*1.65+12,t+sm*.60,sm);
 CGFloat split=l+w*.43;moveZone=CGRectMake(l,t+h*.34,split-l,h*.66);cameraZone=CGRectMake(split,t+h*.15,r-split,h*.85);
 moveAnchor=CGPointMake(l+radius+20,bot-radius-20);[self setNeedsDisplay];
}
static CGPoint vector(CGPoint p,CGPoint a,CGFloat rad){CGFloat x=(p.x-a.x)/rad,y=(a.y-p.y)/rad;CGFloat m=hypot(x,y);if(m>1){x/=m;y/=m;}return CGPointMake(x,y);}
- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev {
 (void)ev;[self syncMenuMode];for(UITouch *touch in touches){CGPoint p=[touch locationInView:self];USMTouchToken *v=[USMTouchToken new];v.ident=nextID++;BOOL hit=NO;
  if(menuShown){if(CGRectContainsPoint([self menuCanvas],p)){v.role=RoleMenu;v.anchor=p;[tokens setObject:v forKey:touch];}continue;}
  for(NSUInteger i=0;i<keyCount;i++)if(usm_pad_action_allowed(contextMode,keys[i].action)&&CGRectContainsPoint(keys[i].box,p)){v.role=RoleButton;v.action=keys[i].action;usm_pad_button(v.ident,v.action,true);if(usm_pad_haptics_enabled()&&v.action<=USM_SWING){[feedback impactOccurred];[feedback prepare];}hit=YES;break;}
  if(!hit && !moveOwner && usm_pad_stick_allowed(contextMode,0) && CGRectContainsPoint(moveZone,p)){v.role=RoleMove;v.anchor=p;moveAnchor=p;moveOwner=v.ident;usm_pad_stick(v.ident,0,0,0);hit=YES;}
  if(!hit && !cameraOwner && usm_pad_stick_allowed(contextMode,1) && CGRectContainsPoint(cameraZone,p)){v.role=RoleCamera;v.anchor=p;cameraOwner=v.ident;usm_pad_stick(v.ident,1,0,0);hit=YES;}
  if(hit)[tokens setObject:v forKey:touch];
 }[self setNeedsDisplay];
}
- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev {
 (void)ev;[self syncMenuMode];for(UITouch *touch in touches){USMTouchToken *v=[tokens objectForKey:touch];if(!v||v.role==RoleButton||v.role==RoleMenu)continue;CGPoint p=[touch locationInView:self],d=vector(p,v.anchor,radius);
  usm_pad_stick(v.ident,v.role==RoleMove?0:1,d.x,d.y);if(v.role==RoleMove)moveKnob=d;
 }[self setNeedsDisplay];
}
- (void)finish:(NSSet<UITouch*>*)touches commit:(BOOL)commit {[self syncMenuMode];for(UITouch *touch in touches){USMTouchToken *v=[tokens objectForKey:touch];if(!v)continue;if(v.role==RoleMenu&&commit&&usm_pad_menu_is_open()){CGRect c=[self menuCanvas];CGPoint p=[touch locationInView:self];CGFloat dy=p.y-v.anchor.y,dx=p.x-v.anchor.x;int scroll=fabs(dy)>30&&fabs(dy)>fabs(dx)?(int)MAX(-8,MIN(8,lround(-dy/35))):0;if(CGRectContainsPoint(c,p)&&(scroll||hypot(dx,dy)<20))usm_pad_menu_enqueue((p.x-c.origin.x)/c.size.width,(p.y-c.origin.y)/c.size.height,scroll);}usm_pad_release(v.ident);if(v.ident==moveOwner){moveOwner=0;moveKnob=CGPointZero;}if(v.ident==cameraOwner)cameraOwner=0;[tokens removeObjectForKey:touch];}[self setNeedsDisplay];}
- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev{(void)ev;[self finish:touches commit:YES];}
- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev{(void)ev;[self finish:touches commit:NO];}
- (void)circle:(CGRect)frame active:(BOOL)active {UIBezierPath *path=[UIBezierPath bezierPathWithOvalInRect:frame];[[UIColor colorWithWhite:active?.65:.10 alpha:active?.65:.35] setFill];[path fill];[[UIColor colorWithWhite:1 alpha:active?.85:.45] setStroke];path.lineWidth=1.5;[path stroke];}
- (void)drawRect:(CGRect)rect {
 (void)rect;if(menuShown)return;
 // Generated comic art is cached once; native symbols remain a fallback for incomplete bundles.
 NSArray *icons=@[@"arrow.up",@"hand.tap.fill",@"hand.raised.fingers.spread.fill",@"figure.kickboxing",@"bolt.fill",@"point.topleft.down.to.point.bottomright.curvepath.fill",@"pause.fill",@"map.fill",@"scope",@"gearshape.fill"];
 NSArray *fallback=@[@"↑",@"A",@"P",@"K",@"Z",@"W",@"Ⅱ",@"M",@"◎",@"⚙"];
 for(NSUInteger i=0;i<keyCount;i++){Key k=keys[i];if(!usm_pad_action_allowed(contextMode,k.action))continue;BOOL active=NO;for(USMTouchToken*v in tokens.objectEnumerator)if(v.role==RoleButton&&v.action==k.action){active=YES;break;}
  id custom=comicIcons[k.action];if([custom isKindOfClass:UIImage.class]){CGFloat d=k.box.size.width*.83;if(active)[self circle:k.box active:YES];[(UIImage *)custom drawInRect:CGRectMake(CGRectGetMidX(k.box)-d/2,CGRectGetMidY(k.box)-d/2,d,d) blendMode:kCGBlendModeNormal alpha:active?1:.82];continue;}
  [self circle:k.box active:active];
  CGFloat isz=k.box.size.width*.47;UIImageSymbolConfiguration *cfg=[UIImageSymbolConfiguration configurationWithPointSize:isz weight:UIImageSymbolWeightSemibold];UIImage *symbol=[[UIImage systemImageNamed:icons[k.action] withConfiguration:cfg] imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];if(symbol){CGSize z=symbol.size;CGFloat fit=MIN(isz/z.width,isz/z.height);z=CGSizeMake(z.width*fit,z.height*fit);[symbol drawInRect:CGRectMake(CGRectGetMidX(k.box)-z.width/2,CGRectGetMidY(k.box)-z.height/2,z.width,z.height)];}
  else {NSString *s=fallback[k.action];NSDictionary*attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:isz weight:UIFontWeightSemibold],NSForegroundColorAttributeName:UIColor.whiteColor};CGSize size=[s sizeWithAttributes:attrs];[s drawAtPoint:CGPointMake(CGRectGetMidX(k.box)-size.width/2,CGRectGetMidY(k.box)-size.height/2) withAttributes:attrs];}}
 if(!usm_pad_stick_allowed(contextMode,0))return;
 CGRect ring=CGRectMake(moveAnchor.x-radius,moveAnchor.y-radius,2*radius,2*radius);[self circle:ring active:moveOwner!=0];CGFloat k=radius*.42;CGPoint pnt=CGPointMake(moveAnchor.x+moveKnob.x*radius*.75,moveAnchor.y-moveKnob.y*radius*.75);[self circle:CGRectMake(pnt.x-k,pnt.y-k,2*k,2*k) active:moveOwner!=0];
}
@end
