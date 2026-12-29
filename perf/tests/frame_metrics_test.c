#include "../frame_metrics.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 USMFrameMetrics m;usm_metrics_reset(&m);
 uint64_t start=1000000000;
 for(unsigned i=0;i<3661;i++){uint64_t t=start+(uint64_t)i*1000000000/60;usm_metrics_real(&m,t);usm_metrics_present(&m,t,false);}
 USMFrameReport r=usm_metrics_report(&m);
 assert(r.native_60_pass&&r.real_fps>59.9&&r.real_fps<60.1&&r.present_fps>59.9&&r.present_fps<60.1&&!r.generated_presents);
 usm_metrics_reset(&m);for(unsigned i=0;i<3661;i++){uint64_t t=start+(uint64_t)i*1000000000/60;if(i%2==0)usm_metrics_real(&m,t);usm_metrics_present(&m,t,i%2!=0);}
 r=usm_metrics_report(&m);assert(!r.native_60_pass&&r.real_fps>29.9&&r.real_fps<30.1&&r.present_fps>59.9&&r.present_fps<60.1&&r.generated_presents==1830);
 usm_metrics_reset(&m);usm_metrics_real(&m,start);usm_metrics_present(&m,start,false);usm_metrics_real(&m,start+50000000);usm_metrics_present(&m,start+50000000,false);r=usm_metrics_report(&m);assert(r.real_hitches==1&&r.present_hitches==1&&!r.native_60_pass);
 puts("Native 60, interpolated 30/60, hitch and insufficient-duration classification passed");
}
