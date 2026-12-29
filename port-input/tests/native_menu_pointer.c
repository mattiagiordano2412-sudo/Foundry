#include "../pad.h"
#include <assert.h>
#include <stdio.h>
static void expect(USMNativePointer*p,uint32_t k,int x,int y){USMNativeMsg m;assert(usm_native_pointer_peek(p,&m,0,0,0,true));assert(m.message==k&&m.x==x&&m.y==y);}
int main(void){
 _Static_assert(sizeof(USMNativeMsg)==28,"Win32 MSG layout");
 float x=0,y=0;
 assert(usm_native_map_point(0,0,800,400,1280,720,400,200,false,&x,&y)&&fabsf(x-.5f)<.001f&&fabsf(y-.5f)<.001f);
 assert(!usm_native_map_point(0,0,800,400,1280,720,0,200,false,&x,&y));
 assert(usm_native_map_point(0,0,800,400,1280,720,0,200,true,&x,&y)&&x==0);
 assert(!usm_native_map_point(0,0,0,400,1280,720,0,0,false,&x,&y));
 USMNativePointer p={0}; USMNativeMsg m;int32_t cx,cy;
 assert(usm_native_pointer_begin(&p,1,.5f,.5f,1));assert(!usm_native_pointer_begin(&p,2,.2f,.2f,2));
 assert(!usm_native_pointer_peek(&p,&m,999,0,0,true));
 assert(usm_native_pointer_peek(&p,&m,USM_NATIVE_HWND,USM_WM_LBUTTONDOWN,USM_WM_LBUTTONDOWN,false)&&m.message==USM_WM_LBUTTONDOWN&&p.count==2);
 expect(&p,USM_WM_MOUSEMOVE,320,240);expect(&p,USM_WM_LBUTTONDOWN,320,240);
 assert(usm_native_pointer_cursor(&p,&cx,&cy)&&cx==320&&cy==240);
 assert(usm_native_pointer_move(&p,1,.25f,.25f,2));assert(usm_native_pointer_move(&p,1,.4f,.4f,3));assert(p.count==1);
 assert(usm_native_pointer_finish(&p,1,.5f,.5f,true,4));expect(&p,USM_WM_MOUSEMOVE,256,192);expect(&p,USM_WM_MOUSEMOVE,320,240);expect(&p,USM_WM_LBUTTONUP,320,240);
 assert(usm_native_pointer_begin(&p,2,0,0,5));assert(usm_native_pointer_finish(&p,2,0,0,false,6)&&p.count==0);
 assert(usm_native_pointer_begin(&p,3,1,1,7));expect(&p,USM_WM_MOUSEMOVE,639,479);expect(&p,USM_WM_LBUTTONDOWN,639,479);
 assert(usm_native_pointer_finish(&p,3,0,0,false,8));expect(&p,USM_WM_MOUSEMOVE,-1,-1);expect(&p,USM_WM_LBUTTONUP,-1,-1);
 unsigned n=0;while(usm_native_pointer_begin(&p,100+n,.2f,.2f,0)){assert(usm_native_pointer_finish(&p,100+n,.2f,.2f,true,0));n++;}
 assert(n==16&&p.count==64);usm_native_pointer_clear(&p);
 assert(!usm_pad_native_pointer_enabled());usm_pad_context_scene(true,false);assert(usm_pad_native_pointer_enabled());assert(usm_pad_native_pointer_begin(99,.5f,.5f,9));assert(usm_pad_native_pointer_peek(&m,0,0,0,true));assert(usm_pad_native_pointer_peek(&m,0,0,0,true)&&m.message==USM_WM_LBUTTONDOWN);
 usm_pad_reset();assert(usm_pad_native_pointer_peek(&m,0,0,0,true)&&m.x==-1);assert(usm_pad_native_pointer_peek(&m,0,0,0,true)&&m.message==USM_WM_LBUTTONUP);
 usm_pad_menu_set_open(true);assert(!usm_pad_native_pointer_enabled());assert(!usm_pad_native_pointer_begin(100,.5,.5,1));usm_pad_menu_set_open(false);
 usm_pad_context_movie(true);assert(!usm_pad_native_pointer_enabled());
 puts("Native pointer queue, aspect mapping, filters, cancellation, capacity and context passed.");return 0;
}

