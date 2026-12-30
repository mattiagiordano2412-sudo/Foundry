#include "swing_gate.h"
#include "swing_contract.h"
#include "dispatch_guest.h"
#include "usm_android.h"
#include "android_heap.h"
#include "pad.h"
#include "freeroam_session_mode.h"
#include <string.h>
#include <math.h>
#ifndef USM_EXPERIMENTAL_SWING_MODULE
#define USM_EXPERIMENTAL_SWING_MODULE 0
#endif
static DispatchProgram program;
static bool bound;
void swing_startup_clear(void){memset(&program,0,sizeof program);bound=false;}
bool swing_startup_bind(const DispatchSet *set){
 if(bound||!set||!set->count||set->count>DISPATCH_MAX_ENTRIES)return false;
 DispatchProgram fresh={0};
 for(unsigned i=0;i<set->count;i++)if(set->program[i].id==DISPATCH_ID_SWING_ENTRY){
  if(fresh.count||!set->program[i].count||set->program[i].count>DISPATCH_MAX_OPS||set->program[i].arity!=1)return false;
  fresh=set->program[i];
 }
 program=fresh;bound=true;return true;
}
#if USM_EXPERIMENTAL_SWING_MODULE
static bool span(uint32_t a,uint32_t n){return a&&n&&a<0x80000000u&&n<=0x80000000u-a&&usm_heap_contains(H(a))&&usm_heap_contains(H(a+n-1));}
extern bool usm_loading_active(void),usm_tutorial_pointer_active(void),usm_direct_menu_active(void);
#endif
float swing_entry_at_callsite(uint32_t state_object,float stock){
#if USM_EXPERIMENTAL_SWING_MODULE
 extern volatile int g_game_tid; if(gettid()!=g_game_tid||dispatch_guest_failed()||!isfinite(stock)||stock<=0.f)return stock;
 if(!program.count||!usm_free_mode_active()||usm_pad_context_mode()!=USM_TOUCH_WORLD||usm_pad_menu_is_open()||usm_loading_active()||usm_tutorial_pointer_active()||usm_direct_menu_active()||!usm_pad_actual_swing())return stock;
 if(!span(0x95c770u,4)||!span(0x968518u,4)||!span(state_object,0x10))return stock;
 uint32_t world=LD32(0x95c770u),manager=LD32(0x968518u);
 if(!span(world,0x234)||!span(manager,0x44)||LD32(manager+0x3c)||LD32(manager+0x40))return stock;
 uint32_t hero=LD32(world+0x230u);
 if(!span(hero,0x90)||LD32(hero)!=0x8846d0u||LD32(state_object+0xcu)!=hero)return stock;
 uint32_t ctl=LD32(hero+0x8cu);
 if(!span(ctl,0x424)||LD32(ctl)!=0x87ead8u||LD32(ctl+0x0cu)!=3u||LD32(ctl+0x420u)!=1u)return stock;
 uint32_t bits,result;memcpy(&bits,&stock,4);float next=stock;
 if(!dispatch_eval(&program,bits,&result)){dispatch_guest_record_external(false);return stock;}
 memcpy(&next,&result,4);if(!isfinite(next)||next<=0.f||(double)next<(double)stock*.9||(double)next>(double)stock*1.1){dispatch_guest_record_external(false);return stock;}
 dispatch_guest_record_external(true);return next;
#else
 (void)state_object;return stock;
#endif
}
