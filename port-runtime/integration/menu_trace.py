"""Read-only, bounded inventory of actual guest menu geometry. Opt-in via USM_MENU_TRACE=1.
Never assume cursor draw ECX is a menu manager. No guest writes, no raw entered text.
"""
CODE = r'''
#include <stdlib.h>
#include <stdbool.h>
#include "android_heap.h"
/* The allocator maps a contiguous RW arena. Validate both endpoints, guest overflow,
   and host uintptr overflow before touching any optional diagnostic byte. */
static bool menu_trace_range(uint32_t a,size_t n) {
    if(!rc_guest||!a||!n||a>=0x80000000u||n>(size_t)(0x80000000u-a))return false;
    uintptr_t base=(uintptr_t)rc_guest;
    if(base>UINTPTR_MAX-a||base+a>UINTPTR_MAX-(n-1))return false;
    return usm_heap_contains((const void*)(base+a))&&usm_heap_contains((const void*)(base+a+n-1));
}
static int menu_trace_on(void){
    static int enabled=-1;
    if(enabled<0){
#ifdef USM_MENU_TRACE
        enabled=1;
#else
        const char *s=getenv("USM_MENU_TRACE");enabled=s&&s[0]=='1'&&!s[1];
#endif
    }
    return enabled;
}
static uint64_t menu_trace_mix(uint64_t h,uint32_t v){return (h^v)*1099511628211ull;}
static bool menu_trace_new(uint64_t *seen,unsigned *used,unsigned cap,uint64_t h){
    for(unsigned i=0;i<*used;i++)if(seen[i]==h)return false;
    if(*used>=cap)return false;
    seen[(*used)++]=h;return true;
}
typedef struct {uint32_t w,vt,id,active,slot;int32_t l,t,r,b;} MenuTraceWidget;
static bool menu_trace_widget(uint32_t mgr,uint32_t w,MenuTraceWidget*v){
    if(!v||!menu_trace_range(w,0x30)||LD32(w+0x1c)!=mgr)return false;
    uint32_t vt=LD32(w);if(!menu_trace_range(vt,0x5c))return false;
    *v=(MenuTraceWidget){w,vt,LD32(w+0x2c),LD8(w+0x24),0,
        (int32_t)LD32(w+4),(int32_t)LD32(w+8),(int32_t)LD32(w+12),(int32_t)LD32(w+16)};
    return true;
}
static void menu_trace_inventory(uint32_t mgr,uint32_t ra){
    static uint64_t seen[16];static unsigned used;
    if(!menu_trace_on()||used>=16||!menu_trace_range(mgr,0x34))return;
    uint32_t list=LD32(mgr+0x14),n=LD32(mgr+0x1c);
    float sx=LDF32(mgr+0x2c),sy=LDF32(mgr+0x30);
    if(!n||n>256||!menu_trace_range(list,(size_t)n*4)||!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>32||sy>32)return;
    MenuTraceWidget rows[32];unsigned valid=0,invalid=0;
    uint64_t h=menu_trace_mix(1469598103934665603ull,mgr);h=menu_trace_mix(h,n);
    for(unsigned i=0;i<n;i++){
        MenuTraceWidget v;
        if(!menu_trace_widget(mgr,LD32(list+i*4),&v)){invalid++;continue;}
        h=menu_trace_mix(h,v.id);h=menu_trace_mix(h,v.vt);h=menu_trace_mix(h,v.active!=0);
        v.slot=i;if(valid<32)rows[valid++]=v;
    }
    if(!valid||!menu_trace_new(seen,&used,16,h))return;
    vlog("[MENUTRACE] inventory seq=%u mgr=%08x ra=%08x count=%u logged=%u invalid=%u scale=%.4f,%.4f\n",used,mgr,ra,n,valid,invalid,(double)sx,(double)sy);
    for(unsigned i=0;i<valid;i++){
        MenuTraceWidget v=rows[i];
        vlog("[MENUTRACE] widget seq=%u slot=%u id=%08x class=%08x active=%u box=%d,%d,%d,%d\n",used,v.slot,v.id,v.vt,v.active,v.l,v.t,v.r,v.b);
    }
}
static void menu_trace_rect(Ctx*c,uint32_t kind){
    static uint64_t seen[128];static unsigned used;
    if(!menu_trace_on()||used>=128||!menu_trace_range(c->esp,kind?24:20)||!menu_trace_range(c->ecx,0x30))return;
    uint32_t w=c->ecx,mgr=LD32(w+0x1c);MenuTraceWidget v;
    if(!menu_trace_range(mgr,0x34)||!menu_trace_widget(mgr,w,&v))return;
    uint32_t sp=c->esp,ra=LD32(sp),q[4]={LD32(sp+4),LD32(sp+8),LD32(sp+12),LD32(sp+16)};
    uint64_t h=menu_trace_mix(1469598103934665603ull,kind);h=menu_trace_mix(h,mgr);h=menu_trace_mix(h,v.id);h=menu_trace_mix(h,v.vt);h=menu_trace_mix(h,ra);
    for(unsigned i=0;i<4;i++)h=menu_trace_mix(h,q[i]);
    if(!menu_trace_new(seen,&used,128,h))return;
    vlog("[MENUTRACE] rect kind=%u mgr=%08x id=%08x class=%08x ra=%08x logical=%d,%d,%d,%d old=%d,%d,%d,%d style=%u\n",kind,mgr,v.id,v.vt,ra,(int32_t)q[0],(int32_t)q[1],(int32_t)q[2],(int32_t)q[3],v.l,v.t,v.r,v.b,kind?LD32(sp+20):0);
}
static void menu_trace_text(Ctx*c){
    static uint64_t seen[128];static unsigned used;
    if(!menu_trace_on()||!menu_trace_range(c->esp,44)||!menu_trace_range(c->ecx,0x34))return;
    uint32_t sp=c->esp,mgr=c->ecx,ra=LD32(sp),p=LD32(sp+4);
    menu_trace_inventory(mgr,ra);
    if(used>=128||!p)return;
    uint32_t q[4]={LD32(sp+8),LD32(sp+12),LD32(sp+16),LD32(sp+20)};
    /* Text is char bytes, verified by guest at 5b2535. No raw text or user-entered names in trace. */
    unsigned len=0;uint64_t th=1469598103934665603ull;
    for(;len<96;len++){if(p>UINT32_MAX-len||!menu_trace_range(p+len,1))return;uint8_t b=LD8(p+len);if(!b)break;th=menu_trace_mix(th,b);}
    uint32_t align=LD32(sp+28);float sx=LDF32(sp+32),sy=LDF32(sp+36);
    if(!isfinite(sx)||!isfinite(sy))return;
    uint64_t h=menu_trace_mix(th,mgr);h=menu_trace_mix(h,ra);h=menu_trace_mix(h,align);
    for(unsigned i=0;i<4;i++)h=menu_trace_mix(h,q[i]);
    if(!menu_trace_new(seen,&used,128,h))return;
    vlog("[MENUTRACE] text mgr=%08x ra=%08x fingerprint=%016llx n=%u box=%d,%d,%d,%d align=%u fontScale=%.4f,%.4f\n",mgr,ra,(unsigned long long)th,len,(int32_t)q[0],(int32_t)q[1],(int32_t)q[2],(int32_t)q[3],align,(double)sx,(double)sy);
}
'''
def transform(s):
    anchor='/* ---- menus: widgets keep pixel bounds for drawing and mouse hit tests; PC menus draw pretransformed vertices ---- */'
    assert s.count(anchor)==1
    s=s.replace(anchor,CODE+'\n'+anchor)
    for name,call in (('582e40','menu_trace_rect(c,0);'),('584fa0','menu_trace_rect(c,1);'),('5b24f0','menu_trace_text(c);')):
        anchor='void f_'+name+'(Ctx* c) {'
        assert s.count(anchor)==1
        s=s.replace(anchor,anchor+'\n    '+call+'\n    ')
    return s

