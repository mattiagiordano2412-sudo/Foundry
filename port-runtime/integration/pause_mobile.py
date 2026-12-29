"""Private source-only native pause reflow; apply last after existing mobile menu transforms."""
CODE=r'''
static uint32_t pause_actor;static uint64_t pause_seen;
static bool pause_valid(uint32_t a){
 if(!title_mem(a,0x100)||LD32(a)!=0x893f38u||LD8(a+0xf8)||LD32(a+0xfc)!=1u)return false;
 for(unsigned i=0;i<8;i++){uint32_t p=LD32(a+0x78+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;float x=LDF32(p+0x34),y=LDF32(p+0x38);if(!isfinite(x)||!isfinite(y)||fabsf(x-590.f)>1.f||fabsf(y-(176.67f+24.f*i))>1.f)return false;}
 uint32_t p=LD32(a+0x98);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u||(LD8(p+0x10)&4))return false;
 return true;
}
static bool pause_recent(void){uint64_t t=usm_now_ns();return pause_seen&&t>=pause_seen&&t-pause_seen<180000000ull&&pause_valid(pause_actor);}
static void pause_cell(unsigned i,float*x,float*y){*x=397.f+156.f*(i/4);*y=182.f+70.f*(i%4);}
static void pause_fit_quad(uint32_t q,float l,float t,float r,float b,float nl,float nt,float nr,float nb,float uc,float vc){
 float ul=LDF32(q+8),ur=ul,vt=LDF32(q+12),vb=vt;for(unsigned i=0;i<4;i++){float u=LDF32(q+20*i+8),v=LDF32(q+20*i+12);ul=fminf(ul,u);ur=fmaxf(ur,u);vt=fminf(vt,v);vb=fmaxf(vb,v);}float um=(ul+ur)*.5f,vm=(vt+vb)*.5f;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));if(uc<.999f)STF32(q+20*i+8,um+(LDF32(q+20*i+8)-um)*uc);if(vc<.999f)STF32(q+20*i+12,vm+(LDF32(q+20*i+12)-vm)*vc);}
}
static bool pause_quad_reflow(Ctx*c,uint32_t q){uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu)return false;uint32_t a=LD32(sp+12),ra=LD32(sp+16),p=c->esi;if(!pause_valid(a))return false;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192)return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}if(r-l<1||b-t<1)return false;
 bool left=false,crest=false,blue=false;float nl=l,nr=r,nt=t,nb=b,uc=1,vc=1;
 if(ra==0x61c3d7u){
  if(p==LD32(a+0x3c)&&title_panel_name(p,"pm_splash_back_01a"))left=true;
  else if(p==LD32(a+0x44)&&title_panel_name(p,"pm_splash_back_02a"))left=true;
  else if(p==LD32(a+0x4c)&&title_panel_name(p,"pm_splash_back_03a"))left=true;
  else if(p==LD32(a+0x54)&&title_panel_name(p,"pm_splash_back_stub_01"))left=true;
  else if(p==LD32(a+0x40)&&title_panel_name(p,"pm_splash_back_01b")){nl=307;nr=640;nt=1;nb=480;}
  else if(p==LD32(a+0x48)&&title_panel_name(p,"pm_splash_back_02b")){nl=315;nr=632;nt=21;nb=460;}
  else if(p==LD32(a+0x50)&&title_panel_name(p,"pm_splash_back_03b")){nl=317;nr=630;nt=23;nb=458;blue=true;}
  else if(p==LD32(a+0x58)&&title_panel_name(p,"pm_splash_back_stub_02")){nl=561;nr=640;nt=1;nb=480;}
  else if(p==LD32(a+0x5c)&&title_panel_name(p,"pm_splash_icon"))crest=true;
  else return false;
 }else if(ra==0x61c416u&&p==LD32(a+0x70)&&title_panel_name(p,"pm_splash_back_04"))left=true;
 else if((ra==0x61c450u&&p==LD32(a+0x60)&&title_panel_name(p,"pm_splash_hilite_text"))||(ra==0x61c458u&&p==LD32(a+0x64)&&title_panel_name(p,"pm_splash_hilite_text_01"))){unsigned i=LD32(a+0xb0);if(i>=8)return false;float cx,cy;pause_cell(i,&cx,&cy);float dx=ra==0x61c450u?74:72,dy=ra==0x61c450u?29:26;nl=cx-dx;nr=cx+dx;nt=cy-dy;nb=cy+dy;}
 else return false;
 if(left){nl=110+(l-125.5f)*.95f*hx;nr=110+(r-125.5f)*.95f*hx;nt=240+(t-240)*.95f*hy;nb=240+(b-240)*.95f*hy;}
 if(crest){nl=275+(l-320.5f)*.85f*hx;nr=275+(r-320.5f)*.85f*hx;nt=105+(t-107.5f)*.85f*hy;nb=105+(b-107.5f)*.85f*hy;}
 if(blue){float f=fmaxf((nr-nl)/((r-l)*hx),(nb-nt)/((b-t)*hy));uc=fminf(1,(nr-nl)/((r-l)*hx*f));vc=fminf(1,(nb-nt)/((b-t)*hy*f));}
 pause_actor=a;pause_seen=usm_now_ns();usm_pad_tutorial_forget();usm_touch_mark_direct_menu();
 pause_fit_quad(q,l,t,r,b,nl,nt,nr,nb,uc,vc);return true;
}
static bool pause_text_reflow(Ctx*c,uint32_t sp){if(!pause_recent()||!title_mem(sp,72)||LD32(sp)!=0x61774au||LD32(sp+68)!=0x61c437u)return false;uint32_t p=c->esi;int i=-1;for(int j=0;j<8;j++)if(p==LD32(pause_actor+0x78+4*j)){i=j;break;}if(i<0)return false;
 float x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32),rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),w=rawx-x;if(!isfinite(w)||w<=0||w>300||!isfinite(y)||!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0)return false;Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}float cx,cy;pause_cell(i,&cx,&cy);float f=fminf(1.85f,142.f/(w*hx));STF32(sp+12,title_unx(cx-w*f*hx*.5f));STF32(sp+16,title_uny(cy+(y-rawy)*f*hy));STF32(sp+28,sx*f);STF32(sp+32,sy*f);return true;
}
bool usm_pause_map_cursor(int32_t*x,int32_t*y){if(!x||!y||!pause_recent())return false;uint32_t g;if(!title_mem(0x96191cu,4)||!title_mem(g=LD32(0x96191cu),0x138))return false;uint32_t w=LD32(g+0x118),h=LD32(g+0x11c);if(w<160||w>8192||h<120||h>8192)return false;float tx=-32,ty=-32;for(unsigned i=0;i<8&&i<9-LD32(pause_actor+0xfc);i++){float cx,cy;pause_cell(i,&cx,&cy);if(fabsf(*x-cx)<76&&fabsf(*y-cy)<33){uint32_t p=LD32(pause_actor+0x78+4*i);tx=LDF32(p+0x34)-40;ty=LDF32(p+0x38);break;}}
 if(tx<0&&*x>=170&&*x<=470&&*y>=430&&*y<480){uint32_t begin=LD32(g+0x130),end=LD32(g+0x134);if(end>=begin&&end-begin>=16&&title_mem(begin,16)){int32_t l=LD32(begin),t=LD32(begin+4),r=LD32(begin+8),b=LD32(begin+12);if(l>=0&&t>=0&&r<=640&&b<=480&&r-l>100&&b>400&&b>t){tx=(l+r)*.5f;ty=(t+b)*.5f;}}}
 *x=(int32_t)lroundf(tx*w/640.f);*y=(int32_t)lroundf(ty*h/480.f);return true;
}
'''
def transform(s):
    marker='static bool profile_recent(void);'
    assert s.count(marker)==1;s=s.replace(marker,marker+'\nstatic bool pause_recent(void);')
    marker='&& !profile_recent() && !load_recent()'
    assert s.count(marker)==1;s=s.replace(marker,'&& !profile_recent() && !pause_recent() && !load_recent()')
    marker='void f_77afe0(Ctx*c){'
    assert s.count(marker)==1;s=s.replace(marker,CODE+'\n'+marker)
    marker='q=title_mem(c->esp,8)?LD32(c->esp+4):0,save[8];bool changed=false;'
    assert s.count(marker)==1;s=s.replace(marker,marker.replace('save[8]','save[16]'))
    marker='save[i*2]=LD32(q+20*i);save[i*2+1]=LD32(q+20*i+4);'
    assert s.count(marker)==1;s=s.replace(marker,'for(unsigned j=0;j<4;j++)save[i*4+j]=LD32(q+20*i+4*j);')
    marker='ST32(q+20*i,save[i*2]);ST32(q+20*i+4,save[i*2+1]);'
    assert s.count(marker)==1;s=s.replace(marker,'for(unsigned j=0;j<4;j++)ST32(q+20*i+4*j,save[i*4+j]);')
    marker='changed=frontend_spider_reflow(c,q)'
    assert s.count(marker)==1;s=s.replace(marker,'changed=pause_quad_reflow(c,q)||frontend_spider_reflow(c,q)')
    marker='changed=title_text_reflow(c,sp)'
    assert s.count(marker)==1;s=s.replace(marker,'changed=pause_text_reflow(c,sp)||title_text_reflow(c,sp)')
    return s

def transform_user32(s):
    marker='extern bool usm_tutorial_map_cursor(int32_t*,int32_t*);'
    assert s.count(marker)==1;s=s.replace(marker,marker+'\n    extern bool usm_pause_map_cursor(int32_t*,int32_t*);')
    marker='&&!usm_load_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);'
    assert s.count(marker)==1;s=s.replace(marker,'&&!usm_load_map_cursor(&x,&y)&&!usm_pause_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);')
    return s
