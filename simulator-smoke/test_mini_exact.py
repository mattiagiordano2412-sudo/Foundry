from pathlib import Path
import tempfile,subprocess
p=Path(__file__).parent
s=(p.parent/'ios-runtime-draft/hud_fix.c').read_text();i=s.index('static bool r8_mini_measure(');j=s.index('static float r8_mini_x',i)
fn=s[i:j]
head=r'''
#include <assert.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdatomic.h>
#include <stddef.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
static unsigned char mem[0x8000];
static bool title_mem(uint32_t p,size_t n){return p&&n&&p<sizeof mem&&n<=sizeof mem-p;}
static uint32_t LD32(uint32_t p){uint32_t x;assert(title_mem(p,4));memcpy(&x,mem+p,4);return x;}
static float LDF32(uint32_t p){float x;assert(title_mem(p,4));memcpy(&x,mem+p,4);return x;}
static unsigned LD8(uint32_t p){assert(title_mem(p,1));return mem[p];}
static void ST32(uint32_t p,uint32_t x){assert(title_mem(p,4));memcpy(mem+p,&x,4);}
static void STF32(uint32_t p,float x){assert(title_mem(p,4));memcpy(mem+p,&x,4);}
typedef struct{float sx,sy,off,d;} Hud;
static bool hud_get(Hud*h){*h=(Hud){.6163f,1,160,1.623};return true;}
typedef struct{float cx,bot,f;bool valid;} R8Mini;
static _Atomic int r8_mini_left_milli;
'''
tail=r'''
static void rect(uint32_t c,float l,float t,float r,float b){
 uint32_t q=c+0x14;float a[4][2]={{l,t},{l,b},{r,t},{r,b}};
 for(unsigned i=0;i<4;i++){STF32(q+20*i,a[i][0]);STF32(q+20*i+4,a[i][1]);}
 mem[c+0x78]=1;
}
int main(void){
 uint32_t a=0x1000,p=0x2000,list=0x3000,c=0x4000,c2=0x5000;R8Mini f;
 ST32(a+0xb0,1);ST32(a+0xa0,p);ST32(p+0x20,1);ST32(p+0x24,list);ST32(list,c);
 rect(c,48,364,434,423);
 assert(r8_mini_measure(a,&f));assert(f.valid);assert(fabsf(f.cx-241)<.001);assert(f.bot==423);
 assert(f.f>1.14&&f.f<1.17);assert(atomic_load(&r8_mini_left_milli)>240&&atomic_load(&r8_mini_left_milli)<250);
 ST32(p+0x30,1);assert(!r8_mini_measure(a,&f));ST32(p+0x30,0);
 ST32(p+0x20,33);assert(!r8_mini_measure(a,&f));ST32(p+0x20,1);
 mem[c+0x78]=0;assert(!r8_mini_measure(a,&f));mem[c+0x78]=1;
 ST32(list,0x7fff);assert(!r8_mini_measure(a,&f));ST32(list,c);
 STF32(c+0x14,NAN);assert(!r8_mini_measure(a,&f));rect(c,48,364,434,423);
 ST32(p+0x20,2);ST32(list+4,c2);rect(c2,50,365,450,424);assert(r8_mini_measure(a,&f));assert(f.cx==249&&f.bot==424);
 mem[c2+0x78]=0;assert(r8_mini_measure(a,&f));assert(f.cx==241&&f.bot==423);
 puts("15 actual nested-list geometry and pointer assertions passed");
}
'''
with tempfile.TemporaryDirectory() as d:
 d=Path(d);f=d/'mini.c';f.write_text(head+fn+tail);exe=d/'test'
 subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror',str(f),'-lm','-o',str(exe)],check=True)
 subprocess.run([str(exe)],check=True)

