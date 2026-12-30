#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#define DISPATCH_MAX_OPS 48
#define DISPATCH_SIG 256
#define DISPATCH_ID_TIME 0x5bb520u
#define DISPATCH_ID_MASK 0x5fda60u
#define DISPATCH_ID_CLOCK 0x5bb570u
#define USM_PATCH_WASM_ID 11u
#define DISPATCH_ID_SWING_ENTRY 0x45b637u /* exact native property callsite */
#define DISPATCH_MAX_ENTRIES 4u
typedef bool (*DispatchVerify)(const uint8_t*,size_t,const uint8_t*,size_t,void*);
typedef struct { uint8_t op; uint32_t arg; } DispatchOp;
typedef struct { uint32_t id,version; unsigned count,arity; DispatchOp ops[DISPATCH_MAX_OPS]; } DispatchProgram;
/* Only valid signed modules bound to exact ABI/build, entry ID, version. Never expose guest/host memory. */
bool dispatch_load(const uint8_t*,size_t,uint32_t min_version,const uint8_t build[32],DispatchVerify,void*,DispatchProgram*);
bool dispatch_eval(const DispatchProgram*,uint32_t arg,uint32_t*out);
bool dispatch_eval_multi(const DispatchProgram*,const uint32_t*args,unsigned arity,uint32_t*out);
typedef struct {unsigned count;DispatchProgram program[DISPATCH_MAX_ENTRIES];} DispatchSet;
/* Payload decoder only: caller MUST verify enclosing USMDATA2 signature and version first. */
bool dispatch_record_decode(const uint8_t*,size_t,uint32_t verified_version,const uint8_t build[32],DispatchSet*);

