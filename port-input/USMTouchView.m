#import "USMTouchView.h"
#include "pad.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>

typedef struct { USMAction action; CGRect box; } Key;
typedef NS_ENUM(NSInteger, Role){RoleButton,RoleMove,RoleCamera};
@interface USMTouchToken : NSObject
@property(nonatomic) uint64_t ident;
@property(nonatomic) Role role;
@property(nonatomic) USMAction action;
@property(nonatomic) CGPoint anchor;
@end
@implementation USMTouchToken
@end
@interface USMTouchView () { Key keys[10]; NSUInteger keyCount; CGRect moveZone, cameraZone; CGPoint moveAnchor,moveKnob; CGFloat radius; NSMapTable<UITouch*,USMTouchToken*> *tokens; uint64_t nextID; uint64_t moveOwner,cameraOwner; }
@end
@implementation USMTouchView
- (instancetype)initWithFrame:(CGRect)frame {
 if((self=[super initWithFrame:frame])){
  self.opaque=NO;self.backgroundColor=UIColor.clearColor;self.multipleTouchEnabled=YES;tokens=[NSMapTable strongToStrongObjectsMapTable];nextID=1;
  [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(onInactive:) name:UIApplicationWillResignActiveNotification object:nil];
 }
 return self;
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];usm_pad_reset();}
- (void)onInactive:(NSNotification*)note{(void)note;[self resetInput];}
- (void)didMoveToWindow{[super didMoveToWindow];if(!self.window)[self resetInput];}
- (void)resetInput { [tokens removeAllObjects]; moveOwner=cameraOwner=0;moveKnob=CGPointZero;usm_pad_reset();[self setNeedsDisplay]; }
- (void)layoutSubviews {
 [super layoutSubviews];[self resetInput];CGRect b=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);if(CGRectIsEmpty(b))return;
 CGFloat l=CGRectGetMinX(b),r=CGRectGetMaxX(b),t=CGRectGetMinY(b),bot=CGRectGetMaxY(b),w=b.size.width,h=b.size.height;
 radius=MIN(60,MAX(36,h*.16));CGFloat s=MIN(62,MAX(43,h*.14)),g=7;
 void (^put)(USMAction,CGFloat,CGFloat,CGFloat)=^(USMAction a,CGFloat x,CGFloat y,CGFloat d){ if(self->keyCount<10) self->keys[self->keyCount++]=(Key){a,CGRectMake(x-d*.5,y-d*.5,d,d)};};keyCount=0;
 CGFloat right=r-s*.55-9,y=bot-s*.55-9;
 put(USM_JUMP,right,y,s);put(USM_PUNCH,right-s-g,y,s);put(USM_KICK,right,y-s-g,s);put(USM_ACTION,right-s-g,y-s-g,s);
 put(USM_SWING,right-2*(s+g),y,s);put(USM_ZIP,right-2*(s+g),y-s-g,s);
 CGFloat sm=MAX(37,s*.70);put(USM_PAUSE,r-sm*.55-6,t+sm*.60,sm);put(USM_MAP,l+sm*.55+6,t+sm*.60,sm);put(USM_CENTER,r-sm*1.65-12,t+sm*.60,sm);put(USM_OPTIONS,l+sm*1.65+12,t+sm*.60,sm);
 CGFloat split=l+w*.43;moveZone=CGRectMake(l,t+h*.34,split-l,h*.66);cameraZone=CGRectMake(split,t+h*.15,r-split,h*.85);
 moveAnchor=CGPointMake(l+radius+20,bot-radius-20);[self setNeedsDisplay];
}
static CGPoint vector(CGPoint p,CGPoint a,CGFloat rad){CGFloat x=(p.x-a.x)/rad,y=(a.y-p.y)/rad;CGFloat m=hypot(x,y);if(m>1){x/=m;y/=m;}return CGPointMake(x,y);}
- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev {
 (void)ev;for(UITouch *touch in touches){CGPoint p=[touch locationInView:self];USMTouchToken *v=[USMTouchToken new];v.ident=nextID++;BOOL hit=NO;
  for(NSUInteger i=0;i<keyCount;i++)if(CGRectContainsPoint(keys[i].box,p)){v.role=RoleButton;v.action=keys[i].action;usm_pad_button(v.ident,v.action,true);hit=YES;break;}
  if(!hit && !moveOwner && CGRectContainsPoint(moveZone,p)){v.role=RoleMove;v.anchor=p;moveAnchor=p;moveOwner=v.ident;usm_pad_stick(v.ident,0,0,0);hit=YES;}
  if(!hit && !cameraOwner && CGRectContainsPoint(cameraZone,p)){v.role=RoleCamera;v.anchor=p;cameraOwner=v.ident;usm_pad_stick(v.ident,1,0,0);hit=YES;}
  if(hit)[tokens setObject:v forKey:touch];
 }[self setNeedsDisplay];
}
- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev {
 (void)ev;for(UITouch *touch in touches){USMTouchToken *v=[tokens objectForKey:touch];if(!v||v.role==RoleButton)continue;CGPoint p=[touch locationInView:self],d=vector(p,v.anchor,radius);
  usm_pad_stick(v.ident,v.role==RoleMove?0:1,d.x,d.y);if(v.role==RoleMove)moveKnob=d;
 }[self setNeedsDisplay];
}
- (void)finish:(NSSet<UITouch*>*)touches {for(UITouch *touch in touches){USMTouchToken *v=[tokens objectForKey:touch];if(!v)continue;usm_pad_release(v.ident);if(v.ident==moveOwner){moveOwner=0;moveKnob=CGPointZero;}if(v.ident==cameraOwner)cameraOwner=0;[tokens removeObjectForKey:touch];}[self setNeedsDisplay];}
- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev{(void)ev;[self finish:touches];}
- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)ev{(void)ev;[self finish:touches];}
- (void)circle:(CGRect)frame active:(BOOL)active {UIBezierPath *path=[UIBezierPath bezierPathWithOvalInRect:frame];[[UIColor colorWithWhite:active?.65:.10 alpha:active?.65:.35] setFill];[path fill];[[UIColor colorWithWhite:1 alpha:active?.85:.45] setStroke];path.lineWidth=1.5;[path stroke];}
- (void)drawRect:(CGRect)rect {
 (void)rect;USMPad p=usm_pad_snapshot();(void)p;
 NSArray *labels=@[@"SALTO",@"AZIONE",@"PUGNO",@"CALCIO",@"ZIP",@"WEB",@"II",@"MAPPA",@"CENTRA",@"⚙"];
 for(NSUInteger i=0;i<keyCount;i++){Key k=keys[i];BOOL active=NO;for(USMTouchToken*v in tokens.objectEnumerator)if(v.role==RoleButton&&v.action==k.action){active=YES;break;}[self circle:k.box active:active];NSString *s=labels[k.action];NSDictionary*attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:MAX(9,MIN(12,k.box.size.width*.21)) weight:UIFontWeightSemibold],NSForegroundColorAttributeName:UIColor.whiteColor};CGSize size=[s sizeWithAttributes:attrs];[s drawAtPoint:CGPointMake(CGRectGetMidX(k.box)-size.width/2,CGRectGetMidY(k.box)-size.height/2) withAttributes:attrs];}
 CGRect ring=CGRectMake(moveAnchor.x-radius,moveAnchor.y-radius,2*radius,2*radius);[self circle:ring active:moveOwner!=0];CGFloat k=radius*.42;CGPoint pnt=CGPointMake(moveAnchor.x+moveKnob.x*radius*.75,moveAnchor.y-moveKnob.y*radius*.75);[self circle:CGRectMake(pnt.x-k,pnt.y-k,2*k,2*k) active:moveOwner!=0];
}
@end
