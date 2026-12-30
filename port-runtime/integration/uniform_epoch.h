#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
/* Exact per-bank revision, render thread only. Saturation permanently disables
   shortcut rather than letting an old program epoch compare equal on wrap. */
typedef struct { uint64_t vc, pc; } USMUniformEpoch;
static inline bool usm_uniform_overlap(uint32_t off,uint32_t len,size_t field,size_t bytes){
    return len && bytes && (uint64_t)off < (uint64_t)field+bytes && (uint64_t)off+len > field;
}
static inline void usm_uniform_advance(uint64_t *epoch){if(*epoch!=UINT64_MAX)++*epoch;}
static inline bool usm_uniform_check(uint64_t epoch,uint64_t last,bool shadow,bool disabled){
    return disabled || !shadow || epoch==UINT64_MAX || last!=epoch;
}
static inline uint64_t usm_uniform_seen(uint64_t epoch,bool shadow,bool disabled){
    return (shadow&&!disabled&&epoch!=UINT64_MAX)?epoch:0;
}
