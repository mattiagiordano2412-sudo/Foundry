#include "touch_layout.h"
#include <assert.h>
#include <stdio.h>
static bool has(USMUIKey *keys,size_t n,int a){for(size_t i=0;i<n;i++)if(keys[i].action==a)return true;return false;}
int main(void){
 const float cases[][4]={{0,0,568,320},{11,7,546,306},{48,0,756,369},{59,0,814,409},{47,13,750,361},{0,0,736,320},{47,0,674,320},{14,8,486,248},{0,0,380,220}};
 unsigned states=0;for(unsigned k=0;k<sizeof cases/sizeof *cases;k++)for(unsigned live=0;live<16;live++)for(unsigned tools=0;tools<2;tools++)for(unsigned paired=0;paired<2;paired++)for(unsigned low=0;low<64;low++){
  const uint32_t prompt=low|(paired?USM_PROMPT_PAIRED:0);
  const float*c=cases[k];USMUIKey keys[USM_UI_MAX_KEYS],neutral[USM_UI_MAX_KEYS];size_t n=usm_ui_layout_context(keys,c[0],c[1],c[2],c[3],USM_TOUCH_WORLD,false,tools,prompt,live),m=usm_ui_layout_context(neutral,c[0],c[1],c[2],c[3],USM_TOUCH_WORLD,false,tools,0,live);
  assert(n>=2&&n<=USM_UI_MAX_KEYS);assert(has(keys,n,USM_PAUSE)&&has(keys,n,USM_UI_TOOLS));
  const bool spider=(live&USM_UI_LIVE_SPIDER)!=0,hold=mc_active().hold_swing;
  for(int a=0;a<6;a++)if(a!=USM_ZIP||!spider){
   bool expected=usm_ui_show_world(a,live,tools,prompt);
   if(spider&&hold&&a==USM_SWING)expected=false;
   if(spider&&hold&&a==USM_JUMP&&(live&USM_UI_LIVE_ESCAPE)&&(prompt&(1u<<USM_SWING)))expected=true;
   assert(has(keys,n,a)==expected);
  }
  if(spider){
   const bool escaping=(live&USM_UI_LIVE_ESCAPE)!=0;
   assert(has(keys,n,USM_UI_WEBZIP)==(!escaping||usm_ui_show_world(USM_ZIP,live,tools,prompt)));
   const bool raw=tools||(prompt&(1u<<USM_ZIP))||((live&USM_UI_LIVE_COMBAT)&&!escaping);
   assert(has(keys,n,USM_ZIP)==raw);
  }
  if(!tools&&(live&USM_UI_LIVE_SWING)&&!(live&(USM_UI_LIVE_COMBAT|USM_UI_LIVE_ESCAPE))&&!prompt){assert(has(keys,n,USM_SWING)==!(spider&&hold));assert(has(keys,n,spider?USM_UI_WEBZIP:USM_ZIP)&&has(keys,n,USM_JUMP)&&!has(keys,n,USM_PUNCH)&&!has(keys,n,USM_KICK));}
  if(!tools&&(live&USM_UI_LIVE_ESCAPE)&&!prompt)assert(n==2);
  for(size_t i=0;i<n;i++){
   assert(keys[i].w>=44&&keys[i].h>=44&&keys[i].x>=c[0]&&keys[i].y>=c[1]&&keys[i].x+keys[i].w<=c[0]+c[2]&&keys[i].y+keys[i].h<=c[1]+c[3]);
   assert(keys[i].action!=USM_UI_BANK);
   for(size_t j=0;j<i;j++)assert(keys[i].x>=keys[j].x+keys[j].w||keys[i].x+keys[i].w<=keys[j].x||keys[i].y>=keys[j].y+keys[j].h||keys[i].y+keys[i].h<=keys[j].y);
   if(keys[i].action<6||keys[i].action==USM_UI_WEBZIP){assert(keys[i].y>=c[1]+c[3]*.40f);for(size_t j=0;j<m;j++)if(neutral[j].action==keys[i].action)assert(keys[i].x==neutral[j].x&&keys[i].y==neutral[j].y);}
  }
  /* Independently verify the replacement target; do not infer expected
   * visibility from the same helper being tested. */
  if(spider&&hold&&(live&USM_UI_LIVE_ESCAPE)&&!tools&&prompt==(1u<<USM_SWING)){
   assert(n==3&&has(keys,n,USM_JUMP)&&!has(keys,n,USM_SWING));
   assert(usm_ui_prompt_for_key(USM_JUMP,live,prompt,hold)&(1u<<USM_JUMP));
  }
  if(spider&&(live&USM_UI_LIVE_ESCAPE)&&!tools&&prompt==USM_PROMPT_PAIRED){
   assert(n==3&&has(keys,n,USM_UI_WEBZIP)&&!has(keys,n,USM_ZIP));
  }
  if(spider&&!tools&&prompt==(1u<<USM_ZIP)){
   assert(has(keys,n,USM_ZIP));
   assert(usm_ui_prompt_for_key(USM_ZIP,live,prompt,hold)&(1u<<USM_ZIP));
   assert(!(usm_ui_prompt_for_key(USM_UI_WEBZIP,live,prompt,hold)&(1u<<USM_ZIP)));
  }
  if(spider&&!tools&&prompt==USM_PROMPT_PAIRED){
   assert(has(keys,n,USM_UI_WEBZIP));
   assert(usm_ui_prompt_for_key(USM_UI_WEBZIP,live,prompt,hold)&(1u<<USM_ZIP));
   assert(!(usm_ui_prompt_for_key(USM_ZIP,live,prompt,hold)&(1u<<USM_ZIP)));
  }
  states++;
 }
 printf("R11 %u real-context layout states: stable positions within context, no overlap, 44pt minimum, hold-to-swing, paired Webzip and raw L2 PASS\n",states);
}
