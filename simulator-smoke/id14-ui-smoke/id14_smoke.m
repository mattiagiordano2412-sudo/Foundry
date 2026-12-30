#import <UIKit/UIKit.h>
#import <Security/Security.h>
#include "USMTouchView.h"
#include "UpdateBadge.h"
#include "update_store.h"
#include "pad.h"
#include "logic_bridge.h"
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
/* Only synthetic context/engine signals. Real UIKit view, pad backend, signed
 * parser/store and badge implementation remain actual production sources. */
static bool direct,loading,modal,start;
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
bool usm_logic_live_context(int a,unsigned l,bool baseline,bool forced){(void)a;(void)l;(void)forced;return baseline;}
USMQTEPolicy usm_logic_qte_policy(int meter){(void)meter;return (USMQTEPolicy){-1,20,1200,48};}
bool usm_logic_qte_accept(USMQTEPolicy p,int d,int ms,bool inside){(void)p;(void)d;(void)ms;return inside;}
extern bool USMVerifySignedPackApple(const uint8_t*,size_t,const uint8_t*,size_t,void*);
@interface USMTouchView (ID14Probe)
-(NSArray<NSDictionary*>*)usmTestKeyBoxes;
-(NSInteger)usmTestHitAction:(CGPoint)p;
@end
@interface ProbeView: USMTouchView
@property(nonatomic) UIEdgeInsets fixtureInsets;
@end
@implementation ProbeView
-(UIEdgeInsets)safeAreaInsets{return self.fixtureInsets;}
@end
static void wr16(uint8_t*p,uint16_t x){p[0]=x;p[1]=x>>8;}
static void wr32(uint8_t*p,uint32_t x){p[0]=x;p[1]=x>>8;p[2]=x>>16;p[3]=x>>24;}
static NSData*makePack(SecKeyRef key,unsigned version,unsigned mode,bool invalid){
 const uint16_t a[]={4,124,100,75,1205,650,754,1100,100,0,1,0,0,1,2,3,4,2,7,0,1,9,2,4,0,0,0};
 const uint16_t b[]={3,130,130,90,1190,620,730,1075,120,2,1,1,2,0,1,3,4,2,8,1,8,7,2,4,0,0,0};
 uint8_t p[92]={0};memcpy(p,"USMDATA2",8);wr32(p+8,USM_UPDATE_ABI);wr32(p+12,version);wr32(p+16,1);wr32(p+20,14);wr32(p+24,64);
 memcpy(p+28,"UUI1",4);wr16(p+32,1);
 for(unsigned i=0;i<27;i++)wr16(p+36+2*i,(mode?b:a)[i]);if(invalid)wr16(p+28+44,1000);
 NSData*data=[NSData dataWithBytes:p length:sizeof p];CFErrorRef error=NULL;
 CFDataRef sig=SecKeyCreateSignature(key,kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256,(__bridge CFDataRef)data,&error);
 if(error)CFRelease(error);if(!sig)return nil;NSData*s=CFBridgingRelease(sig);if(s.length!=256)return nil;
 NSMutableData*result=[data mutableCopy];[result appendData:s];return result;
}
static bool has(NSArray*keys,int a){for(NSDictionary*k in keys)if([k[@"action"] intValue]==a)return true;return false;}
static BOOL geometry(ProbeView*v,NSArray*keys){
 CGRect safe=UIEdgeInsetsInsetRect(v.bounds,v.safeAreaInsets);
 for(NSUInteger i=0;i<keys.count;i++){NSDictionary*k=keys[i];CGRect b=[k[@"box"] CGRectValue];
  if(b.size.width<44||b.size.height<44||!CGRectContainsRect(safe,b)||[v usmTestHitAction:CGPointMake(CGRectGetMidX(b),CGRectGetMidY(b))]!=[k[@"action"] intValue])return NO;
  for(NSUInteger j=0;j<i;j++)if(CGRectIntersectsRect(b,[keys[j][@"box"] CGRectValue]))return NO;
 }return YES;
}
static BOOL inspectView(ProbeView*v,unsigned mode){
 usm_pad_menu_set_open(false);usm_pad_context_movie(false);usm_pad_context_scene(false,false);[v resetInput];
 NSArray*keys=[v usmTestKeyBoxes];BOOL ok=geometry(v,keys)&&!has(keys,USM_MAP)&&!has(keys,USM_CENTER)&&!has(keys,USM_OPTIONS);
 usm_pad_observe_swing(mode?0:1);keys=[v usmTestKeyBoxes];ok=ok&&geometry(v,keys)&&(mode?has(keys,USM_CENTER):has(keys,USM_MAP));
 usm_pad_observe_combat(true);keys=[v usmTestKeyBoxes];ok=ok&&geometry(v,keys)&&(mode?has(keys,USM_MAP):has(keys,USM_OPTIONS));
 usm_pad_escape_reader(1,0);usm_pad_escape_draw(2,.5f);keys=[v usmTestKeyBoxes];ok=ok&&!has(keys,USM_MAP)&&!has(keys,USM_CENTER)&&!has(keys,USM_OPTIONS);
 usm_pad_context_movie(true);keys=[v usmTestKeyBoxes];ok=ok&&keys.count==1&&has(keys,USM_PAUSE)&&geometry(v,keys);
 usm_pad_context_movie(false);direct=true;usm_pad_context_scene(true,false);ok=ok&&[v usmTestKeyBoxes].count==0;direct=false;usm_pad_context_scene(false,false);
 loading=true;ok=ok&&[v usmTestKeyBoxes].count==0;loading=false;start=true;ok=ok&&[v usmTestKeyBoxes].count==0;start=false;
 usm_pad_menu_set_open(true);ok=ok&&[v usmTestKeyBoxes].count==0;usm_pad_menu_set_open(false);return ok;
}
static BOOL badgeTest(UIView*parent){
 USMUpdateButton*b=[[USMUpdateButton alloc]initWithFrame:CGRectZero];[parent addSubview:b];
 [NSLayoutConstraint activateConstraints:@[[b.topAnchor constraintEqualToAnchor:parent.topAnchor],[b.leadingAnchor constraintEqualToAnchor:parent.leadingAnchor]]];[parent layoutIfNeeded];
 BOOL ok=b.bounds.size.width==44&&b.bounds.size.height==44;
 USMUpdateBadge badge={USM_UPDATE_AVAILABLE,0,0};[b refreshFromBadge:badge];ok=ok&&b.enabled&&[b.accessibilityValue isEqualToString:@"Disponibile"];
 badge=(USMUpdateBadge){USM_UPDATE_DOWNLOADING,0,0};ok=ok&&usm_update_badge_progress(&badge,50,100)&&!usm_update_badge_progress(&badge,49,100)&&!usm_update_badge_progress(&badge,51,101);[b refreshFromBadge:badge];ok=ok&&!b.enabled&&[b.accessibilityValue isEqualToString:@"50%"];
 badge.state=USM_UPDATE_STAGED;[b refreshFromBadge:badge];ok=ok&&b.enabled&&[b.accessibilityValue isEqualToString:@"Pronto al riavvio"];
 badge.state=USM_UPDATE_CURRENT;[b refreshFromBadge:badge];ok=ok&&!b.enabled&&[b.accessibilityValue isEqualToString:@"Aggiornato"];
 badge.state=USM_UPDATE_FAILED;[b refreshFromBadge:badge];ok=ok&&b.enabled&&[b.accessibilityValue isEqualToString:@"Riprova"];[b removeFromSuperview];return ok;
}
@interface ProbeDelegate:UIResponder<UIApplicationDelegate>
@property(nonatomic,strong) UIWindow*window;
@end
@implementation ProbeDelegate
-(BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)opts{
 (void)app;(void)opts;self.window=[[UIWindow alloc]initWithFrame:UIScreen.mainScreen.bounds];UIViewController*vc=[UIViewController new];self.window.rootViewController=vc;[self.window makeKeyAndVisible];
 dispatch_async(dispatch_get_main_queue(),^{
  NSDictionary*attrs=@{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeRSA,(__bridge id)kSecAttrKeySizeInBits:@2048,(__bridge id)kSecAttrIsPermanent:@NO};
  CFErrorRef err=NULL;SecKeyRef priv=SecKeyCreateRandomKey((__bridge CFDictionaryRef)attrs,&err);if(err)CFRelease(err);
  SecKeyRef pub=priv?SecKeyCopyPublicKey(priv):NULL;NSData*a=priv?makePack(priv,100,0,false):nil,*b=priv?makePack(priv,101,1,false):nil,*bad=priv?makePack(priv,102,0,true):nil;
  USMUpdateView v={0};BOOL sig=pub&&a&&b&&bad&&usm_update_parse(a.bytes,a.length,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub,&v)&&v.ui_design_present&&!usm_update_parse(bad.bytes,bad.length,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub,&v);
  NSMutableData*tamper=[a mutableCopy];if(tamper.length>50)((uint8_t*)tamper.mutableBytes)[50]^=1;
  sig=sig&&!usm_update_parse(tamper.bytes,tamper.length,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub,&v);
  BOOL actual=sig;NSUInteger cases=0;unsigned icons=0;
  for(unsigned mode=0;mode<2&&actual;mode++){
    NSData*p=mode?b:a;actual=actual&&usm_update_parse(p.bytes,p.length,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub,&v);usm_update_bind(&v);
    NSArray*sizes=@[[NSValue valueWithCGSize:CGSizeMake(380,220)],[NSValue valueWithCGSize:CGSizeMake(568,320)],[NSValue valueWithCGSize:CGSizeMake(844,390)],[NSValue valueWithCGSize:CGSizeMake(932,430)]];
    for(NSValue*z in sizes){CGSize q=z.CGSizeValue;ProbeView*view=[[ProbeView alloc]initWithFrame:CGRectMake(0,0,q.width+20,q.height+20)];view.fixtureInsets=UIEdgeInsetsMake(10,10,10,10);[vc.view addSubview:view];[view setNeedsLayout];[view layoutIfNeeded];
      icons=(unsigned)view.loadedComicIconCount;BOOL pass=inspectView(view,mode);actual=actual&&pass;cases++;[view removeFromSuperview];}
    usm_update_bind(NULL);
  }
  /* Real signed store, no user data, local disposable app-private directory. */
  NSString*dir=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];USMUpdateStore st={0};BOOL rollback=sig&&usm_update_store_open(&st,dir.fileSystemRepresentation,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub)&&usm_update_store_stage(&st,a.bytes,a.length);
  if(rollback){usm_update_store_close(&st);rollback=usm_update_store_open(&st,dir.fileSystemRepresentation,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub)&&st.candidate&&usm_update_store_boot_good(&st)&&usm_update_store_stage(&st,b.bytes,b.length);usm_update_store_close(&st);}
  if(rollback){rollback=usm_update_store_open(&st,dir.fileSystemRepresentation,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub)&&st.candidate&&st.selected.ui_design.rows==3&&usm_update_store_boot_good(&st)&&usm_update_store_mark_rollback(&st);usm_update_store_close(&st);}
  if(rollback){rollback=usm_update_store_open(&st,dir.fileSystemRepresentation,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)pub)&&st.selected.ui_design.rows==4&&!usm_update_store_stage(&st,b.bytes,b.length);usm_update_store_close(&st);}
  [NSFileManager.defaultManager removeItemAtPath:dir error:nil];
  BOOL badge=badgeTest(vc.view);if(pub)CFRelease(pub);if(priv)CFRelease(priv);
  NSDictionary*report=@{@"signed_parser":@(sig),@"actual_view_geometry":@(actual),@"cases":@(cases),@"icons":@(icons),@"rollback":@(rollback),@"badge":@(badge),@"scope":@"Synthetic engine signals; actual UIKit view, actual pad logic, Apple signature verification, store and badge; no game or physical touch injection."};
  NSURL*url=[[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"id14-ui-smoke.json"];[[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil]writeToURL:url atomically:YES];
 });return YES;
}
@end
int main(int argc,char**argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(ProbeDelegate.class));}}

/* Synthetic UI fixture never addresses guest memory. */
uint8_t *const rc_guest = NULL;
