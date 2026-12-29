"""Exact native PC Options pointer scaling; apply after title/profile modules."""
CODE=r'''
/* Title row Options enters native 5a6d70. This exact manager lives on original
   guest stack and is published in 965de0; normal exit clears both flag and ptr.
   SetRect already multiplies fitted logical coords by manager+2c/+30. */
bool usm_pc_options_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!title_mem(0x965c21u,1)||!LD8(0x965c21u)||!title_mem(0x965de0u,4))return false;
 uint32_t m=LD32(0x965de0u);if(!title_mem(m,0x34)||LD32(m)!=0x88ebacu)return false;
 float sx=LDF32(m+0x2c),sy=LDF32(m+0x30);
 if(!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>32||sy>32)return false;
 float xx=*x*sx,yy=*y*sy;if(xx<-32768||xx>32767||yy<-32768||yy>32767)return false;
 *x=(int32_t)lroundf(xx);*y=(int32_t)lroundf(yy);
 static bool marked;if(!marked){marked=true;vlog("[PCOPTIONS] native manager canvas scales=%.4f,%.4f\n",(double)sx,(double)sy);}
 return true;
}
'''
def transform(s):
    anchor='void f_779c40(Ctx*c){'
    assert s.count(anchor)==1
    return s.replace(anchor,CODE+'\n'+anchor)
def transform_user32(s):
    anchor='ST32(out,m.hwnd);ST32(out+4,m.message);ST32(out+8,m.wparam);ST32(out+12,m.lparam);'
    assert s.count(anchor)==1
    s=s.replace(anchor,'''extern bool usm_pc_options_map_cursor(int32_t*,int32_t*);
    if(m.message!=USM_WM_KEYUP&&usm_pc_options_map_cursor(&m.x,&m.y))m.lparam=usm_native_lparam(m.x,m.y);
    '''+anchor)
    anchor='if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);'
    assert s.count(anchor)==1
    s=s.replace(anchor,'extern bool usm_pc_options_map_cursor(int32_t*,int32_t*);\n    if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);')
    return s

