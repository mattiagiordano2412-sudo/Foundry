#import "UpdateBadge.h"
@implementation USMUpdateButton
-(instancetype)initWithFrame:(CGRect)frame {
 if((self=[super initWithFrame:frame])){
  NSString *path=[NSBundle.mainBundle pathForResource:@"update" ofType:@"png" inDirectory:@"touch-icons"];
  UIImage *art=path?[UIImage imageWithContentsOfFile:path]:nil;
  if(art)[self setImage:[art imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal] forState:UIControlStateNormal];
  self.imageView.contentMode=UIViewContentModeScaleAspectFit;
  self.imageEdgeInsets=UIEdgeInsetsMake(7,7,7,7);
  self.adjustsImageWhenDisabled=NO;
  self.adjustsImageWhenHighlighted=YES;
  self.accessibilityLabel=@"Aggiornamento gioco";
  self.backgroundColor=UIColor.clearColor;
  self.contentHorizontalAlignment=UIControlContentHorizontalAlignmentCenter;
  self.contentVerticalAlignment=UIControlContentVerticalAlignmentCenter;
  self.translatesAutoresizingMaskIntoConstraints=NO;
  [NSLayoutConstraint activateConstraints:@[[self.widthAnchor constraintEqualToConstant:44],[self.heightAnchor constraintEqualToConstant:44]]];
 }
 return self;
}
-(void)refreshFromBadge:(USMUpdateBadge)b {
 float g=usm_update_badge_green(&b);
 self.alpha=(b.state==USM_UPDATE_CHECKING||b.state==USM_UPDATE_DOWNLOADING)?0.55:1.0;
 self.enabled=b.state==USM_UPDATE_AVAILABLE||b.state==USM_UPDATE_FAILED||b.state==USM_UPDATE_STAGED;
 switch(b.state){
 case USM_UPDATE_CURRENT:self.accessibilityValue=@"Aggiornato";break;
 case USM_UPDATE_AVAILABLE:self.accessibilityValue=@"Disponibile";break;
 case USM_UPDATE_DOWNLOADING:self.accessibilityValue=[NSString stringWithFormat:@"%d%%",(int)(g*100)];break;
 case USM_UPDATE_STAGED:self.accessibilityValue=@"Pronto al riavvio";break;
 case USM_UPDATE_FAILED:self.accessibilityValue=@"Riprova";break;
 default:self.accessibilityValue=@"Verifica";
 }
}
@end
