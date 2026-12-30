#pragma once
/* Source-only proof fixture for future original-menu integration. No offsets,
 * proprietary assets, gameplay commands, unlock mutations, or production wiring. */
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#define USM_WARDROBE_MAX_ROWS 32u
#define USM_WARDROBE_OBSERVATION_TTL_NS 180000000ull
#define USM_WARDROBE_ACK_TTL_NS 2000000000ull

typedef enum { USM_WARDROBE_UNKNOWN, USM_WARDROBE_LOCKED, USM_WARDROBE_UNLOCKED } USMWardrobeAvailability;
/* row is an opaque adapter-local identity, not a PE address or network skin ID. */
typedef struct { uint32_t row; USMWardrobeAvailability availability; } USMWardrobeRow;
typedef struct {
    uint64_t session, profile, menu_epoch, observation, observed_ns;
    bool original_menu_active, original_menu_stable, rows_verified, active_known;
    uint32_t active_row;
    size_t count;
    USMWardrobeRow rows[USM_WARDROBE_MAX_ROWS];
} USMWardrobeSnapshot;
typedef struct {
    uint64_t session, profile, menu_epoch, observation, requested_ns;
    uint32_t row;
} USMWardrobeIntent;
typedef struct {
    uint64_t session, profile, observation, dispatched_ns;
    uint32_t row;
} USMWardrobeDispatch;
typedef enum { USM_WARDROBE_REJECTED, USM_WARDROBE_PENDING, USM_WARDROBE_APPLIED, USM_WARDROBE_UNVERIFIED } USMWardrobeStatus;

static inline bool usm_wardrobe_fresh(uint64_t now,uint64_t then,uint64_t ttl){return then&&now>=then&&now-then<ttl;}
static inline bool usm_wardrobe_valid(const USMWardrobeSnapshot *s){
    if(!s||!s->session||!s->profile||!s->observation||!s->observed_ns||s->count>USM_WARDROBE_MAX_ROWS)return false;
    if(s->original_menu_active&&(!s->menu_epoch||!s->rows_verified||!s->count))return false;
    if(s->active_known&&!s->active_row)return false;
    for(size_t i=0;i<s->count;i++){
        if(!s->rows[i].row||(unsigned)s->rows[i].availability>USM_WARDROBE_UNLOCKED)return false;
        for(size_t j=0;j<i;j++)if(s->rows[j].row==s->rows[i].row)return false;
    }
    return true;
}
static inline bool usm_wardrobe_can_select(const USMWardrobeSnapshot *s,uint32_t row,uint64_t now){
    if(!usm_wardrobe_valid(s)||!s->original_menu_active||!s->original_menu_stable||!s->rows_verified||
       !usm_wardrobe_fresh(now,s->observed_ns,USM_WARDROBE_OBSERVATION_TTL_NS)||!s->active_known||row==s->active_row)return false;
    for(size_t i=0;i<s->count;i++)if(s->rows[i].row==row)return s->rows[i].availability==USM_WARDROBE_UNLOCKED;
    return false;
}
/* Create intent from a fresh original-menu render/guest snapshot only. This
 * function is never permission to write guest memory or fabricate unlocks. */
static inline bool usm_wardrobe_intent(const USMWardrobeSnapshot *s,uint32_t row,uint64_t now,USMWardrobeIntent *out){
    if(out)*out=(USMWardrobeIntent){0};
    if(!out||!usm_wardrobe_can_select(s,row,now))return false;
    *out=(USMWardrobeIntent){s->session,s->profile,s->menu_epoch,s->observation,now,row};return true;
}
/* Revalidate on the guest thread, immediately before dispatching the ORIGINAL
 * menu confirm event. No direct actor writes and no automatic retry. Caller
 * consumes the intent exactly once and only after genuine dispatcher acceptance. */
static inline bool usm_wardrobe_revalidate(const USMWardrobeIntent *q,const USMWardrobeSnapshot *s,uint64_t now){
    return q&&s&&q->session==s->session&&q->profile==s->profile&&q->menu_epoch==s->menu_epoch&&
        q->observation<=s->observation&&usm_wardrobe_fresh(now,q->requested_ns,USM_WARDROBE_OBSERVATION_TTL_NS)&&
        usm_wardrobe_can_select(s,q->row,now);
}
/* One-shot consume, even when revalidation fails. Caller must perform the
 * original event synchronously on the guest thread, then pass the actual
 * dispatch outcome to ack. A retry requires a NEW user intent. */
static inline bool usm_wardrobe_take(USMWardrobeIntent *q,const USMWardrobeSnapshot *s,uint64_t now,USMWardrobeDispatch *out){
    if(out)*out=(USMWardrobeDispatch){0};
    if(!q||!out)return false;
    USMWardrobeIntent v=*q;*q=(USMWardrobeIntent){0};
    if(!usm_wardrobe_revalidate(&v,s,now))return false;
    *out=(USMWardrobeDispatch){v.session,v.profile,s->observation,now,v.row};return true;
}
/* Only a NEW actual active-character read after dispatch may establish applied
 * state. A menu preview/highlight or successful dispatch alone is NOT enough.
 * Application is separate from durable save proof. */
static inline USMWardrobeStatus usm_wardrobe_ack(const USMWardrobeDispatch *q,const USMWardrobeSnapshot *s,uint64_t now,bool dispatched){
    if(!q||!dispatched||!q->row)return USM_WARDROBE_REJECTED;
    if(!usm_wardrobe_valid(s)||q->session!=s->session||q->profile!=s->profile||
       !usm_wardrobe_fresh(now,q->dispatched_ns,USM_WARDROBE_ACK_TTL_NS))return USM_WARDROBE_UNVERIFIED;
    if(s->observation<=q->observation||s->observed_ns<=q->dispatched_ns||
       !usm_wardrobe_fresh(now,s->observed_ns,USM_WARDROBE_OBSERVATION_TTL_NS)||!s->active_known)return USM_WARDROBE_PENDING;
    return s->active_row==q->row?USM_WARDROBE_APPLIED:USM_WARDROBE_PENDING;
}
