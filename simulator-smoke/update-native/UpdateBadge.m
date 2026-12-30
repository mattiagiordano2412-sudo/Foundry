#import "UpdateBadge.h"
@implementation USMUpdateButton
-(instancetype)initWithFrame:(CGRect)frame {
 if((self=[super initWithFrame:frame])){
  [self setImage:[UIImage systemImageNamed:@"arrow.clockwise.circle.fill"] forState:UIControlStateNormal];
  self.accessibilityLabel=@"Aggiornamento gioco";
  self.backgroundColor=[UIColor colorWithWhite:0 alpha:0.55];
  self.layer.cornerRadius=22;
  self.contentHorizontalAlignment=UIControlContentHorizontalAlignmentCenter;
  self.contentVerticalAlignment=UIControlContentVerticalAlignmentCenter;
  self.translatesAutoresizingMaskIntoConstraints=NO;
  [NSLayoutConstraint activateConstraints:@[[self.widthAnchor constraintEqualToConstant:44],[self.heightAnchor constraintEqualToConstant:44]]];
 }
 return self;
}
-(void)refreshFromBadge:(USMUpdateBadge)b {
 float g=usm_update_badge_green(&b);
 self.tintColor=[UIColor colorWithRed:(1-g)*0.89 green:g*0.8 blue:0.16 alpha:1];
 if(b.state==USM_UPDATE_IDLE||b.state==USM_UPDATE_CHECKING)self.tintColor=UIColor.grayColor;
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
