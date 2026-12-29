#include "frame_metrics.h"
#include <string.h>
static void record(uint64_t t,uint64_t*last,uint64_t*n,uint64_t*sum,uint64_t*hist,uint64_t*hitches){if(!t||(*last&&t<=*last))return;if(*last){uint64_t dt=t-*last;*sum+=dt;(*n)++;uint64_t ms=(dt+999999)/1000000;if(ms>200)ms=200;hist[ms]++;if(dt>25000000)(*hitches)++;}*last=t;}
void usm_metrics_reset(USMFrameMetrics*m){memset(m,0,sizeof *m);}
void usm_metrics_real(USMFrameMetrics*m,uint64_t t){record(t,&m->last_real,&m->real_intervals,&m->real_ns,m->real_hist,&m->real_hitches);}
void usm_metrics_present(USMFrameMetrics*m,uint64_t t,bool generated){if(generated&&t>m->last_present)m->generated_present_count++;record(t,&m->last_present,&m->present_intervals,&m->present_ns,m->present_hist,&m->present_hitches);}
static unsigned percentile(const uint64_t*h,uint64_t n,unsigned p){if(!n)return 0;uint64_t at=(n*p+99)/100,v=0;for(unsigned i=0;i<USM_METRIC_BUCKETS;i++){v+=h[i];if(v>=at)return i;}return 200;}
USMFrameReport usm_metrics_report(const USMFrameMetrics*m){USMFrameReport r={0};r.real_fps=m->real_ns?1e9*(double)m->real_intervals/m->real_ns:0;r.present_fps=m->present_ns?1e9*(double)m->present_intervals/m->present_ns:0;r.real_p95_ms=percentile(m->real_hist,m->real_intervals,95);r.real_p99_ms=percentile(m->real_hist,m->real_intervals,99);r.present_p95_ms=percentile(m->present_hist,m->present_intervals,95);r.present_p99_ms=percentile(m->present_hist,m->present_intervals,99);r.real_hitches=m->real_hitches;r.present_hitches=m->present_hitches;r.generated_presents=m->generated_present_count;
 r.native_60_pass=m->real_ns>=UINT64_C(60000000000)&&m->present_ns>=UINT64_C(60000000000)&&r.real_fps>=58&&r.real_fps<=62&&r.present_fps>=58&&r.present_fps<=62&&r.real_p99_ms<=20&&r.present_p99_ms<=20&&!r.generated_presents;return r;}
