#import "USMDuoLobby.h"
#include "duo_config.h"
#include <ifaddrs.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <stdlib.h>
#include <string.h>

static UIColor *ink(void){return [UIColor colorWithRed:.055 green:.045 blue:.065 alpha:1];}
static UIColor *red(void){return [UIColor colorWithRed:.70 green:.09 blue:.10 alpha:1];}
static UIColor *warm(void){return [UIColor colorWithRed:1 green:.79 blue:.45 alpha:1];}
static UIColor *paper(void){return [UIColor colorWithWhite:.94 alpha:1];}
static BOOL privateIP(uint8_t a[4]){return a[0]==10||(a[0]==172&&a[1]>=16&&a[1]<32)||(a[0]==192&&a[1]==168);}
static BOOL freshInvite(char code[DUO_INVITE_TEXT]){
 struct ifaddrs *list=NULL;DuoInvite invite={0};BOOL found=NO;
 if(getifaddrs(&list)!=0)return NO;
 for(struct ifaddrs *it=list;it;it=it->ifa_next){
  if(!it->ifa_addr||it->ifa_addr->sa_family!=AF_INET||strcmp(it->ifa_name,"en0"))continue;
  const struct sockaddr_in *a=(const struct sockaddr_in*)it->ifa_addr;
  memcpy(invite.ip,&a->sin_addr.s_addr,4);
  if(privateIP(invite.ip)){found=YES;break;}
 }
 freeifaddrs(list);if(!found)return NO;
 invite.port=(uint16_t)(24000+arc4random_uniform(25000));
 arc4random_buf(invite.room,sizeof invite.room);arc4random_buf(invite.key,sizeof invite.key);
 BOOL ok=duo_invite_encode(&invite,code);
 volatile uint8_t*p=(volatile uint8_t*)&invite;for(size_t i=0;i<sizeof invite;i++)p[i]=0;return ok;
}
@interface USMDuoLobbyController : UIViewController <UITextFieldDelegate>
@property(nonatomic) uint64_t token;
@property(nonatomic) NSUInteger role;
@property(nonatomic,copy) void (^ready)(NSUInteger role);
@property(nonatomic,strong) UITextField *nameField;
@property(nonatomic,strong) UITextField *codeField;
@property(nonatomic,strong) UILabel *feedback;
@property(nonatomic,strong) UIButton *action;
@property(nonatomic,copy) NSString *invite;
@property(nonatomic) BOOL committed;
@end
@implementation USMDuoLobbyController
- (BOOL)prefersStatusBarHidden{return YES;}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations{return UIInterfaceOrientationMaskLandscape;}
- (UILabel*)label:(NSString*)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor*)color {
 UILabel*l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
- (UITextField*)field:(NSString*)hint font:(UIFont*)font {
 UITextField*f=[UITextField new];f.font=font;f.textColor=paper();f.backgroundColor=[UIColor colorWithWhite:.15 alpha:1];f.tintColor=warm();f.layer.cornerRadius=8;
 f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.autocorrectionType=UITextAutocorrectionTypeNo;f.spellCheckingType=UITextSpellCheckingTypeNo;
 f.attributedPlaceholder=[[NSAttributedString alloc]initWithString:hint attributes:@{NSForegroundColorAttributeName:[UIColor colorWithWhite:.67 alpha:1]}];
 UIView*pad=[[UIView alloc]initWithFrame:CGRectMake(0,0,12,1)];f.leftView=pad;f.leftViewMode=UITextFieldViewModeAlways;f.delegate=self;
 [f.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;return f;
}
- (UIButton*)button:(NSString*)title color:(UIColor*)color action:(SEL)action {
 UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:paper() forState:UIControlStateNormal];
 b.titleLabel.font=[UIFont systemFontOfSize:17 weight:UIFontWeightHeavy];b.backgroundColor=color;b.layer.cornerRadius=8;
 [b.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;[b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)viewDidLoad{
 [super viewDidLoad];self.view.backgroundColor=ink();self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
 UIScrollView*scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;
 [self.view addSubview:scroll];UILayoutGuide*safe=self.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[[scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:24],[scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-24],[scroll.topAnchor constraintEqualToAnchor:safe.topAnchor constant:6],[scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-6]]];
 UIStackView*stack=[[UIStackView alloc]init];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=10;stack.alignment=UIStackViewAlignmentFill;stack.translatesAutoresizingMaskIntoConstraints=NO;
 [scroll addSubview:stack];[NSLayoutConstraint activateConstraints:@[[stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:8],[stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-12],[stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];
 [stack addArrangedSubview:[self label:self.role==0?@"DUO / HOST":@"DUO / JOIN" size:30 weight:UIFontWeightBlack color:warm()]];
 [stack addArrangedSubview:[self label:@"PRIVATE FREE ROAM · SAME WI-FI" size:13 weight:UIFontWeightSemibold color:paper()]];
 self.nameField=[self field:@"Player name (20 letters, numbers or spaces)" font:[UIFont systemFontOfSize:17 weight:UIFontWeightMedium]];
 [stack addArrangedSubview:self.nameField];
 if(self.role==0){
  char code[DUO_INVITE_TEXT]={0};
  if(freshInvite(code))self.invite=[NSString stringWithUTF8String:code];
  memset(code,0,sizeof code);
  self.codeField=[self field:@"No compatible Wi-Fi address" font:[UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightRegular]];
  self.codeField.text=self.invite;self.codeField.enabled=NO;
  [stack addArrangedSubview:self.codeField];[stack addArrangedSubview:[self button:@"COPY PRIVATE INVITE" color:[UIColor colorWithWhite:.22 alpha:1] action:@selector(copyInvite)]];
 }else{
  self.codeField=[self field:@"Paste your friend's private invite" font:[UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightRegular]];
  self.codeField.returnKeyType=UIReturnKeyDone;[stack addArrangedSubview:self.codeField];
 }
 self.feedback=[self label:self.role==0&&!self.invite?@"Connect to the same Wi-Fi first.":@"Share the invitation only with your friend." size:14 weight:UIFontWeightMedium color:warm()];
 [stack addArrangedSubview:self.feedback];
 UIStackView*buttons=[[UIStackView alloc]init];buttons.axis=UILayoutConstraintAxisHorizontal;buttons.distribution=UIStackViewDistributionFillEqually;buttons.spacing=12;
 [buttons addArrangedSubview:[self button:@"BACK" color:[UIColor colorWithWhite:.20 alpha:1] action:@selector(cancel)]];
 self.action=[self button:self.role==0?@"START PRIVATE ROOM":@"JOIN ROOM" color:red() action:@selector(confirm)];
 if(self.role==0&&!self.invite)self.action.enabled=NO;
 [buttons addArrangedSubview:self.action];[stack addArrangedSubview:buttons];
}
- (BOOL)textFieldShouldReturn:(UITextField*)field {[field resignFirstResponder];return YES;}
- (void)copyInvite{if(self.invite.length){UIPasteboard.generalPasteboard.string=self.invite;self.feedback.text=@"Private invite copied.";}}
- (void)cancel{duo_config_cancel(self.token);[self dismissViewControllerAnimated:YES completion:nil];}
- (void)confirm {
 NSString*name=[self.nameField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 NSString*code=self.role==0?self.invite:[self.codeField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 if(!name.length||!code.length||!duo_config_commit(self.token,(unsigned)self.role,name.UTF8String,code.UTF8String)){
  self.feedback.text=@"Check the player name and private invitation.";return;
 }
 self.committed=YES;self.action.enabled=NO;NSUInteger role=self.role;void(^ready)(NSUInteger)=[self.ready copy];
 self.invite=nil;self.codeField.text=nil;
 [self dismissViewControllerAnimated:YES completion:^{if(ready)ready(role);}];
}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];if(!self.committed&&self.isBeingDismissed)duo_config_cancel(self.token);}
@end
void USMDuoLobbyPump(UIViewController *presenter,void(^ready)(NSUInteger role)){
 if(!NSThread.isMainThread||!presenter||!presenter.view.window||presenter.presentedViewController)return;
 uint64_t token;unsigned role;if(!duo_config_pending(&token,&role))return;
 USMDuoLobbyController*c=[USMDuoLobbyController new];c.token=token;c.role=role;c.ready=ready;
 c.modalPresentationStyle=UIModalPresentationFullScreen;[presenter presentViewController:c animated:YES completion:nil];
}
