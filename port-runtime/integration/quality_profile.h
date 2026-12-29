#pragma once
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
/* Stable, single-target scene budget. Existing saved indices remain valid. */
enum {USM_QUALITY_BALANCED=0,USM_QUALITY_HD=1,USM_QUALITY_MAX=2,USM_QUALITY_DEFAULT=USM_QUALITY_HD};
typedef struct {int w,h;} USMQualitySize;
static inline uint32_t usm_quality_pixels(int quality){
 static const uint32_t p[]={600000,1100000,2073600};
 return p[(quality>=0&&quality<=2)?quality:USM_QUALITY_DEFAULT];
}
static inline bool usm_quality_config(double width,double height,double native,int quality,USMQualitySize*out){
 if(!out||!isfinite(width)||!isfinite(height)||!isfinite(native)||width<height||height<90||native<=0)return false;
 double ar=width/height;
 if(!isfinite(ar)||ar<1)return false;
 double hMax=fmin(1080.,fmin(1920./ar,fmin(sqrt(usm_quality_pixels(quality)/ar),height*native)));
 if(!isfinite(hMax)||hMax<90)return false;
 int h=2*(int)floor(hMax/2),w=2*(int)floor(ar*h/2);
 if(w<160||h<90||w>1920||h>1080||(uint64_t)w*h>usm_quality_pixels(quality))return false;
 *out=(USMQualitySize){w,h};return true;
}
/* Do not repurpose legacy numeric settings: 2 was the erroneous 40/FG mode.
 * Internal menu positions 2,3 hold explicit 60 Interp/Native, but external
 * saved IDs remain 3,4. Unknown IDs preserve default 30. */
static inline int usm_fps_pref_load(int stored){
 switch(stored){case 0:return 0;case 1:return 1;case 3:return 2;case 4:return 3;default:return 1;}
}
static inline int usm_fps_pref_save(int index){
 switch(index){case 0:return 0;case 1:return 1;case 2:return 3;case 3:return 4;default:return 1;}
}
static inline int usm_fps_mode_cap(int index){
 return index==0?20:index==2||index==3?60:30;
}
static inline bool usm_fps_mode_native(int index){return index==3;}
static inline bool usm_fps_mode_interp(int index){return index==2;}
/* No interpolation over a menu, movie, cutscene, resume, large frame gap,
 * or two frames drawn in different contexts. Explicit 60 only. */
static inline bool usm_interp_can_present(bool mode,bool world,bool previous_world,uint64_t delta_us,unsigned ready){
 return mode&&world&&previous_world&&delta_us>=10000&&delta_us<=50000&&ready>=2;
}
