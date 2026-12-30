#include "touch_layout.h"
#include <assert.h>
#include <stdio.h>
static bool has(USMUIKey *keys,size_t n,int a){for(size_t i=0;i<n;i++)if(keys[i].action==a)return true;return false;}
int main(void){
 const float cases[][4]={{0,0,568,320},{11,7,546,306},{48,0,756,369},{59,0,814,409},{47,13,750,361},{0,0,736,320},{47,0,674,320},{14,8,486,248},{0,0,380,220}};
 unsigned states=0;for(unsigned k=0;k<sizeof cases/sizeof *cases;k++)for(unsigned live=0;live<16;live++)for(unsigned tools=0;tools<2;tools++)for(unsigned prompt=0;prompt<64;prompt++){
  const float*c=cases[k];USMUIKey keys[USM_UI_MAX_KEYS],neutral[USM_UI_MAX_KEYS];size_t n=usm_ui_layout_context(keys,c[0],c[1],c[2],c[3],USM_TOUCH_WORLD,false,tools,prompt,live),m=usm_ui_layout(neutral,c[0],c[1],c[2],c[3],USM_TOUCH_WORLD,false,tools,0);
  assert(n>=2&&n<=USM_UI_MAX_KEYS);assert(has(keys,n,USM_PAUSE)&&has(keys,n,USM_UI_TOOLS));
  for(int a=0;a<6;a++)if(a!=USM_ZIP||!(live&USM_UI_LIVE_SPIDER))assert(has(keys,n,a)==usm_ui_show_world(a,live,tools,prompt));
  if(live&USM_UI_LIVE_SPIDER){assert(has(keys,n,USM_UI_WEBZIP)==usm_ui_show_world(USM_ZIP,live,tools,prompt));if(prompt&(1u<<USM_ZIP))assert(has(keys,n,USM_ZIP));}
  if(!tools&&(live&USM_UI_LIVE_SWING)&&!(live&(USM_UI_LIVE_COMBAT|USM_UI_LIVE_ESCAPE))&&!prompt){assert(has(keys,n,USM_SWING)&&has(keys,n,(live&USM_UI_LIVE_SPIDER)?USM_UI_WEBZIP:USM_ZIP)&&has(keys,n,USM_JUMP)&&!has(keys,n,USM_PUNCH)&&!has(keys,n,USM_KICK));}
  if(!tools&&(live&USM_UI_LIVE_ESCAPE)&&!prompt)assert(n==2);
  for(size_t i=0;i<n;i++){
   assert(keys[i].w>=44&&keys[i].h>=44&&keys[i].x>=c[0]&&keys[i].y>=c[1]&&keys[i].x+keys[i].w<=c[0]+c[2]&&keys[i].y+keys[i].h<=c[1]+c[3]);
   assert(keys[i].action!=USM_UI_BANK);
   for(size_t j=0;j<i;j++)assert(keys[i].x>=keys[j].x+keys[j].w||keys[i].x+keys[i].w<=keys[j].x||keys[i].y>=keys[j].y+keys[j].h||keys[i].y+keys[i].h<=keys[j].y);
   if(keys[i].action<6||keys[i].action==USM_UI_WEBZIP){assert(keys[i].y>=c[1]+c[3]*.40f);if(keys[i].action!=USM_ZIP||!(live&USM_UI_LIVE_SPIDER))for(size_t j=0;j<m;j++)if(neutral[j].action==(keys[i].action==USM_UI_WEBZIP?USM_ZIP:keys[i].action))assert(keys[i].x==neutral[j].x&&keys[i].y==neutral[j].y);}
  }states++;
 }
 printf("R9 %u real-context layout states: stable visible positions, no overlap, 44pt minimum, reserved top radar, swing and escape hiding, all prompts restored PASS\n",states);
}
