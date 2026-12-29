#ifndef DEXLINK_H
#define DEXLINK_H
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
/* Hardware-neutral packet format for a future BLE voice bridge. A real GATT transport is required. */
#define DEXLINK_SAMPLES 80u
#define DEXLINK_HEADER 10u
#define DEXLINK_AUDIO_BYTES 44u
#define DEXLINK_PACKET_MAX 64u
typedef enum {DL_START=1,DL_AUDIO=2,DL_END=3,DL_CANCEL=4,DL_STATUS=5,DL_PLAYBACK=6} dex_kind;
size_t dexlink_pack(dex_kind kind,uint16_t session,uint16_t seq,const uint8_t* payload,uint8_t len,uint8_t* out,size_t cap);
bool dexlink_unpack(const uint8_t* data,size_t n,dex_kind* kind,uint16_t* session,uint16_t* seq,const uint8_t** payload,uint8_t* len);
/* Self-contained IMA ADPCM frames: 80 signed PCM samples at 16 kHz, one frame per 5 ms. */
void dexlink_encode(const int16_t pcm[DEXLINK_SAMPLES],uint8_t out[DEXLINK_AUDIO_BYTES]);
bool dexlink_decode(const uint8_t* data,size_t n,int16_t pcm[DEXLINK_SAMPLES]);
#endif
