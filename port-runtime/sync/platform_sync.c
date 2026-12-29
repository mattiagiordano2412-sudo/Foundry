#include "platform_sync.h"
#include <time.h>
#include <errno.h>
int usm_sem_init(USMSem*s,unsigned count){s->count=count;int e=pthread_mutex_init(&s->lock,0);if(e)return e;e=pthread_cond_init(&s->ready,0);if(e)pthread_mutex_destroy(&s->lock);return e;}
void usm_sem_wait(USMSem*s){pthread_mutex_lock(&s->lock);while(s->count==0)pthread_cond_wait(&s->ready,&s->lock);s->count--;pthread_mutex_unlock(&s->lock);}
void usm_sem_post(USMSem*s){pthread_mutex_lock(&s->lock);s->count++;pthread_cond_signal(&s->ready);pthread_mutex_unlock(&s->lock);}
void usm_sem_destroy(USMSem*s){pthread_cond_destroy(&s->ready);pthread_mutex_destroy(&s->lock);}
uint64_t usm_monotonic_ns(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (uint64_t)t.tv_sec*1000000000ull+t.tv_nsec;}
void usm_sleep_until_ns(uint64_t deadline){for(;;){uint64_t now=usm_monotonic_ns();if(now>=deadline)return;uint64_t dt=deadline-now;struct timespec t={(time_t)(dt/1000000000ull),(long)(dt%1000000000ull)};if(nanosleep(&t,0)==0)continue;if(errno!=EINTR)return;}}
