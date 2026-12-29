#pragma once
#import <UIKit/UIKit.h>
#include <stdbool.h>
#include <stdint.h>
@interface USMGLView : UIView
@end
// The renderer owns all GL operations and calls open/present/close on that thread.
// UIKit calls set_view and set_active on the main thread. The game loop must pause when inactive.
void usm_ios_gl_set_view(USMGLView *view);
void usm_ios_gl_set_active(bool active);
bool usm_ios_gl_open(int width,int height);
bool usm_ios_gl_present(void);
void usm_ios_gl_close(void);
unsigned usm_ios_gl_backbuffer(void);

bool usm_ios_gl_drawable_size(int *w,int *h);
