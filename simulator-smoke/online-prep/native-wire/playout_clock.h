#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <math.h>
/* Wall-time pacing. Keep the existing ±12% correction on ordinary frames.
   If a real render stall leaves visual time far behind authenticated target,
   rebase only forwards to a recent *actual* interpolation window.
   No extrapolation or backwards jump; ordinary healthy frames unchanged. */
static inline uint32_t usm_playout_clock_step(uint32_t tick,uint32_t desired,uint64_t wall,double *fraction,bool *rebased){
 *rebased=false;
 int32_t behind=(int32_t)(desired-tick);
 if((wall>100u&&behind>350)||(behind>500)){
  uint32_t recent=desired-80u; /* residual small delay, smoother recovery */
  if((int32_t)(recent-tick)>0){*fraction=0;*rebased=true;return recent;}
 }
 if(wall>250u)wall=250u;
 double error=(double)(int32_t)(desired-(tick+(uint32_t)wall));
 double correction=fmax(-.12,fmin(.12,error/300.));
 double advance=wall*(1.+correction)+*fraction;
 uint32_t steps=(uint32_t)advance;*fraction=advance-steps;
 return tick+steps;
}
