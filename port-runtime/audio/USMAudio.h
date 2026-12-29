#pragma once
#include <stdbool.h>
#include <stdint.h>
// One mixer producer; functions except callback run on its thread.
typedef struct USMAudio USMAudio;
USMAudio *usm_audio_open(void);
bool usm_audio_start(USMAudio *a);
void usm_audio_pause(USMAudio *a);
bool usm_audio_write(USMAudio *a,const int16_t *samples,int64_t timeoutns);
void usm_audio_close(USMAudio *a);
