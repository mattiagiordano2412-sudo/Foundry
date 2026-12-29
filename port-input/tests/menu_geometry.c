#include "../menu_layout.h"
#include <assert.h>
#include <stdio.h>
static USMMenuHit hit(float x,float y,int top,int n){return usm_menu_hit(x/1280.f,y/720.f,top,n);}
int main(void){
 int n=16;
 for(int i=0;i<5;i++){USMMenuHit h=hit(80+224*i+112,70,0,n);assert(h.kind==USM_HIT_TAB&&h.index==i);}
 for(int top=0;top<=9;top++)for(int i=0;i<7;i++){
  float y=112+i*62+31;USMMenuHit h=hit(200,y,top,n);assert(h.kind==USM_HIT_ROW&&h.index==top+i);
  h=hit(750,y,top,n);assert(h.kind==USM_HIT_PREV&&h.index==top+i);
  h=hit(1160,y,top,n);assert(h.kind==USM_HIT_NEXT&&h.index==top+i);
 }
 assert(hit(1154,656,0,n).kind==USM_HIT_CLOSE);
 assert(hit(1100,656,0,n).kind==USM_HIT_NONE);
 assert(hit(1199,681,0,n).kind==USM_HIT_NONE);
 assert(hit(200,510,0,2).kind==USM_HIT_NONE);
 assert(hit(10,300,0,n).kind==USM_HIT_NONE);
 assert(hit(120,105,0,n).kind==USM_HIT_NONE);
 puts("221 menu geometry checks: tabs, rows, arrows, scroll, close and empty area PASS");
}
