#ifndef DEX5_PHONE_TURN_H
#define DEX5_PHONE_TURN_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include "voice.h"
enum { D5P_WINDOW_MAX=8,D5P_RECORD_MAX=221,D5P_CAPTURE_MAX=960000,D5P_MAX_FRAMES=1000 };
typedef enum { D5P_START,D5P_CAPTURE,D5P_WAIT,D5P_RECEIVE,D5P_DONE,D5P_CANCELLED,D5P_FAULT } d5p_state;
typedef enum { D5P_INPUT_BAD=0,D5P_INPUT_START=1,D5P_INPUT_AUDIO=2,D5P_INPUT_END=3,D5P_INPUT_CANCEL=4 } d5p_input;
typedef struct { uint8_t kind; uint16_t bytes; uint8_t data[D5P_RECORD_MAX]; } d5p_record;
typedef struct { uint64_t id; uint8_t count; uint16_t budget,wire_limit; d5p_record record[D5P_WINDOW_MAX]; } d5p_window;
typedef struct {
 dx_voice input;
 uint8_t *capture,*reply; size_t capture_capacity,reply_capacity,capture_bytes,reply_bytes;
 uint32_t reply_frames,sent,tx,ended_at,last_now,uncertainty;
 unsigned frame_cap,txn_ms,wire_limit;
 d5p_state state;
 uint16_t id;
 bool initialized,reply_ready,abort_requested,pending,has_grant,multiturn;
 uint64_t last_grant;
 d5p_window plan;
 /* Pending state commits only after verified encrypted receipt/ACK. */
 d5p_state plan_state; uint32_t plan_sent,plan_tx;
} d5p_turn;
/* Owner-provided private storage (no allocation); buffers must be distinct.
 * No BLE, no keys, no network. cap/txn bound must match qualified watch setup.
 * uncertainty is a conservative allowance for phone vs watch END clock and latency. */
bool d5p_init(d5p_turn*,uint8_t*,size_t,uint8_t*,size_t,unsigned,unsigned,uint32_t,uint32_t);
/* Held opt-in: only before first turn. A new authenticated START after
 * committed DONE must carry a strictly higher DX session ID. Never reset
 * outer grant replay boundary or retain media from previous turn. */
bool d5p_allow_multiturn(d5p_turn*);
d5p_input d5p_input_record(d5p_turn*,unsigned,const uint8_t*,size_t,uint32_t);
const uint8_t *d5p_capture(const d5p_turn*,size_t*);
void d5p_discard_capture(d5p_turn*);
bool d5p_set_reply(d5p_turn*,const uint8_t*,size_t,uint32_t);
void d5p_request_cancel(d5p_turn*);
/* Sealed transport supplies authenticated grant id, count, exact byte budget.
 * Same pending grant returns same immutable plan. No other grant admitted. */
const d5p_window *d5p_prepare(d5p_turn*,uint64_t,unsigned,size_t,unsigned,uint32_t);
/* Call ONLY after authenticated receipt and final ACK write success from owner. */
bool d5p_commit(d5p_turn*,uint64_t,uint32_t);
void d5p_close(d5p_turn*);
const uint8_t*d5p_record_data(const d5p_window*,unsigned,uint8_t*,size_t*);
#endif
