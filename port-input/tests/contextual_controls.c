#include "touch_layout.h"
#include <assert.h>
#include <stdio.h>
static bool has(USMUIKey *keys,size_t n,int a){for(size_t i=0;i<n;i++)if(keys[i].action==a)return true;return false;}
int main(void){
 // Actual owner 1536x709 landscape ratio and safe phone viewport extremes.
 const float cases[][4]={{0,0,568,320},{11,7,546,306},{48,0,756,369},{59,0,814,409},{47,13,750,361},{0,0,736,320},{47,0,674,320},{14,8,486,248}};
 unsigned states=0;
 for(unsigned k=0;k<sizeof cases/sizeof *cases;k++)for(unsigned m=0;m<3;m++)for(unsigned tools=0;tools<2;tools++)for(unsigned prompt=0;prompt<64;prompt++){
  const float *c=cases[k];USMUIKey a[USM_UI_MAX_KEYS],neutral[USM_UI_MAX_KEYS];size_t n=usm_ui_layout(a,c[0],c[1],c[2],c[3],(USMTouchMode)m,false,tools,prompt),b=usm_ui_layout(neutral,c[0],c[1],c[2],c[3],(USMTouchMode)m,false,tools,0);
  assert(n==b&&n&&n<=USM_UI_MAX_KEYS);for(size_t i=0;i<n;i++){
   assert(a[i].action==neutral[i].action&&a[i].x==neutral[i].x&&a[i].y==neutral[i].y&&a[i].w==neutral[i].w&&a[i].h==neutral[i].h);
   assert(a[i].w>=44&&a[i].h>=44&&a[i].x>=c[0]&&a[i].y>=c[1]&&a[i].x+a[i].w<=c[0]+c[2]&&a[i].y+a[i].h<=c[1]+c[3]);
   assert(a[i].action!=USM_UI_BANK);
   for(size_t j=0;j<i;j++)assert(a[i].x>=a[j].x+a[j].w||a[i].x+a[i].w<=a[j].x||a[i].y>=a[j].y+a[j].h||a[i].y+a[i].h<=a[j].y);
  }
  if(m==USM_TOUCH_CINEMATIC)assert(n==1&&a[0].action==USM_PAUSE&&a[0].w>=88);
  if(m==USM_TOUCH_WORLD)for(int z=0;z<6;z++)assert(has(a,n,z));
  if(m==USM_TOUCH_NATIVE_MENU&&tools)for(int z=0;z<6;z++)assert(has(a,n,z));
  states++;
 }
 unsigned alphas=0;for(int a=0;a<USM_ACTION_COUNT;a++)for(int held=0;held<2;held++)for(int p=0;p<64;p++)for(int esc=0;esc<2;esc++)for(int sw=0;sw<2;sw++){
  float x=usm_ui_opacity(a,held,p,esc,sw);assert(x>=.42f&&x<=1.f);if(held)assert(x==1.f);if(a<6&&!held&&(p&(1u<<a)))assert(x==.96f);alphas++;
 }
 assert(usm_ui_opacity(USM_ZIP,false,0,true,false)>usm_ui_opacity(USM_PUNCH,false,0,true,false));
 assert(usm_ui_opacity(USM_SWING,false,0,false,true)>usm_ui_opacity(USM_PUNCH,false,0,false,true));
 unsigned gates=0;for(int mask=0;mask<64;mask++){
  bool l=mask&1,m=mask&2,s=mask&4,n=mask&8,d=mask&16,t=mask&32;assert(usm_ui_suppress(l,m,s,n,d,t)==(l||m||s||(n&&d&&!t)));gates++;
 }
 printf("%u geometric states, %u visual states, %u context gates PASS\n",states,alphas,gates);
}
