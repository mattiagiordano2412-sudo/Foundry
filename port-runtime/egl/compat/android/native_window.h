#pragma once
#include <stdint.h>
typedef struct ANativeWindow { int width,height; } ANativeWindow;
int ANativeWindow_setBuffersGeometry(ANativeWindow *,int,int,int);
