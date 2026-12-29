#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <math.h>
/* Experimental: only actual post-dismiss S01 transition signature observed
 * in original data. Does not advance mission or modify panel animation. */
static inline bool panel_scope_ok(uint32_t ret,uint32_t owner_vt,uint32_t type,uint8_t mode,uint8_t clip,uint8_t hidden,
 bool world,bool menu,bool loading,bool mini,bool modal,bool exact_dead_mark,bool cut,bool hero,
 float l,float t,float r,float b){
 return ret==0x73a195u&&owner_vt==0x8aa32cu&&type==0&&mode==24&&clip==1&&!hidden&&
 world&&!menu&&!loading&&!mini&&!modal&&exact_dead_mark&&!cut&&hero&&
 isfinite(l)&&isfinite(t)&&isfinite(r)&&isfinite(b)&&
 fabsf(l+1)<.001f&&fabsf(t+.968104f)<.002f&&fabsf(r+.580914f)<.002f&&fabsf(b-1)<.001f;
}
static inline bool panel_dead_mark(uint64_t now,uint64_t last,uint64_t direct,bool valid){
 return !valid&&last&&direct>=last&&direct-last<4000000ull&&now>=direct&&now-last<350000000ull;
}
static inline bool panel_sense_header_hash(unsigned n,uint32_t h){
 return (n==13&&h==0xdc958bceu)||(n==17&&h==0xf269cd7eu)||
        (n==12&&h==0x7fe1cf59u)||(n==15&&h==0x801ecabcu)||(n==17&&h==0xd57aaa6du);
}
static inline bool panel_default_camera(uint32_t parent,uint32_t main,uint32_t page,uint32_t camera){
 return parent==0x741c50u&&main&&page==main&&camera==main;
}
static inline bool panel_follow_rect(float l,float t,float r,float b){
 return isfinite(l)&&isfinite(t)&&isfinite(r)&&isfinite(b)&&fabsf(l+1)<.001f&&
 fabsf(t+.874668f)<.002f&&fabsf(r+.292644f)<.002f&&fabsf(b-1)<.001f;
}
static inline bool panel_follow_context(uint64_t now,uint64_t opened,uint32_t owner,uint32_t saved_owner,uint32_t mission,uint32_t saved_mission,uint32_t hero,uint32_t saved_hero,bool punchkick){
 return punchkick&&opened&&now>=opened&&now-opened<=30000000000ull&&owner&&owner==saved_owner&&mission&&mission==saved_mission&&hero&&hero==saved_hero;
}
static inline bool panel_session_retire(uint64_t now,uint64_t opened,uint32_t hero,uint32_t saved_hero,uint32_t mission,uint32_t saved_mission,int type){
 return opened&&(now<opened||now-opened>30000000000ull||(hero&&hero!=saved_hero)||(mission&&mission!=saved_mission)||(type>=0&&type!=3));
}
