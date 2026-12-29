#include "pcm_ring.h"
#include <string.h>
#include <time.h>
#include <errno.h>
int usm_pcm_init(USMPcmRing *r){memset(r,0,sizeof *r);int e=pthread_mutex_init(&r->lock,0);if(e)return e;e=pthread_cond_init(&r->space,0);if(e)pthread_mutex_destroy(&r->lock);return e;}
void usm_pcm_set_active(USMPcmRing*r,bool active){pthread_mutex_lock(&r->lock);if(!r->closed){r->active=active;if(!active){r->head=r->count=0;memset(r->frames,0,sizeof r->frames);}pthread_cond_broadcast(&r->space);}pthread_mutex_unlock(&r->lock);}
void usm_pcm_close(USMPcmRing*r){pthread_mutex_lock(&r->lock);r->closed=true;r->active=false;r->head=r->count=0;memset(r->frames,0,sizeof r->frames);pthread_cond_broadcast(&r->space);pthread_mutex_unlock(&r->lock);}
void usm_pcm_destroy(USMPcmRing*r){pthread_cond_destroy(&r->space);pthread_mutex_destroy(&r->lock);}
bool usm_pcm_write(USMPcmRing*r,const int16_t*s,int64_t ns){if(!s||ns<0)return false;struct timespec t;if(clock_gettime(CLOCK_REALTIME,&t))return false;if(ns>1000000000)ns=1000000000;t.tv_nsec+=ns%1000000000;t.tv_sec+=ns/1000000000+t.tv_nsec/1000000000;t.tv_nsec%=1000000000;
 pthread_mutex_lock(&r->lock);while(r->active&&!r->closed&&r->count==USM_RING_GRAINS){int e=pthread_cond_timedwait(&r->space,&r->lock,&t);if(e){pthread_mutex_unlock(&r->lock);return false;}}
 if(!r->active||r->closed){pthread_mutex_unlock(&r->lock);return false;}size_t tail=(r->head+r->count)%USM_RING_GRAINS;memcpy(r->frames[tail],s,sizeof r->frames[0]);r->count++;pthread_mutex_unlock(&r->lock);return true;}
bool usm_pcm_read(USMPcmRing*r,int16_t*s){if(!s)return false; // Audio callback must not block behind a producer.
 if(pthread_mutex_trylock(&r->lock)){memset(s,0,sizeof r->frames[0]);return false;}
 bool got=r->active&&!r->closed&&r->count;if(got){memcpy(s,r->frames[r->head],sizeof r->frames[0]);memset(r->frames[r->head],0,sizeof r->frames[0]);r->head=(r->head+1)%USM_RING_GRAINS;r->count--;pthread_cond_signal(&r->space);}else memset(s,0,sizeof r->frames[0]);pthread_mutex_unlock(&r->lock);return got;}
