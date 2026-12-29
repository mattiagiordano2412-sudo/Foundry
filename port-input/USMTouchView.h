#import <UIKit/UIKit.h>
// Transparent UIKit game overlay. Input backend pad.c owns the coherent native pad snapshot.
@interface USMTouchView : UIView
- (void)resetInput;
- (NSUInteger)loadedComicIconCount;
- (NSUInteger)visibleActionCount;
- (void)setGuestCanvasWidth:(int)width height:(int)height;
@end

