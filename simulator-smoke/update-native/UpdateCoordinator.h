#import <UIKit/UIKit.h>
@interface USMUpdateCoordinator : NSObject
-(instancetype)initWithController:(UIViewController*)controller support:(NSURL*)base;
-(void)syncTitle:(BOOL)visible;
@end
