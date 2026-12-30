#pragma once
#include <stdint.h>
#include <stdbool.h>
#include "native_menu_pointer.h"
typedef enum { USM_JUMP, USM_ACTION, USM_PUNCH, USM_KICK, USM_ZIP, USM_SWING, USM_PAUSE, USM_MAP, USM_CENTER, USM_OPTIONS, USM_UP, USM_DOWN, USM_LEFT, USM_RIGHT, USM_ACTION_COUNT } USMAction;
typedef struct { uint64_t buttons; int32_t lx,ly,rx,ry; } USMPad;
void usm_pad_button(uint64_t owner, USMAction action, bool pressed);
#define USM_MOBILE_SWING_HOLD_NS UINT64_C(180000000)
/* Native world touch Jump: raw A begins immediately, held Spider touch adds raw R2 on observed guest frame. */
void usm_pad_mobile_jump_begin(uint64_t owner,uint64_t now_ns);
/* Atomically apply independent action bits (including both raw triggers). */
void usm_pad_buttons(uint64_t owner,uint32_t actions,bool pressed);
/* Cancellation discards that owner’s undelivered edges; ordinary release retains them. */
void usm_pad_cancel(uint64_t owner);
void usm_pad_stick(uint64_t owner, unsigned side, float x, float y);
void usm_pad_release(uint64_t owner);
void usm_pad_reset(void);
void usm_pad_swap_ab(bool swap);
USMPad usm_pad_snapshot(void);
/* Only DirectInput reads consume queued edges; rendering advances the observation epoch. */
USMPad usm_pad_guest_snapshot(uint64_t now_ns,bool observe);
/* Buttons-only buffered reads must not drain a relative look sample. */
USMPad usm_pad_guest_snapshot_ex(uint64_t now_ns,bool observe_buttons,bool observe_axes);
void usm_pad_guest_frame(void);
/* HUD slot observation only; never affects control availability. */
void usm_pad_hero_slot(int slot);
int usm_pad_hero_slot_get(void);
/* Read-only original traversal state; affects visual emphasis only. */
void usm_pad_observe_swing(int state);
bool usm_pad_actual_swing(void);
bool usm_pad_spider_known(void);
/* Positive-only native nearby last-attacker cue, expiring automatically. */
void usm_pad_observe_combat(bool near);
bool usm_pad_actual_combat(void);
/* Thread-safe touch events for the original-font settings overlay. */
typedef struct { float x,y; int scroll; } USMMenuTouch;
void usm_pad_menu_set_open(bool open);
bool usm_pad_menu_is_open(void);
bool usm_pad_menu_enqueue(float x,float y,int scroll);
bool usm_pad_menu_pop(USMMenuTouch *out);
void usm_pad_set_haptics(bool enabled);
bool usm_pad_haptics_enabled(void);

/* Context comes from verified render/movie hooks. Unknown gameplay remains fully controllable. */
typedef enum {USM_TOUCH_WORLD,USM_TOUCH_NATIVE_MENU,USM_TOUCH_CINEMATIC} USMTouchMode;
/* Drawing can lag simulation ticks: keep menu context during a short render gap. */
static inline bool usm_pad_menu_recent(uint64_t now,uint64_t last){return last&&now>=last&&now-last<180000000ull;}
void usm_pad_context_scene(bool menu,bool cinematic);
void usm_pad_context_movie(bool movie);
USMTouchMode usm_pad_context_mode(void);
bool usm_pad_action_allowed(USMTouchMode mode,USMAction action);
bool usm_pad_stick_allowed(USMTouchMode mode,unsigned side);

/* A short-lived hint captured only from rendered original tutorial text; never restrict world input. */
#define USM_PROMPT_PAIRED UINT32_C(0x40000000)
void usm_pad_note_prompt(uint32_t actions,uint64_t now_ns);
uint32_t usm_pad_prompt_at(uint64_t now_ns);
void usm_pad_note_gesture_hint(unsigned gesture,uint64_t now_ns);
unsigned usm_pad_gesture_hint_at(uint64_t now_ns);
/* Called only by the verified original single-OK tutorial renderer. */
void usm_pad_tutorial_seen(uint64_t now_ns,bool new_popup);
void usm_pad_note_tutorial_prompt(uint32_t actions,uint64_t now_ns);
void usm_pad_note_tutorial_body(uint32_t actions,uint64_t now_ns);
void usm_pad_visible_prompt_begin(uint64_t now_ns);
void usm_pad_note_visible_prompt(uint32_t actions,uint64_t now_ns);
void usm_pad_tutorial_forget(void);


/* Native PC menu pointer only; the custom mobile options queue remains separate. */
bool usm_pad_native_pointer_enabled(void);
void usm_pad_pause_resume_seen(uint64_t actor,uint64_t now);
void usm_pad_pause_resume_clear(void);
bool usm_pad_pause_resume_request(uint64_t owner);
bool usm_pad_native_pointer_begin(uint64_t owner,float x,float y,uint32_t now_ms);
bool usm_pad_native_pointer_move(uint64_t owner,float x,float y,uint32_t now_ms);
bool usm_pad_native_pointer_finish(uint64_t owner,float x,float y,bool commit,uint32_t now_ms);
bool usm_pad_native_pointer_peek(USMNativeMsg *out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove);
bool usm_pad_native_pointer_cursor(int32_t *x,int32_t *y);


/* Real, guarded game meter and relative look gestures. */
void usm_pad_escape_reader(uint32_t actor,unsigned previous);
void usm_pad_escape_draw(uint32_t meter,float value);
uint64_t usm_pad_escape_target(float *needle);
bool usm_pad_escape_tap(uint64_t tag);
void usm_pad_camera_begin(uint64_t owner);
void usm_pad_camera_delta(uint64_t owner,float dx,float dy,uint64_t now);
void usm_pad_camera_end(uint64_t owner,bool commit);
