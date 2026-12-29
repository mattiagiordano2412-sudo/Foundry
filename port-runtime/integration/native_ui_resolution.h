#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
typedef struct {int w,h;} USMUiSize;
static inline USMUiSize usm_ui_render_size(int baseW,int baseH,int pct,int dw,int dh,bool native){
 if(baseW<160||baseH<90)return (USMUiSize){160,90};
 if(pct<1)pct=1;
 if(pct>100)pct=100;
 int w=(baseW*pct/100)&~1,h=(baseH*pct/100)&~1;if(w<160)w=160;if(h<90)h=90;
 if(native&&dw>=160&&dh>=90&&(int64_t)dw*dh<=4200000&&llabs((int64_t)dw*baseH-(int64_t)dh*baseW)*100<=2*(int64_t)dh*baseW){w=dw&~1;h=dh&~1;}
 return (USMUiSize){w,h};
}
