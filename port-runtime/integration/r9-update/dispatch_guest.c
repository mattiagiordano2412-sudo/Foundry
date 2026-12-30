#include "dispatch_guest.h"
#include "core_startup.h"
#include <string.h>
#include <stdatomic.h>
static _Atomic(uintptr_t) pinned_ctx;static _Atomic bool dispatch_failed;static _Atomic uint64_t dispatch_success;
void dispatch_guest_pin_ctx(Ctx*c){atomic_store(&pinned_ctx,(uintptr_t)c);}
bool dispatch_guest_failed(void){return atomic_load(&dispatch_failed);}
uint64_t dispatch_guest_successful_calls(void){return atomic_load(&dispatch_success);}
static bool invalid_dispatch(void){atomic_store(&dispatch_failed,true);return false;}
void dispatch_guest_record_external(bool ok){if(ok)atomic_fetch_add(&dispatch_success,1);else atomic_store(&dispatch_failed,true);}
/* Native thread-safe after startup bind; immutable until all guest execution stopped. */
static DispatchProgram time_program,mask_program,clock_program;
bool dispatch_guest_install(const DispatchProgram*p){
 if(!p||!p->count||p->count>DISPATCH_MAX_OPS)return false;
 DispatchProgram*d=p->id==DISPATCH_ID_TIME?&time_program:p->id==DISPATCH_ID_MASK?&mask_program:p->id==DISPATCH_ID_CLOCK?&clock_program:0;
 if(!d||p->version<=d->version)return false;*d=*p;return true;
}
bool dispatch_guest_install_set(const DispatchSet*set){
 if(!set||!set->count||set->count>DISPATCH_MAX_ENTRIES)return false;
 DispatchProgram t={0},m={0},k={0};uint32_t version=set->program[0].version;
 if(version<=time_program.version||version<=mask_program.version||version<=clock_program.version)return false;
 for(unsigned i=0;i<set->count;i++){
   const DispatchProgram*p=&set->program[i];if(p->id==DISPATCH_ID_SWING_ENTRY){if(p->version!=version||!p->count||p->count>DISPATCH_MAX_OPS||p->arity!=1)return false;continue;}DispatchProgram*d=p->id==DISPATCH_ID_TIME?&t:p->id==DISPATCH_ID_MASK?&m:p->id==DISPATCH_ID_CLOCK?&k:0;
   if(!d||d->count||p->version!=version||!p->count||p->count>DISPATCH_MAX_OPS||
      p->arity!=(p->id==DISPATCH_ID_CLOCK?3u:1u))return false;
   *d=*p;
 }
 /* All validated; omitted modules reset to native for new complete selected record. */
 time_program=t;mask_program=m;clock_program=k;return true;
}
void dispatch_guest_clear(void){atomic_store(&pinned_ctx,0);atomic_store(&dispatch_failed,false);atomic_store(&dispatch_success,0);memset(&time_program,0,sizeof time_program);memset(&mask_program,0,sizeof mask_program);memset(&clock_program,0,sizeof clock_program);}
typedef struct {uint32_t addr,prior,value;} GuestWrite;
static bool overlap(uint32_t a,uint32_t b){return a<=b?b-a<4:a-b<4;}
/* No module-provided addresses. Checked snapshots→all validation→commit exact original writes. */
static bool clock_transaction(Ctx*c,const DispatchProgram*p){
    uint32_t sp=c->esp,clock=c->ecx;
    if((clock|sp)&3u)return false;
    if(!dispatch_guest_span(0x968518u,4)||LD32(0x968518u)!=clock||
       clock>UINT32_MAX-0x68u||!dispatch_guest_span(clock,0x6cu)||
       sp<8||sp>UINT32_MAX-12||!dispatch_guest_span(sp-8,20)||
       LD32(sp)!=0x676d60u)return false; /* only original game_time_advance script wrapper return */
    uint32_t field=clock+0x68u;
    /* Prevent alias between clock and original stack return/arguments/scratch. */
    if(overlap(field,0x968518u))return false;
    for(unsigned i=0;i<5;i++)if(overlap(field,sp-8+4*i)||overlap(0x968518u,sp-8+4*i))return false;
    uint32_t old=LD32(field),hour=LD32(sp+4),minute=LD32(sp+8),ra=LD32(sp),result;
    if(hour>23||minute>59||old>UINT32_MAX-86400u)return false;
    GuestWrite tx[3]={{field,old,0},{sp-4,LD32(sp-4),c->esi},{sp-8,LD32(sp-8),c->edi}};
    const uint32_t args[3]={old,hour,minute};
    if(!dispatch_eval_multi(p,args,3,&result))return invalid_dispatch();
    /* Output must preserve monotonic clock and second phase, advance <1 day.
       This does not grant authorization to change actual story clocks; fixture-only. */
    if(result<old||result-old>=86400u||(result-old)%60u)return invalid_dispatch();
    tx[0].value=result;
    if(LD32(0x968518u)!=clock||LD32(sp)!=ra||LD32(sp+4)!=hour||LD32(sp+8)!=minute)return false;
    /* Real integration must be game-thread-only with manager lifetime pinned. No OS API. */
    for(unsigned i=0;i<3;i++)if(!dispatch_guest_span(tx[i].addr,4)||LD32(tx[i].addr)!=tx[i].prior)return false;
    for(unsigned i=0;i<3;i++)ST32(tx[i].addr,tx[i].value);
    c->eax=result;c->edx=(old/60u)%1440u;c->target=ra;c->esp=sp+12;
    return true;
}
bool dispatch_guest_try(uint32_t id,Ctx*c){
 if(!core_running()||!c||(uintptr_t)c!=atomic_load(&pinned_ctx)||atomic_load(&dispatch_failed))return false;
 const DispatchProgram*p=id==DISPATCH_ID_TIME?&time_program:id==DISPATCH_ID_MASK?&mask_program:id==DISPATCH_ID_CLOCK?&clock_program:0;
 if(!p||!p->count)return false;
 if(id==DISPATCH_ID_CLOCK){bool ok=clock_transaction(c,p);if(ok)atomic_fetch_add(&dispatch_success,1);return ok;}
 uint32_t arg,result,ra;
 /* All guest offsets chosen by compiled original ABI adapter, never by interpreted module. */
 if(id==DISPATCH_ID_TIME){
  if(c->ecx>UINT32_MAX-0x68u||!dispatch_guest_span(c->ecx+0x68u,4)||
     c->esp>UINT32_MAX-4||!dispatch_guest_span(c->esp,4))return false;
  arg=LD32(c->ecx+0x68u);ra=LD32(c->esp);
  if(!dispatch_eval(p,arg,&result)||result>=86400u)return invalid_dispatch();
  /* Commit native return ABI only after successful module evaluation. */
  c->eax=result;c->edx=result;c->ecx=86400u;c->target=ra;c->esp+=4;
 }else{
  if(c->esp<4||c->esp>UINT32_MAX-8||!dispatch_guest_span(c->esp-4,12))return false;
  arg=LD32(c->esp+4);ra=LD32(c->esp);
  if(!dispatch_eval(p,arg,&result)||result>42u)return invalid_dispatch();
  /* Original saves ESI to guest scratch slot, preserves ESI and callee-saved registers. */
  ST32(c->esp-4,c->esi);c->eax=result;c->edx=arg;c->ecx=30;c->target=ra;c->esp+=8;
 }
 atomic_fetch_add(&dispatch_success,1);return true;
}
