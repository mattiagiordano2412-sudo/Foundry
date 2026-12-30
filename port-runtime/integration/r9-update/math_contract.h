#pragma once
typedef struct Ctx Ctx;
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
typedef struct {uint8_t root,offset;} MathSpan;
typedef struct {uint32_t id;uint8_t nr,nw,pop,xp;MathSpan read[16],write[9];uint8_t regs[3];const uint8_t*stock;size_t stock_size;void(*native)(Ctx*);void(*guarded)(Ctx*);} MathContract;
extern const MathContract contracts[];
extern const unsigned contract_count;
#define MATH_MAX 64
#define MATH_OPS 128
typedef struct {uint8_t op,arg;float imm;} MathOp;
typedef struct {const MathContract*c;unsigned nops;MathOp ops[MATH_OPS];} MathProgram;
typedef struct {uint32_t version;unsigned count;MathProgram p[MATH_MAX];} MathSet;
typedef bool(*MathVerify)(const uint8_t*,size_t,const uint8_t*,size_t,void*);
bool math_record_decode(const uint8_t*,size_t,uint32_t,const uint8_t[32],MathSet*); /* only AFTER authenticated outer validation */
bool math_load_signed(const uint8_t*,size_t,uint32_t,const uint8_t[32],MathVerify,void*,MathSet*);
bool math_decode_wasm(const MathContract*,const uint8_t*,size_t,MathProgram*);
bool math_eval(const MathProgram*,const float*,float*);
/* Native-only arena checks and exclusive guest-thread/lifetime pin required by caller.
 * Module receives numeric inputs only, never pointer or memory capabilities. */
bool math_guest_try(const MathProgram*,Ctx*,bool);
bool math_guest_try_ex(const MathProgram*,Ctx*,bool,bool*);
bool math_guest_span(uint32_t,uint32_t);
