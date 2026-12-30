/* Explicitly disabled math release must not link private descriptors and must
 * reject mixed legacy/math atomically, retaining ordinary legacy semantics. */
#include "core_aggregate.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#if !defined(USM_CORE_MATH_ENABLE) || USM_CORE_MATH_ENABLE
#error "This fixture tests the math-disabled release variant only"
#endif
static void u32(uint8_t*p,uint32_t v){p[0]=v;p[1]=v>>8;p[2]=v>>16;p[3]=v>>24;}
int main(void){
 static const uint8_t wasm[]={0,0x61,0x73,0x6d,1,0,0,0,1,6,1,0x60,1,0x7f,1,0x7f,3,2,1,0,7,7,1,3,'r','u','n',0,0,10,6,1,4,0,0x20,0,0x0b};
 uint8_t build[32]={1},legacy[48+8+sizeof wasm]={0};
 memcpy(legacy,"USMWASM1",8);u32(legacy+8,1);memcpy(legacy+12,build,32);u32(legacy+44,1);u32(legacy+48,DISPATCH_ID_TIME);u32(legacy+52,sizeof wasm);memcpy(legacy+56,wasm,sizeof wasm);
 DispatchSet d;MathSet m;uint32_t val=0;
 assert(core_record_decode(legacy,sizeof legacy,2,build,&d,&m)&&d.count==1&&m.count==0);
 assert(dispatch_eval(&d.program[0],42,&val)&&val==42);
 uint8_t mix[52+8+sizeof legacy+8+1]={0};memcpy(mix,"USMCORE2",8);u32(mix+8,2);u32(mix+12,2);memcpy(mix+16,build,32);u32(mix+48,1);u32(mix+52,CORE_SECTION_LEGACY);u32(mix+56,sizeof legacy);memcpy(mix+60,legacy,sizeof legacy);
 assert(core_record_decode(mix,60+sizeof legacy,2,build,&d,&m)&&d.count==1&&m.count==0);
 u32(mix+48,2);u32(mix+60+sizeof legacy,CORE_SECTION_MATH);u32(mix+64+sizeof legacy,1);
 assert(!core_record_decode(mix,sizeof mix,2,build,&d,&m)&&d.count==0&&m.count==0);
 puts("Math-disabled release: direct and aggregate legacy work; mixed math rejected atomically without private symbols");
}
