#pragma once
#include <math.h>
#include <stdint.h>
#include <stdbool.h>
/* Focal length ratio, not physical camera translation. 100 = original; 112 max. */
static inline int usm_framing_param(int x){return x>=100&&x<=112?x:100;}
static inline float usm_framing_fov(float original,float aspect_diff,float scale){
    if(!isfinite(original)||original<0.7f||original>2.2f||!isfinite(aspect_diff)||aspect_diff<1.f||aspect_diff>4.f||!isfinite(scale)||scale<1.f||scale>1.12f)return original;
    return 2.f*atanf(tanf(original*.5f)*aspect_diff/scale);
}
/* New qualifying view eases in over 300ms. Unsafe view immediately restores
 * original projection; never carry a zoom into cinematic/lock-on/aim. */
typedef struct {uint64_t since,last;} USMFramingRamp;
static inline float usm_framing_step(USMFramingRamp *s,bool safe,int percent,uint64_t t){
    percent=usm_framing_param(percent);
    if(!safe||percent==100||!t){s->since=s->last=0;return 1.f;}
    if(!s->since||t<s->last||t-s->last>200000000ull)s->since=t;
    s->last=t;
    float p=fminf((float)(t-s->since)/300000000.f,1.f);
    float smooth=p*p*(3.f-2.f*p);
    return 1.f+(percent-100)*.01f*smooth;
}
