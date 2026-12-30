#ifndef USM_R11_HUD_GEOMETRY_H
#define USM_R11_HUD_GEOMETRY_H
#include <math.h>
#include <stdbool.h>
typedef struct {float x,y,f;} USMR11Loading;
/* 640x480 logical screen coordinates; reserve the bottom 26 pixels for
   original animated progress art. Real glyph advance in already projected X. */
static inline bool usm_r11_loading_geometry(float w,float hx,float sx,float sy,USMR11Loading*out){
 if(!out||!isfinite(w)||!isfinite(hx)||!isfinite(sx)||!isfinite(sy)||w<=0||hx<.2f||hx>1||sx<=0||sy<=0||sx>4||sy>4)return false;
 float f=fminf(1.75f,fminf(190.f/(w*hx),4.f/fmaxf(sx,sy)));
 if(!isfinite(f)||f<=0.0f)return false;
 *out=(USMR11Loading){610.f-w*hx*f,422.f,f};
 return out->x>=420.f-0.01f&&out->x<=610.f&&out->y>=0&&out->y<480;
}
/* Old signed ID8 tuning still takes effect as a relative offset. Native
   viewport observed top/bottom center offsets -44/+45; move away from
   top-right stacked mission HUD and stay above lower action cluster. */
static inline float usm_r11_radar_center(float old){
 if(!isfinite(old)||old<90.f||old>100.f)old=92.f;
 return 205.f+old-92.f;
}
#endif
