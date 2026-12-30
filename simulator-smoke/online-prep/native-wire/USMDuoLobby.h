#import <UIKit/UIKit.h>
// Main thread only, call from the native game shell while the original Duo title is active.
// A committed configuration invokes ready(role) after the UI dismisses; cancellation does not join.
void USMDuoLobbyPump(UIViewController *presenter, void (^ready)(NSUInteger role));
