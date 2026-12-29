#pragma once
#include <stdint.h>
#include <stdbool.h>
#define USM_METRIC_BUCKETS 201u
// Frame timestamps are monotonic ns, supplied by renderer. Separate real game renders and display presents.
typedef struct {uint64_t last_real,last_present,real_intervals,present_intervals,real_ns,present_ns,generated_present_count,real_hitches,present_hitches,real_hist[USM_METRIC_BUCKETS],present_hist[USM_METRIC_BUCKETS];} USMFrameMetrics;
typedef struct {double real_fps,present_fps;unsigned real_p95_ms,real_p99_ms,present_p95_ms,present_p99_ms;uint64_t real_hitches,present_hitches,generated_presents;bool native_60_pass;} USMFrameReport;
void usm_metrics_reset(USMFrameMetrics*m);
void usm_metrics_real(USMFrameMetrics*m,uint64_t timestamp);
void usm_metrics_present(USMFrameMetrics*m,uint64_t timestamp,bool generated);
USMFrameReport usm_metrics_report(const USMFrameMetrics*m);
