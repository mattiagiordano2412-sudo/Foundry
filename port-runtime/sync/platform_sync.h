#pragma once
#include <pthread.h>
#include <stdint.h>
#include <stdbool.h>
typedef struct {pthread_mutex_t lock;pthread_cond_t ready;unsigned count;} USMSem;
int usm_sem_init(USMSem*s,unsigned count);
void usm_sem_wait(USMSem*s);
void usm_sem_post(USMSem*s);
void usm_sem_destroy(USMSem*s);
uint64_t usm_monotonic_ns(void);
void usm_sleep_until_ns(uint64_t deadline);
