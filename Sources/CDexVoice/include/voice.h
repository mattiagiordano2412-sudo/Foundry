#pragma once
#include "dexlink.h"
typedef struct { uint16_t id, next, tx; unsigned phase; } dx_voice;
bool dx_valid(const uint8_t*,size_t);
unsigned dx_input(dx_voice*,const uint8_t*,size_t,int16_t*);
size_t dx_reply(dx_voice*,unsigned,const int16_t*,uint8_t*);
bool dx_visual(const uint8_t*,size_t,uint8_t*);
unsigned dx_capacity(size_t);
bool dx_batch_valid(const uint8_t*,size_t,unsigned);
size_t dx_batch_input(dx_voice*,const uint8_t*,size_t,int16_t*);
size_t dx_play_record(dx_voice*,const uint8_t*,size_t,size_t,uint8_t*,size_t*);
