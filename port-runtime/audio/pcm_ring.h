#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <pthread.h>
#define USM_GRAIN 512u
#define USM_RING_GRAINS 4u
typedef struct {pthread_mutex_t lock;pthread_cond_t space;size_t head,count;bool active,closed;int16_t frames[USM_RING_GRAINS][USM_GRAIN*2];} USMPcmRing;
int usm_pcm_init(USMPcmRing *r);
void usm_pcm_set_active(USMPcmRing *r,bool active);
void usm_pcm_close(USMPcmRing *r);
void usm_pcm_destroy(USMPcmRing *r);
// Whole grain only. Returns false on interruption, closure, or timeout (ns).
bool usm_pcm_write(USMPcmRing *r,const int16_t *samples,int64_t timeoutns);
// Nonblocking consumer. Always fills the buffer, with silence when underrun/inactive.
bool usm_pcm_read(USMPcmRing *r,int16_t *samples);
