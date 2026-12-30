#include "logic_bridge.h"
#include <stdio.h>
#include <assert.h>
#include <string.h>
#include <math.h>
int main(void){FILE*f=fopen("module_multi.lua","rb");assert(f);uint8_t b[65536];size_t n=fread(b,1,sizeof b,f);fclose(f);assert(usm_logic_install_signed_source(b,n));unsigned m=0,c=0;for(int x=-32768;x<=32767;x+=991)for(int y=-32768;y<=32767;y+=977){int ox=x,oy=y;assert(usm_logic_live_movement(x,y,x,y,&ox,&oy));assert(hypot(ox,oy)<=32768);m++;}for(unsigned live=0;live<16;live++)for(int a=0;a<6;a++)for(int base=0;base<2;base++)for(int forced=0;forced<2;forced++){bool v=usm_logic_live_context(a,live,base,forced);if(forced||base||live==0)assert(v==base);c++;}for(unsigned pool=10;pool<=12;pool++)for(int ext=0;ext<2;ext++)for(int i=0;i<1000;i+=13){int o=-1;assert(usm_logic_live_crowd(i,900,pool,ext,&o));assert(o>=0&&o<=i&&o<=900);}usm_logic_shutdown();int x=123,y=456;assert(!usm_logic_live_movement(0,0,0,0,&x,&y)&&x==123&&y==456);printf("Multi-domain interpreted bridge: %u movement + %u contextual safety cases; bounded crowd PASS\n",m,c);}
