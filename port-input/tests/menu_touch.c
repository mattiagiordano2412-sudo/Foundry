#include "../pad.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
int main(void){
  USMMenuTouch t;
  assert(!usm_pad_menu_enqueue(.5,.5,0));
  usm_pad_button(1,USM_PUNCH,true);assert(usm_pad_snapshot().buttons);
  usm_pad_menu_set_open(true);assert(usm_pad_menu_is_open());
  assert(!usm_pad_snapshot().buttons);
  assert(!usm_pad_menu_enqueue(NAN,.5,0));assert(!usm_pad_menu_enqueue(-.1,.5,0));assert(!usm_pad_menu_enqueue(.5,.5,9));
  for(int i=0;i<16;i++)assert(usm_pad_menu_enqueue(.5,.5,i%3-1));
  assert(!usm_pad_menu_enqueue(.5,.5,0));
  for(int i=0;i<16;i++){assert(usm_pad_menu_pop(&t));assert(t.x==.5f&&t.y==.5f&&t.scroll==i%3-1);}
  assert(!usm_pad_menu_pop(&t));
  assert(usm_pad_menu_enqueue(.3,.4,2));usm_pad_reset();assert(!usm_pad_menu_pop(&t));
  assert(usm_pad_menu_enqueue(.3,.4,2));usm_pad_menu_set_open(false);
  assert(!usm_pad_menu_pop(&t));assert(!usm_pad_menu_is_open());
  usm_pad_button(2,USM_JUMP,true);usm_pad_stick(3,0,.5,1);usm_pad_button(4,USM_SWING,true);USMPad p=usm_pad_snapshot();assert(p.buttons&&p.lx>0&&p.ly==32767);usm_pad_release(2);usm_pad_release(3);assert(usm_pad_snapshot().buttons==(1ull<<7));usm_pad_reset();
  usm_pad_set_haptics(false);assert(!usm_pad_haptics_enabled());usm_pad_set_haptics(true);assert(usm_pad_haptics_enabled());
  usm_pad_swap_ab(true);usm_pad_button(5,USM_JUMP,true);assert(usm_pad_snapshot().buttons==1);usm_pad_release(5);usm_pad_swap_ab(false);
  // Multiple simulation ticks between draws must not make the menu disappear and clear input.
  assert(!usm_pad_menu_recent(1000000000,0));assert(usm_pad_menu_recent(1030000000,1000000000));
  assert(usm_pad_menu_recent(1179999999,1000000000));assert(!usm_pad_menu_recent(1180000000,1000000000));
  assert(!usm_pad_menu_recent(999,1000));
  // Context transitions must clear held buttons and sticks; menus remain navigable.
  usm_pad_button(8,USM_SWING,true);usm_pad_stick(9,1,1,0);
  usm_pad_context_scene(true,false);assert(usm_pad_context_mode()==USM_TOUCH_NATIVE_MENU);
  p=usm_pad_snapshot();assert(!p.buttons&&!p.rx);
  usm_pad_button(8,USM_SWING,true);assert(usm_pad_snapshot().buttons==(1ull<<7));usm_pad_release(8); // raw profile-entry trigger fallback
  usm_pad_button(9,USM_ACTION,true);assert(usm_pad_snapshot().buttons);
  usm_pad_stick(10,0,1,0);assert(usm_pad_snapshot().lx==32767);
  usm_pad_stick(11,1,1,0);assert(!usm_pad_snapshot().rx);
  usm_pad_context_movie(true);assert(usm_pad_context_mode()==USM_TOUCH_CINEMATIC);
  p=usm_pad_snapshot();assert(!p.buttons&&!p.lx&&!p.rx);
  usm_pad_button(12,USM_PUNCH,true);usm_pad_stick(13,0,1,0);assert(!usm_pad_snapshot().buttons&&!usm_pad_snapshot().lx);
  usm_pad_button(14,USM_ACTION,true);assert(usm_pad_snapshot().buttons); // skip
  usm_pad_context_scene(false,true);usm_pad_context_movie(false);assert(usm_pad_context_mode()==USM_TOUCH_WORLD);
  usm_pad_button(16,USM_ZIP,true);usm_pad_button(17,USM_SWING,true);assert((usm_pad_snapshot().buttons&((1ull<<6)|(1ull<<7)))==((1ull<<6)|(1ull<<7)));usm_pad_reset();
  usm_pad_context_scene(false,false);assert(usm_pad_context_mode()==USM_TOUCH_WORLD&&!usm_pad_snapshot().buttons);
  usm_pad_button(15,USM_PUNCH,true);assert(usm_pad_snapshot().buttons);usm_pad_reset();
  puts("menu touch queue, transition clearing, bounds and gameplay multitouch PASS");
}

