#pragma once
/* Experimental UI projection only. Does not authenticate transport, execute a
 * room action, start an original event or infer an event from local position. */
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>
#define USM3_UI_ALL 7u
#define USM3_UI_PLAYERS 3u
#define USM3_UI_TTL_NS 2000000000ull
#define USM3_UI_NAME 32u

typedef enum { USM3_UI_FORMING=1,USM3_UI_ACTIVE=2,USM3_UI_DISCONNECTED=3 } USM3UIRoomPhase;
typedef enum { USM3_UI_EVENT_NONE=0,USM3_UI_CRIME=1,USM3_UI_RACE=2 } USM3UIEventType;
typedef enum { USM3_UI_STATUS_NONE=0,USM3_UI_EVENT_ACTIVE=1,USM3_UI_EVENT_COMPLETE=2,USM3_UI_EVENT_EXPIRED=3 } USM3UIEventStatus;
typedef struct {
    uint64_t event_id;
    uint32_t generation;
    uint8_t type,status,member_mask,disconnected_mask,checkpoint_count,rank[3];
    uint16_t progress[3];
} USM3UIEvent;
typedef struct {
    bool runtime_bridge_verified; /* only real game-side bridge, never protocol-only flag */
    bool authenticated_host_state; /* set after validated transport or host's own reducer */
    bool original_event_verified; /* original guest observation, not synthetic objective */
    uint64_t session_id,observed_ns;
    uint32_t host_seq;
    uint8_t local_slot,phase,member_mask,connected_mask,ready_mask;
    char name[3][USM3_UI_NAME];
    USM3UIEvent event;
} USM3UISnapshot;
typedef struct { bool visible,fresh,can_ready,can_start,can_leave,event_visible; uint8_t connected_count,ready_count; USM3UISnapshot state; } USM3UIViewState;
typedef struct { bool accepted; USM3UISnapshot last; } USM3UITracker;
static inline unsigned usm3_ui_count(unsigned m){return (m&1u)+((m>>1)&1u)+((m>>2)&1u);}
static inline bool usm3_ui_seq_newer(uint32_t a,uint32_t b){return a!=b&&(uint32_t)(a-b)<0x80000000u;}
static inline bool usm3_ui_name_valid(const char s[USM3_UI_NAME]){
    const char *end=memchr(s,0,USM3_UI_NAME);if(!end)return false;
    for(const char *p=s;p<end;p++)if((unsigned char)*p<32||(unsigned char)*p==127)return false;
    for(const char *p=end+1;p<s+USM3_UI_NAME;p++)if(*p)return false;
    return true;
}
static inline bool usm3_ui_event_valid(const USM3UIEvent *e){
    if(e->type==USM3_UI_EVENT_NONE){
        if(e->status||e->event_id||e->generation||e->member_mask||e->disconnected_mask||e->checkpoint_count)return false;
        for(unsigned i=0;i<3;i++)if(e->rank[i]||e->progress[i])return false;
        return true;
    }
    if(e->type>USM3_UI_RACE||e->status<USM3_UI_EVENT_ACTIVE||e->status>USM3_UI_EVENT_EXPIRED||!e->event_id||!e->generation||!e->checkpoint_count||e->member_mask!=USM3_UI_ALL||(e->disconnected_mask&~e->member_mask))return false;
    unsigned ranks=0;
    for(unsigned i=0;i<3;i++){
        if(e->progress[i]>e->checkpoint_count||e->rank[i]>3)return false;
        if(e->rank[i]){
            unsigned bit=1u<<(e->rank[i]-1);
            if(e->type!=USM3_UI_RACE||e->progress[i]!=e->checkpoint_count||ranks&bit)return false;
            ranks|=bit;
        }
        if(e->status==USM3_UI_EVENT_COMPLETE&&e->type==USM3_UI_RACE&&!e->rank[i]&&!(e->disconnected_mask&(1u<<i)))return false;
    }
    return ranks==0||ranks==1||ranks==3||ranks==7;
}
static inline bool usm3_ui_valid(const USM3UISnapshot *s){
    if(!s||!s->runtime_bridge_verified||!s->authenticated_host_state||!s->session_id||!s->observed_ns||s->local_slot>2||s->phase<USM3_UI_FORMING||s->phase>USM3_UI_DISCONNECTED)return false;
    if((s->member_mask&~USM3_UI_ALL)||!(s->member_mask&1u)||!(s->member_mask&(1u<<s->local_slot))||(s->connected_mask&~s->member_mask)||(s->ready_mask&~s->connected_mask))return false;
    if(s->phase!=USM3_UI_DISCONNECTED&&(!(s->connected_mask&1u)||!(s->connected_mask&(1u<<s->local_slot))))return false;
    for(unsigned i=0;i<3;i++)if(!usm3_ui_name_valid(s->name[i]))return false;
    if(s->event.type!=USM3_UI_EVENT_NONE&&s->phase==USM3_UI_FORMING)return false;
    return usm3_ui_event_valid(&s->event);
}
static inline bool usm3_ui_fresh(const USM3UISnapshot*s,uint64_t now){return s&&now>=s->observed_ns&&now-s->observed_ns<USM3_UI_TTL_NS;}
/* Caller explicitly resets on actual session teardown. Unexpected session IDs,
 * stale frames, or sequence replay cannot replace the last accepted snapshot. */
static inline bool usm3_ui_accept(USM3UITracker*t,const USM3UISnapshot*s,uint64_t now){
    if(!t||!usm3_ui_valid(s)||!usm3_ui_fresh(s,now))return false;
    if(t->accepted){
        if(s->session_id!=t->last.session_id||s->local_slot!=t->last.local_slot||!usm3_ui_seq_newer(s->host_seq,t->last.host_seq)||s->observed_ns<t->last.observed_ns)return false;
        if(t->last.event.event_id&&s->event.event_id==t->last.event.event_id&&s->event.generation==t->last.event.generation){
            if(s->event.type!=t->last.event.type||s->event.member_mask!=t->last.event.member_mask||s->event.checkpoint_count!=t->last.event.checkpoint_count)return false;
            if(t->last.event.status!=USM3_UI_EVENT_ACTIVE&&s->event.status!=t->last.event.status)return false;
            for(unsigned i=0;i<3;i++)if(s->event.progress[i]<t->last.event.progress[i]||(t->last.event.rank[i]&&s->event.rank[i]!=t->last.event.rank[i]))return false;
        }
    }
    t->last=*s;t->accepted=true;return true;
}
/* If state is stale, show only a disconnected/waiting indicator and a local
 * leave action. No old event rankings, local guesses or speculative readiness. */
static inline USM3UIViewState usm3_ui_view(const USM3UITracker*t,uint64_t now){
    USM3UIViewState v={0};if(!t||!t->accepted)return v;
    v.visible=true;v.can_leave=true;v.fresh=usm3_ui_fresh(&t->last,now)&&t->last.phase!=USM3_UI_DISCONNECTED;
    if(!v.fresh)return v;
    v.state=t->last;v.connected_count=(uint8_t)usm3_ui_count(t->last.connected_mask);v.ready_count=(uint8_t)usm3_ui_count(t->last.ready_mask);
    v.can_ready=t->last.phase==USM3_UI_FORMING;
    v.can_start=v.can_ready&&t->last.local_slot==0&&t->last.connected_mask==USM3_UI_ALL&&t->last.ready_mask==USM3_UI_ALL;
    v.event_visible=t->last.original_event_verified&&t->last.event.type!=USM3_UI_EVENT_NONE;
    return v;
}
static inline void usm3_ui_reset(USM3UITracker*t){if(t)memset(t,0,sizeof *t);}
