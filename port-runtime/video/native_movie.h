#pragma once
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
typedef struct USMNativeMovie USMNativeMovie;
/* Private local movie only. Decoder produces same planar video and PCM interface as the Bink bridge. */
USMNativeMovie *usm_native_movie_open(const char *path, uint32_t width, uint32_t height, uint32_t audio_rate, uint32_t audio_channels);
bool usm_native_movie_frame(USMNativeMovie *source, uint8_t *yuv, size_t capacity);
int usm_native_movie_audio(USMNativeMovie *source, int16_t *stereo, uint32_t max_frames);
void usm_native_movie_close(USMNativeMovie *source);


/* Signed staged local media only, stock marker timing and first-frame preflight. */
USMNativeMovie *usm_native_movie_open_timed(const char*,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t);
