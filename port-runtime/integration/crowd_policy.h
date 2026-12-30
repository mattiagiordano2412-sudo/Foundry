#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <math.h>
#define USM_CROWD_STOCK 10u
#define USM_CROWD_BUSY 12u
#define USM_CROWD_WARM_WINDOWS 8u
/* Target REAL frames, never interpolated presentation count. */
static inline bool usm_crowd_good_window(unsigned target,double fps,unsigned p95,unsigned p99){
 if(target!=20&&target!=30&&target!=60)return false;
 return isfinite(fps)&&fps>=target*.95&&fps<=target*1.10&&p95&&p95<=(unsigned)(1300/target)&&p99&&p99<=(unsigned)(1600/target);
}
static inline unsigned usm_crowd_window_count(unsigned n,bool good){
 return !good?0:n>=USM_CROWD_WARM_WINDOWS?USM_CROWD_WARM_WINDOWS:n+1;
}
static inline unsigned usm_crowd_pool_limit(bool free_mode,bool selected,bool original_only){
 return free_mode&&selected&&!original_only?USM_CROWD_BUSY:USM_CROWD_STOCK;
}
static inline float usm_crowd_scalar(float native,float cap,unsigned pool,bool allow_extra){
 if(!isfinite(native)||!isfinite(cap)||native<0||cap<0)return 0;
 float v=fminf(1.f,fminf(native,cap));
 if(pool==USM_CROWD_BUSY&&!allow_extra)v*=10.f/12.f;
 return v;
}
static inline bool usm_crowd_fresh(uint64_t now_ms,uint64_t mark_ms){
 return mark_ms&&now_ms>=mark_ms&&now_ms-mark_ms<=2500;
}
