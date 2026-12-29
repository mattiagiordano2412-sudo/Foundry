#pragma once
#include <stdbool.h>
#include <math.h>
/* Intentional gesture starts only beyond 12pt; existing separate camera gets priority. */
static inline bool usm_swing_drag_delta(float dx,float dy,bool owns,bool busy,float*x,float*y){
 if(!x||!y)return false;
 *x=*y=0;if(!isfinite(dx)||!isfinite(dy)||(busy&&!owns))return false;
 if(owns){*x=dx;*y=dy;return true;}
 float d=hypotf(dx,dy);if(d<=12.f)return false;float k=(d-12.f)/d;*x=dx*k;*y=dy*k;return true;
}
