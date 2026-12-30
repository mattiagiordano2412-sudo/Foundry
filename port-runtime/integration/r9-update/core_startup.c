#include "core_startup.h"
#include "dispatch_guest.h"
#include "swing_contract.h"
#include <string.h>
#include <math.h>
#ifndef USM_CORE_LEGACY_ENABLE
#define USM_CORE_LEGACY_ENABLE 0
#endif
#ifndef USM_CORE_SWING_ENABLE
#define USM_CORE_SWING_ENABLE 0
#endif
#ifndef USM_CORE_MATH_ENABLE
#define USM_CORE_MATH_ENABLE 0
#endif
enum { OPEN,BUSY,PREPARED,RUNNING };
static _Atomic unsigned phase;
static uint32_t pending[USM_ENTRY_MAX_WORDS];
#if USM_CORE_MATH_ENABLE
static MathSet current_math;
#endif
static DispatchProgram swing;
static USMLogicVM *lua;
static _Atomic(uintptr_t) game_ctx;
#define CORE_LOGIC_IMPLEMENTED ((1u<<USM_LOGIC_CAMERA)|(1u<<USM_LOGIC_CONTEXT)|(1u<<USM_LOGIC_MOVEMENT)|(1u<<USM_LOGIC_CROWD)|(1u<<USM_LOGIC_QTE)|(1u<<USM_LOGIC_RENDER)|(1u<<USM_LOGIC_NETWORK))
static bool entry_index(uint32_t id,unsigned*k){
 return usm_private_entry_word_count>0&&usm_private_entry_word_count<=USM_ENTRY_MAX_WORDS&&
 usm_private_entry_index(id,k)&&*k<usm_private_entry_word_count*32u;
}
static void clear_pending(void){
 memset(pending,0,sizeof pending);memset(&swing,0,sizeof swing);
#if USM_CORE_MATH_ENABLE
 memset(&current_math,0,sizeof current_math);
#endif
 if(lua){usm_logic_free(lua);lua=NULL;}
 dispatch_guest_clear();atomic_store(&game_ctx,0);
}
bool core_running(void){return atomic_load_explicit(&phase,memory_order_acquire)==RUNNING;}
bool core_prepare_verified(const USMUpdateView*v){
 unsigned expected=OPEN;
 if(!v||!v->version||!atomic_compare_exchange_strong(&phase,&expected,BUSY))return false;
 if(!usm_private_entry_word_count||usm_private_entry_word_count>USM_ENTRY_MAX_WORDS||v->guest_dispatch.count>DISPATCH_MAX_ENTRIES||v->guest_math.count>MATH_MAX)goto fail;
 /* Deliberate all-or-nothing. Prepared root bits kept private until seal. */
 if(v->module.text){lua=usm_logic_new((const char*)v->module.text,v->module.length);if(!lua||(usm_logic_exports(lua)&~CORE_LOGIC_IMPLEMENTED))goto fail;}
 DispatchSet legacy={0};uint32_t prior=0;
 for(unsigned i=0;i<v->guest_dispatch.count;i++){
  const DispatchProgram*p=&v->guest_dispatch.program[i];unsigned k;
  if(p->id<=prior||p->version!=v->version||!p->count||p->count>DISPATCH_MAX_OPS)goto fail;prior=p->id;
  if(p->id==DISPATCH_ID_SWING_ENTRY){if(!USM_CORE_SWING_ENABLE||p->arity!=1)goto fail;swing=*p;continue;}
  if(!USM_CORE_LEGACY_ENABLE||!entry_index(p->id,&k)||p->arity!=(p->id==DISPATCH_ID_CLOCK?3u:1u))goto fail;
  if(p->id!=DISPATCH_ID_TIME&&p->id!=DISPATCH_ID_MASK&&p->id!=DISPATCH_ID_CLOCK)goto fail;
  pending[k>>5]|=UINT32_C(1)<<(k&31);legacy.program[legacy.count++]=*p;
 }
 if(legacy.count&&!dispatch_guest_install_set(&legacy))goto fail;
 if(v->guest_math.count){
#if USM_CORE_MATH_ENABLE
  if(v->guest_math.version!=v->version)goto fail;
  prior=0;
  for(unsigned i=0;i<v->guest_math.count;i++){
   const MathProgram*p=&v->guest_math.p[i];bool known=false;unsigned k;
   for(unsigned j=0;j<contract_count;j++)if(p->c==&contracts[j]){known=true;break;}
   if(!known||!p->nops||p->nops>MATH_OPS||p->c->id<=prior||!entry_index(p->c->id,&k))goto fail;
   prior=p->c->id;if(pending[k>>5]&(UINT32_C(1)<<(k&31)))goto fail;
   pending[k>>5]|=UINT32_C(1)<<(k&31);
  }
  current_math=v->guest_math;
#else
  goto fail;
#endif
 }
 atomic_store_explicit(&phase,PREPARED,memory_order_release);return true;
fail:
 clear_pending();atomic_store(&phase,OPEN);return false;
}
bool core_abort_prestart(void){
 unsigned expected=PREPARED;
 if(!atomic_compare_exchange_strong(&phase,&expected,BUSY))return expected==OPEN;
 clear_pending();atomic_store(&phase,OPEN);return true;
}
bool core_seal_workers(void){
 unsigned expected=PREPARED;
 if(!usm_private_entry_word_count||usm_private_entry_word_count>USM_ENTRY_MAX_WORDS)return false;
 if(!atomic_compare_exchange_strong(&phase,&expected,BUSY)){expected=OPEN;if(!atomic_compare_exchange_strong(&phase,&expected,BUSY))return false;}
 for(unsigned i=0;i<usm_private_entry_word_count;i++)atomic_store_explicit(&usm_entry_bits[i],pending[i],memory_order_release);
 atomic_store_explicit(&phase,RUNNING,memory_order_release);return true;
}
void core_pin_game_ctx(Ctx*c){if(!core_running()||!c)return;uintptr_t expected=0;if(atomic_compare_exchange_strong(&game_ctx,&expected,(uintptr_t)c))dispatch_guest_pin_ctx(c);}
bool usm_entry_try(uint32_t id,Ctx*c){
 unsigned k;if(!core_running()||!c||(uintptr_t)c!=atomic_load(&game_ctx)||!entry_index(id,&k)||!usm_entry_active(k)||dispatch_guest_failed())return false;
 switch(id){
 case DISPATCH_ID_TIME:case DISPATCH_ID_CLOCK:case DISPATCH_ID_MASK:return dispatch_guest_try(id,c);
 default:
#if USM_CORE_MATH_ENABLE
  for(unsigned i=0;i<current_math.count;i++)if(current_math.p[i].c->id==id){bool bad=false;bool ok=math_guest_try_ex(&current_math.p[i],c,true,&bad);if(ok||bad)dispatch_guest_record_external(ok);return ok;}
#endif
  return false;
 }
}
/* Native caller retains all actual swing owner/state/mode checks. */
float core_swing_value(float stock,bool eligible){
 if(!core_running()||!USM_CORE_SWING_ENABLE||!swing.count||dispatch_guest_failed())return stock;
 if(!eligible||!isfinite(stock)||stock<=0.f)return stock;
 uint32_t bits,r;memcpy(&bits,&stock,4);float next;
 if(!dispatch_eval(&swing,bits,&r)){dispatch_guest_record_external(false);return stock;}
 memcpy(&next,&r,4);if(!isfinite(next)||next<=0.f||(double)next<(double)stock*.9||(double)next>(double)stock*1.1){dispatch_guest_record_external(false);return stock;}
 dispatch_guest_record_external(true);return next;
}
USMLogicVM*core_lua_vm(void){return core_running()?lua:NULL;}
