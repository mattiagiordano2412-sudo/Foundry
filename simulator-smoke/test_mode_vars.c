#include "mode_vars.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static unsigned char data[4096];static int fail_at=-1,writes;
static bool span(void*x,uint32_t a,size_t n){(void)x;return a>=4&&a<sizeof data&&n<=sizeof data-a;}
static uint16_t r16(void*x,uint32_t a){(void)x;uint16_t v;memcpy(&v,data+a,2);return v;}
static uint32_t r32(void*x,uint32_t a){(void)x;uint32_t v;memcpy(&v,data+a,4);return v;}
static void w32(void*x,uint32_t a,uint32_t v){(void)x;if(writes++!=fail_at)memcpy(data+a,&v,4);}
static void w16(uint32_t a,uint16_t v){memcpy(data+a,&v,2);}
static void pair(uint32_t p,uint32_t val,uint32_t t){w16(p,0x1d01);w16(p+2,val>>16);w16(p+4,val);w16(p+6,0x1c11);w16(p+8,t>>16);w16(p+10,t);}
int main(void){ModeVars v={0};ModeMem m={span,r16,r32,w32,NULL};uint32_t p=256,q=512,a=1024,b=2048;w16(p,0x1d06);w16(p+4,0x0205);w16(p+6,0x10);w16(p+0x14,0x0305);w16(p+0x16,0xc);pair(p+8,0,a);pair(p+0x18,0x3f800000,a);w16(q,0x1d06);w16(q+4,0x1d06);w16(q+0x20,0x0205);w16(q+0x22,0x28);w16(q+0x48,0x0305);w16(q+0x4a,0x24);
 uint32_t field[]={b,b+0x18,b+0x1c};for(int i=0;i<3;i++){pair(q+0x24+12*i,i?0:0x3f800000,field[i]);pair(q+0x4c+12*i,i?0x3f800000:0,field[i]);}
 assert(mode_vars_capture(&v,&m,p));assert(!mode_vars_can_enter(&v,&m));assert(mode_vars_capture(&v,&m,q));w32(NULL,b,0x3f800000);
 assert(mode_vars_can_enter(&v,&m));fail_at=writes+2;assert(!mode_vars_enter(&v,&m));fail_at=-1;assert(mode_vars_can_enter(&v,&m));assert(mode_vars_enter(&v,&m));assert(r32(NULL,a)==0x3f800000&&r32(NULL,b)==0&&r32(NULL,field[1])==0x3f800000&&r32(NULL,field[2])==0x3f800000);w32(NULL,field[2],0);assert(mode_vars_restore(&v,&m));assert(mode_vars_can_enter(&v,&m));w16(q+0x6a+2,0xffff);assert(!mode_vars_can_enter(&v,&m));puts("Mode variable original operands, 4-value atomic game-thread transaction, fail rollback, restore and revalidation PASS");}
