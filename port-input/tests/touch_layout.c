#include "../touch_layout.h"
#include "../touch_context.h"
#include <assert.h>
#include <stdio.h>
static bool has(const USMUIKey *k,size_t n,int a){for(size_t i=0;i<n;i++)if(k[i].action==a)return true;return false;}
static void verify(float l,float t,float w,float h,USMTouchMode mode,bool bank,bool tools,uint32_t prompt){
 USMUIKey k[USM_UI_MAX_KEYS];size_t n=usm_ui_layout(k,l,t,w,h,mode,bank,tools,prompt);
 assert(n>0&&n<=USM_UI_MAX_KEYS);
 assert(has(k,n,USM_PAUSE));
 if(mode!=USM_TOUCH_CINEMATIC)assert(has(k,n,USM_JUMP)&&has(k,n,USM_ACTION));
 if(mode==USM_TOUCH_WORLD){
  assert(!has(k,n,USM_UI_BANK)&&has(k,n,USM_UI_TOOLS));
  assert(has(k,n,USM_PUNCH)&&has(k,n,USM_KICK)&&has(k,n,USM_ZIP)&&has(k,n,USM_SWING));
  for(unsigned a=0;a<6;a++)if(prompt&(1u<<a))assert(has(k,n,(int)a));
  if(!prompt){assert(has(k,n,bank?USM_ZIP:USM_SWING));assert(has(k,n,bank?USM_KICK:USM_PUNCH));assert(n==(tools?11u:8u));}
 }else if(mode==USM_TOUCH_CINEMATIC)assert(n==1&&!has(k,n,USM_JUMP)&&!has(k,n,USM_ACTION));
 else if(tools){assert(has(k,n,USM_SWING)&&has(k,n,USM_PUNCH)&&has(k,n,USM_ZIP)&&has(k,n,USM_KICK));}
 else assert(!has(k,n,USM_SWING)&&!has(k,n,USM_PUNCH));
 for(size_t i=0;i<n;i++){
  assert(k[i].w>=44&&k[i].h>=44);
  assert(k[i].x>=l&&k[i].y>=t&&k[i].x+k[i].w<=l+w&&k[i].y+k[i].h<=t+h);
  for(size_t j=0;j<i;j++){
   assert(k[i].action!=k[j].action);
   bool intersect=k[i].x<k[j].x+k[j].w&&k[i].x+k[i].w>k[j].x&&k[i].y<k[j].y+k[j].h&&k[i].y+k[i].h>k[j].y;
   assert(!intersect);
  }
 }
}
int main(void){
 static const float d[][2]={{568,320},{667,375},{812,375},{844,390},{932,430},{736,320}};
 unsigned checks=0;
 for(unsigned i=0;i<sizeof(d)/sizeof(d[0]);i++)for(unsigned m=0;m<3;m++)for(unsigned b=0;b<2;b++)for(unsigned t=0;t<2;t++)for(unsigned p=0;p<64;p++){verify(11,7,d[i][0]-22,d[i][1]-14,(USMTouchMode)m,b,t,p);checks++;}
 assert(usm_touch_prompt_mask("~crossTO")==(1u<<USM_JUMP));
 /* R11 distinguishes the combined Webzip gesture from independent L2 and R2. */
 assert(usm_touch_prompt_mask("~both_lr")==USM_PROMPT_PAIRED);
 assert(usm_touch_prompt_mask("~l2 ~r2")==((1u<<USM_ZIP)|(1u<<USM_SWING)));
 assert((usm_ui_prompt_for_key(USM_UI_WEBZIP,USM_UI_LIVE_SPIDER,USM_PROMPT_PAIRED,true)&(1u<<USM_ZIP))!=0);
 assert(!(usm_ui_prompt_for_key(USM_UI_WEBZIP,USM_UI_LIVE_SPIDER,1u<<USM_ZIP,true)&(1u<<USM_ZIP)));
 assert((usm_ui_prompt_for_key(USM_JUMP,USM_UI_LIVE_SPIDER,1u<<USM_SWING,true)&(1u<<USM_JUMP))!=0);
 assert((usm_ui_prompt_for_key(USM_SWING,0,USM_PROMPT_PAIRED,true)&(1u<<USM_SWING))!=0);
 assert(usm_touch_prompt_mask("~square, ~triangle.")==((1u<<USM_PUNCH)|(1u<<USM_KICK)));
 assert(!usm_touch_prompt_mask("This is not a displayed controller token."));
 assert(!usm_touch_prompt_mask(NULL));
 usm_pad_context_scene(false,false);usm_pad_context_movie(false);
 usm_pad_note_prompt(1u<<USM_PUNCH,1000000000);usm_pad_note_prompt(1u<<USM_JUMP,1200000000);
 assert(usm_pad_prompt_at(1600000000)==((1u<<USM_JUMP)|(1u<<USM_PUNCH)));
 assert(usm_pad_prompt_at(1700000000)==(1u<<USM_JUMP));
 assert(!usm_pad_prompt_at(1900000000));
 usm_pad_button(1,USM_SWING,true);usm_pad_stick(2,0,.4f,.7f);usm_pad_stick(3,1,.8f,-.5f);
 USMPad p=usm_pad_snapshot();assert(p.buttons&&p.lx>0&&p.ly>0&&p.rx>0&&p.ry<0);
 usm_pad_stick(3,1,0,0);p=usm_pad_snapshot();assert(p.buttons&&p.lx>0&&!p.rx&&!p.ry);
 usm_pad_release(3);usm_pad_release(1);usm_pad_release(2);p=usm_pad_snapshot();assert(!p.buttons&&!p.lx&&!p.ly&&!p.rx&&!p.ry);
 usm_pad_note_prompt(1u<<USM_ACTION,2000000000);usm_pad_context_movie(true);assert(!usm_pad_prompt_at(2000000001));
 usm_pad_context_movie(false);assert(!usm_pad_prompt_at(2000000002));
 printf("%u layout states, tutorial masks, prompt expiry and camera/move/action multitouch PASS\n",checks);
 return 0;
}

