#include "logic_vm.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static USMLogicVM*open_vm(const char*path){FILE*f=fopen(path,"rb");assert(f);char b[65536];size_t n=fread(b,1,sizeof b,f);fclose(f);return usm_logic_new(b,n);}
static USMLogicVM*text(const char*s){return usm_logic_new(s,strlen(s));}
int main(void){
 USMLogicVM*a=open_vm("camera_stock.lua"),*b=open_vm("camera_v2.lua");assert(a&&b);int x,y,z,w;unsigned diff=0,checks=0;clock_t t=clock();for(int i=-32768;i<32768;i+=37){for(int j=-32768;j<32768;j+=977){assert(usm_logic_camera(a,i,j,0,0,1000,&x,&y));assert(usm_logic_camera(b,i,j,0,0,1000,&z,&w));assert(x==(i==-32768?32767:-i));int e=-j*3;if(e>16384)e=16384;if(e<-16384)e=-16384;assert(y==e);if(x!=z||y!=w)diff++;checks++;}}
 printf("Same signed shell VM: %u exact stock samples, %u changed nonlinear camera samples; %.3fs; max heap %zu/%zu bytes\n",checks,diff,(double)(clock()-t)/CLOCKS_PER_SEC,usm_logic_heap_peak(a),usm_logic_heap_peak(b));assert(diff>checks*9/10);int32_t args[4]={2,1,1,0},out=99;assert(usm_logic_run(b,USM_LOGIC_CONTEXT,args,4,&out,1)&&out==0);args[3]=1;assert(usm_logic_run(b,USM_LOGIC_CONTEXT,args,4,&out,1)&&out==1);assert(!usm_logic_run(a,USM_LOGIC_CONTEXT,args,4,&out,1));
 usm_logic_free(a);usm_logic_free(b);assert(!text("return {abi=1,bad=function() end}"));assert(!text("return {abi=2,camera=function() return 0,0 end}"));assert(!text("return {camera=function() return 0,0 end}"));assert(!text("while true do end"));assert(!text("return {camera=5}"));assert(!text("return os.execute('id')"));assert(!text("return require('ffi')"));char invalid[]={27,'L','u','a'};assert(!usm_logic_new(invalid,sizeof invalid));
 const char *bad[]={"return {abi=1,camera=function() while true do end end}","return {abi=1,camera=function() return os.execute('id'),0 end}","return {abi=1,camera=function() return 999999,0 end}","return {abi=1,camera=function() return 0/0,0 end}","return {abi=1,camera=function() local a={} for i=1,10000000 do a[i]=i end return 0,0 end}"};for(unsigned k=0;k<sizeof bad/sizeof *bad;k++){USMLogicVM*m=text(bad[k]);assert(m);x=123;y=456;assert(!usm_logic_camera(m,1,2,0,0,1000,&x,&y)&&x==123&&y==456&&usm_logic_failures(m)==1);assert(!usm_logic_camera(m,1,2,0,0,1000,&x,&y));usm_logic_free(m);}puts("Unknown hooks, OS/loader access, binary blobs, excessive allocations, infinite loops, invalid results: fail closed; stock fallback unchanged PASS");}
