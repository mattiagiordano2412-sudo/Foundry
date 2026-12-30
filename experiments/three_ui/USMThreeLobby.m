#import "USMThreeLobby.h"
#import <QuartzCore/QuartzCore.h>
#include <string.h>
static uint64_t nowNS(void){return (uint64_t)(CACurrentMediaTime()*1000000000.0);}
static UIColor *ink(void){return [UIColor colorWithRed:.055 green:.045 blue:.065 alpha:1];}
static UIColor *paper(void){return [UIColor colorWithWhite:.96 alpha:1];}
static UIColor *accent(void){return [UIColor colorWithRed:1 green:.79 blue:.45 alpha:1];}
static UIColor *red(void){return [UIColor colorWithRed:.70 green:.09 blue:.10 alpha:1];}
static UILabel *textLabel(NSString *text,UIFontTextStyle style,UIColor *color){UILabel*l=[UILabel new];l.text=text;l.font=[UIFont preferredFontForTextStyle:style];l.adjustsFontForContentSizeCategory=YES;l.textColor=color;l.numberOfLines=0;return l;}
static UIButton *actionButton(NSString *title,UIColor *color,id target,SEL action){UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:paper() forState:UIControlStateNormal];[b setTitleColor:[UIColor colorWithWhite:.55 alpha:1] forState:UIControlStateDisabled];b.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];b.titleLabel.adjustsFontForContentSizeCategory=YES;b.titleLabel.numberOfLines=0;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.backgroundColor=color;b.layer.cornerRadius=9;[b.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;[b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];return b;}
static NSString *playerName(const USM3UISnapshot *s,unsigned slot){NSString*n=[[NSString alloc]initWithUTF8String:s->name[slot]];if(!n.length)n=[NSString stringWithFormat:@"Player %u",slot+1];return n;}
static NSString *eventHeading(const USM3UIEvent *e){NSString*type=e->type==USM3_UI_RACE?@"RACE":@"CRIME";NSString*status=e->status==USM3_UI_EVENT_COMPLETE?@"COMPLETE":e->status==USM3_UI_EVENT_EXPIRED?@"EXPIRED":@"IN PROGRESS";return [NSString stringWithFormat:@"%@ · %@",type,status];}
static NSString *eventLine(const USM3UISnapshot *s,unsigned i){const USM3UIEvent*e=&s->event;NSString*name=playerName(s,i);NSString *amount=[NSString stringWithFormat:@"%u/%u",e->progress[i],e->checkpoint_count];if(e->rank[i])amount=[amount stringByAppendingFormat:@" · Place %u",e->rank[i]];if(e->disconnected_mask&(1u<<i))amount=[amount stringByAppendingString:@" · Disconnected"];return [NSString stringWithFormat:@"%@  %@",name,amount];}
@interface USMThreeLobbyController:UIViewController
@property(nonatomic) USM3UIBridge bridge;
@property(nonatomic) USM3UITracker tracker;
@property(nonatomic) uint64_t token;
@property(nonatomic) USM3UIRole role;
@property(nonatomic) BOOL configured;
@property(nonatomic) BOOL ending;
@property(nonatomic) BOOL launched;
@property(nonatomic) BOOL pending;
@property(nonatomic) uint32_t pendingSeq;
@property(nonatomic) uint64_t pendingNS;
@property(nonatomic) USM3UIAction pendingAction;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic,strong) UITextField *nameField;
@property(nonatomic,strong) UITextField *inviteField;
@property(nonatomic,strong) UIStackView *setup;
@property(nonatomic,strong) UIStackView *room;
@property(nonatomic,strong) UILabel *feedback;
@property(nonatomic,strong) UILabel *summary;
@property(nonatomic,strong) NSArray<UILabel*> *players;
@property(nonatomic,strong) UIButton *ready;
@property(nonatomic,strong) UIButton *start;
@property(nonatomic,strong) UIButton *inviteOne;
@property(nonatomic,strong) UIButton *inviteTwo;
@end
@implementation USMThreeLobbyController
- (BOOL)prefersStatusBarHidden{return YES;}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations{return UIInterfaceOrientationMaskLandscape;}
- (UITextField*)field:(NSString*)hint {UITextField*f=[UITextField new];f.backgroundColor=[UIColor colorWithWhite:.16 alpha:1];f.textColor=paper();f.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];f.adjustsFontForContentSizeCategory=YES;f.autocorrectionType=UITextAutocorrectionTypeNo;f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.layer.cornerRadius=9;f.attributedPlaceholder=[[NSAttributedString alloc]initWithString:hint attributes:@{NSForegroundColorAttributeName:[UIColor colorWithWhite:.68 alpha:1]}];f.accessibilityLabel=hint;UIView*pad=[[UIView alloc]initWithFrame:CGRectMake(0,0,12,1)];f.leftView=pad;f.leftViewMode=UITextFieldViewModeAlways;[f.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;return f;}
- (UIStackView*)stack{UIStackView*s=[UIStackView new];s.axis=UILayoutConstraintAxisVertical;s.spacing=9;return s;}
- (void)viewDidLoad{
 [super viewDidLoad];self.view.backgroundColor=ink();self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
 UIScrollView*scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;[self.view addSubview:scroll];UILayoutGuide*safe=self.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[[scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],[scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],[scroll.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],[scroll.bottomAnchor constraintLessThanOrEqualToAnchor:safe.bottomAnchor constant:-8],[scroll.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-4]]];
 NSLayoutConstraint*fill=[scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8];fill.priority=UILayoutPriorityDefaultHigh;fill.active=YES;
 UIStackView*stack=[self stack];stack.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:stack];[NSLayoutConstraint activateConstraints:@[[stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-12],[stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];
 UILabel*title=textLabel(@"THREE-PLAYER CO-OP",UIFontTextStyleTitle1,accent());title.accessibilityTraits|=UIAccessibilityTraitHeader;[stack addArrangedSubview:title];
 [stack addArrangedSubview:textLabel(@"Private room · Original city",UIFontTextStyleSubheadline,paper())];
 self.setup=[self stack];[stack addArrangedSubview:self.setup];
 self.nameField=[self field:@"Player name"];[self.setup addArrangedSubview:self.nameField];
 if(self.role==USM3_CONFIG_JOIN){self.inviteField=[self field:@"Private invitation"];self.inviteField.secureTextEntry=YES;[self.setup addArrangedSubview:self.inviteField];}
 [self.setup addArrangedSubview:actionButton(self.role==USM3_CONFIG_HOST?@"Create private room":@"Request to join",red(),self,@selector(configure))];
 self.feedback=textLabel(@"Enter your details to continue.",UIFontTextStyleFootnote,accent());[stack addArrangedSubview:self.feedback];
 self.room=[self stack];self.room.hidden=YES;[stack addArrangedSubview:self.room];
 self.summary=textLabel(@"Waiting for host confirmation",UIFontTextStyleHeadline,paper());[self.room addArrangedSubview:self.summary];
 NSMutableArray*rows=[NSMutableArray arrayWithCapacity:3];for(unsigned i=0;i<3;i++){UILabel*l=textLabel(@"Awaiting host",UIFontTextStyleBody,paper());[rows addObject:l];[self.room addArrangedSubview:l];}self.players=rows;
 if(self.role==USM3_CONFIG_HOST){self.inviteOne=actionButton(@"Copy invite for player 2",[UIColor colorWithWhite:.20 alpha:1],self,@selector(copyFirst));self.inviteTwo=actionButton(@"Copy invite for player 3",[UIColor colorWithWhite:.20 alpha:1],self,@selector(copySecond));[self.room addArrangedSubview:self.inviteOne];[self.room addArrangedSubview:self.inviteTwo];}
 self.ready=actionButton(@"Ready",red(),self,@selector(toggleReady));[self.room addArrangedSubview:self.ready];
 if(self.role==USM3_CONFIG_HOST){self.start=actionButton(@"Start together",red(),self,@selector(startRoom));[self.room addArrangedSubview:self.start];}
 [stack addArrangedSubview:actionButton(@"Back / leave room",[UIColor colorWithWhite:.20 alpha:1],self,@selector(leave))];
}
- (void)configure{
 if(self.configured||!self.bridge.runtimeAvailable())return;
 NSString*name=[self.nameField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];NSString*invite=self.role==USM3_CONFIG_JOIN?self.inviteField.text:@"";
 if(!name.length||(self.role==USM3_CONFIG_JOIN&&!invite.length)||!self.bridge.configure(self.token,self.role,name.UTF8String,invite.UTF8String)){self.feedback.text=@"Check your player name and private invitation.";return;}
 self.configured=YES;self.inviteField.text=nil;[self.view endEditing:YES];self.setup.hidden=YES;self.room.hidden=NO;self.feedback.text=@"Request accepted · waiting for verified host state.";
 __weak typeof(self) weak=self;self.timer=[NSTimer scheduledTimerWithTimeInterval:.20 repeats:YES block:^(NSTimer*t){(void)t;[weak refresh];}];[self refresh];
}
- (void)refresh{
 if(!self.bridge.runtimeAvailable()){self.feedback.text=@"Connection unavailable.";[self leave];return;}
 USM3UISnapshot s={0};USM3UITracker tracker=self.tracker;uint64_t n=nowNS();
 if(self.bridge.readAuthenticatedHostSnapshot(&s)&&usm3_ui_accept(&tracker,&s,n)){self.tracker=tracker;if(self.pending&&usm3_ui_seq_newer(s.host_seq,self.pendingSeq)){BOOL localReady=(s.ready_mask&(1u<<s.local_slot))!=0;BOOL confirmed=self.pendingAction==USM3_ACTION_READY?localReady:self.pendingAction==USM3_ACTION_NOT_READY?!localReady:self.pendingAction==USM3_ACTION_START&&s.phase==USM3_UI_ACTIVE;if(confirmed){self.pending=NO;self.feedback.text=@"Host confirmed.";}}}
 USM3UIViewState v=usm3_ui_view(&tracker,n);
 if(self.pending&&n>=self.pendingNS&&n-self.pendingNS>=3000000000ull){self.pending=NO;self.feedback.text=@"Request not confirmed. Check the host state before trying again.";}
 self.ready.enabled=v.can_ready&&!self.pending;self.start.enabled=v.can_start&&!self.pending;self.inviteOne.enabled=v.fresh&&v.state.phase==USM3_UI_FORMING;self.inviteTwo.enabled=self.inviteOne.enabled;
 if(!v.fresh){self.summary.text=v.visible?@"Waiting for host · status unavailable":@"Waiting for host confirmation";for(UILabel*l in self.players)l.text=@"Awaiting host";return;}
 self.summary.text=[NSString stringWithFormat:@"%u/3 connected · %u/3 ready",v.connected_count,v.ready_count];
 for(unsigned i=0;i<3;i++){unsigned bit=1u<<i;NSString*name=playerName(&v.state,i);if(i==0)name=[name stringByAppendingString:@" · Host"];if(i==v.state.local_slot)name=[name stringByAppendingString:@" · You"];NSString*status=!(v.state.member_mask&bit)?@"Open slot":!(v.state.connected_mask&bit)?@"Disconnected":v.state.ready_mask&bit?@"Ready":@"Not ready";self.players[i].text=[NSString stringWithFormat:@"%@ — %@",name,status];}
 [self.ready setTitle:(v.state.ready_mask&(1u<<v.state.local_slot))?@"Not ready":@"Ready" forState:UIControlStateNormal];
 if(v.state.phase==USM3_UI_ACTIVE){self.launched=YES;[self.timer invalidate];self.timer=nil;[self dismissViewControllerAnimated:YES completion:nil];}
}
- (void)send:(USM3UIAction)action{
 USM3UITracker tracker=self.tracker;USM3UIViewState v=usm3_ui_view(&tracker,nowNS());BOOL allowed=(action==USM3_ACTION_READY||action==USM3_ACTION_NOT_READY)?v.can_ready:action==USM3_ACTION_START?v.can_start:NO;
 if(!allowed||self.pending||!self.bridge.runtimeAvailable())return;
 if(!self.bridge.submit(v.state.session_id,v.state.host_seq,action)){self.feedback.text=@"Host state changed. Wait for the next update.";return;}
 self.pending=YES;self.pendingSeq=v.state.host_seq;self.pendingNS=nowNS();self.pendingAction=action;self.feedback.text=@"Waiting for host confirmation.";[self refresh];
}
- (void)toggleReady{USM3UITracker t=self.tracker;USM3UIViewState v=usm3_ui_view(&t,nowNS());if(v.can_ready)[self send:(v.state.ready_mask&(1u<<v.state.local_slot))?USM3_ACTION_NOT_READY:USM3_ACTION_READY];}
- (void)startRoom{[self send:USM3_ACTION_START];}
- (void)copySlot:(unsigned)slot{
 USM3UITracker tracker=self.tracker;USM3UIViewState v=usm3_ui_view(&tracker,nowNS());char code[USM3_UI_INVITE_CAP]={0};
 if(v.fresh&&v.state.local_slot==0&&v.state.phase==USM3_UI_FORMING&&self.bridge.copyInvite&&self.bridge.copyInvite(v.state.session_id,slot,code)&&memchr(code,0,sizeof code)){
  NSString*invite=[NSString stringWithUTF8String:code];if(invite.length){[UIPasteboard.generalPasteboard setItems:@[@{ @"public.utf8-plain-text":invite }] options:@{UIPasteboardOptionLocalOnly:@YES,UIPasteboardOptionExpirationDate:[NSDate dateWithTimeIntervalSinceNow:120]}];self.feedback.text=[NSString stringWithFormat:@"Private invite for player %u copied.",slot+1];}
 }
 volatile char *erase=code;for(size_t i=0;i<sizeof code;i++)erase[i]=0;
}
- (void)copyFirst{[self copySlot:1];}
- (void)copySecond{[self copySlot:2];}
- (void)endRequest{if(self.ending||self.launched)return;self.ending=YES;[self.timer invalidate];self.timer=nil;USM3UITracker t=self.tracker;if(self.configured&&t.accepted)self.bridge.submit(t.last.session_id,t.last.host_seq,USM3_ACTION_LEAVE);else self.bridge.cancelRequest(self.token);}
- (void)leave{[self endRequest];[self dismissViewControllerAnimated:YES completion:nil];}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];if(self.isBeingDismissed||!self.view.window)[self endRequest];}
@end
void USMThreeLobbyPump(UIViewController*presenter,const USM3UIBridge*bridge){
 if(!NSThread.isMainThread||!presenter||!presenter.isViewLoaded||!presenter.view.window||presenter.presentedViewController||!bridge||!bridge->runtimeAvailable||!bridge->runtimeAvailable()||!bridge->takeExplicitRequest||!bridge->configure||!bridge->cancelRequest||!bridge->readAuthenticatedHostSnapshot||!bridge->submit)return;
 uint64_t token=0;USM3UIRole role;if(!bridge->takeExplicitRequest(&token,&role)||!token||(role!=USM3_CONFIG_HOST&&role!=USM3_CONFIG_JOIN))return;
 USMThreeLobbyController*c=[USMThreeLobbyController new];c.bridge=*bridge;c.token=token;c.role=role;c.modalPresentationStyle=UIModalPresentationFullScreen;[presenter presentViewController:c animated:YES completion:nil];
}
@interface USMThreeHUD:UIStackView
@property(nonatomic,strong) UILabel *heading;
@property(nonatomic,strong) NSArray<UILabel*>*rows;
@end
@implementation USMThreeHUD
@end
UIView *USMThreeEventHUDCreate(void){
 USMThreeHUD*h=[USMThreeHUD new];h.axis=UILayoutConstraintAxisVertical;h.spacing=4;h.userInteractionEnabled=NO;h.hidden=YES;h.layoutMargins=UIEdgeInsetsMake(8,10,8,10);h.layoutMarginsRelativeArrangement=YES;h.backgroundColor=[ink() colorWithAlphaComponent:.88];h.layer.cornerRadius=10;
 h.heading=textLabel(@"",UIFontTextStyleHeadline,accent());[h addArrangedSubview:h.heading];NSMutableArray*rows=[NSMutableArray arrayWithCapacity:3];for(unsigned i=0;i<3;i++){UILabel*l=textLabel(@"",UIFontTextStyleCaption1,paper());[rows addObject:l];[h addArrangedSubview:l];}h.rows=rows;return h;
}
void USMThreeEventHUDUpdate(UIView *hud,const USM3UIViewState *v){
 if(!NSThread.isMainThread||![hud isKindOfClass:USMThreeHUD.class])return;USMThreeHUD*h=(USMThreeHUD*)hud;
 if(!v||!v->fresh||!v->event_visible||!usm3_ui_valid(&v->state)||!v->state.original_event_verified||!usm3_ui_fresh(&v->state,nowNS())){h.hidden=YES;h.heading.text=nil;for(UILabel*l in h.rows)l.text=nil;return;}
 h.heading.text=eventHeading(&v->state.event);for(unsigned i=0;i<3;i++)h.rows[i].text=eventLine(&v->state,i);h.hidden=NO;
}
