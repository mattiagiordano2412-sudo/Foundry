#include "hero_motion.h"
#include "touch_layout.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 unsigned n=0;
 for(unsigned v=0;v<2;v++)for(unsigned slot=0;slot<2;slot++)for(unsigned hero=0;hero<5;hero++)for(unsigned state=0;state<12;state++){
  int x=usm_motion_classify(v?0x87ead8u:0,slot?0x449a70u:0,hero,state);
  assert(x==((v&&slot&&hero==1&&state<=7)?(state==3):(-1)));n++;
 }
 assert(!usm_motion_fresh(0,0));assert(!usm_motion_fresh(100,101));assert(usm_motion_fresh(250000001,1));assert(!usm_motion_fresh(250000002,1));n+=4;
 for(unsigned state=0;state<8;state++){
   int m=usm_motion_classify(0x87ead8,0x449a70,1,state);
   for(unsigned a=0;a<6;a++){
     float x=usm_ui_opacity(a,false,0,false,m==1);
     if(state!=3)assert(x==.72f);else assert(x>=.49f);
     assert(usm_ui_opacity(a,true,0,false,m==1)==1.f);n+=2;
   }
 }
 USMUIKey k[USM_UI_MAX_KEYS];size_t z=usm_ui_layout(k,0,0,844,390,USM_TOUCH_WORLD,false,false,0);unsigned mask=0;
 for(unsigned i=0;i<z;i++)if(k[i].action<6)mask|=1u<<k[i].action;
 assert(mask==63);n++;
 printf("actual swing visual policy: %u checks PASS\n",n);
}
