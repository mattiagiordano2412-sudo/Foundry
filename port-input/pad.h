#pragma once
#include <stdint.h>
#include <stdbool.h>
typedef enum { USM_JUMP, USM_ACTION, USM_PUNCH, USM_KICK, USM_ZIP, USM_SWING, USM_PAUSE, USM_MAP, USM_CENTER, USM_OPTIONS, USM_UP, USM_DOWN, USM_LEFT, USM_RIGHT, USM_ACTION_COUNT } USMAction;
typedef struct { uint64_t buttons; int32_t lx,ly,rx,ry; } USMPad;
void usm_pad_button(uint64_t owner, USMAction action, bool pressed);
void usm_pad_stick(uint64_t owner, unsigned side, float x, float y);
void usm_pad_release(uint64_t owner);
void usm_pad_reset(void);
void usm_pad_swap_ab(bool swap);
USMPad usm_pad_snapshot(void);
