"""Exact original frontend art/text polish. Apply after ALL existing menu/context transforms.
No changes to original guest resources, save data, keyboard or native menu handlers.
"""
CODE=r'''
/* Original FE font descriptors: seven int32 glyph values, including width and
   advance; use actual supplied string only to fit it, never log/copy its content. */
static float frontend_run_width(uint32_t sp){
 if(!title_mem(sp,36))return 0;
 uint32_t f=LD32(sp+4),str=LD32(sp+8);float sx=LDF32(sp+28);
 if(!title_mem(f,0x50)||!title_mem(str,1)||!isfinite(sx)||sx<=0||sx>4)return 0;
 uint32_t first=LD32(f+0x38),count=LD32(f+0x3c),gl=LD32(f+0x28);
 if(!count||count>512||first>255||!title_mem(gl,count*28u))return 0;
 float advance=0,left=0,right=0;unsigned n;
 for(n=0;n<128;n++){
  if(!title_mem(str+n,1))return 0;unsigned ch=LD8(str+n);if(!ch)break;
  if(ch<first||ch-first>=count)return 0;uint32_t g=gl+28*(ch-first);
  int32_t w=(int32_t)LD32(g+8),offset=(int32_t)LD32(g+16),a=(int32_t)LD32(g+24);
  if(w<0||w>256||abs(offset)>128||a<0||a>256)return 0;
  left=fminf(left,advance+offset);right=fmaxf(right,advance+offset+w);advance+=a;
 }
 return n&&n<128?fmaxf(right,advance)*sx-left*sx:0;
}
static float frontend_fit(uint32_t sp,float f,float available){
 Hud h;float hx=hud_get(&h)?h.sx:1.f,w=frontend_run_width(sp);
 return w>0&&hx>.1f?fminf(f,available/(w*hx)):f;
}
static bool frontend_spider_reflow(Ctx*c,uint32_t q){
 /* Exact original title and load art from named-panel trace/constructor. */
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t ra=LD32(c->esp+16),p=c->esi,a=LD32(c->esp+12);
 bool title=ra==0x613a17u&&title_valid(c->ebx),load=ra==0x613c97u&&load_valid(a)&&p==LD32(a+0xb4);
 if((!title&&!load)||!title_panel_name(p,"mm_textbox_spider"))return false;
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 /* Original white artwork now fits the upper header strip instead of being
    stranded beneath the relocated panel. Preserve physical aspect/UVs. */
 float f=.62f,cx=534.f,sourceCx=(l+r)*.5f;
 for(unsigned i=0;i<4;i++){
  float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
  STF32(q+20*i,title_unx(cx+(x-sourceCx)*f*hx));
  STF32(q+20*i,title_uny(2.f+(y-(t+42.f))*f*hy));
 }
 return true;
}
'''
PROFILE=r'''
static float profile_letter_x(uint32_t a,unsigned i){
 uint32_t p=LD32(a+0xec);unsigned sel=LD16(a+0x138),lo=8,hi=0;
 if(!title_mem(p,8))return 124.f+56.f*i;
 for(unsigned j=0;j<8;j++){uint8_t v=LD8(p+j);if(v&&v!=0x20){if(lo==8)lo=j;hi=j;}}
 if(lo==8)lo=hi=sel;
 float center=(lo+hi)*.5f;float far=fmaxf(fabsf(sel-center),fmaxf(fabsf(lo-center),fabsf(hi-center)));
 float step=far>0?fminf(56.f,208.f/far):56.f;return 320.f+((float)i-center)*step;
}
static bool profile_recent(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&profile_seen);
 return t&&n>=t&&n-t<180000000ull&&profile_valid(profile_actor)&&(!title_recent()||usm_title_seen<=t);
}
static void profile_mark(uint32_t a){
 if(profile_actor!=a)usm_profile_clear_keys();
 profile_actor=a;
 atomic_store(&profile_text_l,88);atomic_store(&profile_text_r,552);
 atomic_store(&profile_text_t,184);atomic_store(&profile_text_b,310);
 atomic_store(&profile_ok_x,320);atomic_store(&profile_ok_y,374);
 atomic_store(&profile_ready,profile_stable(a));atomic_store(&profile_seen,usm_now_ns());usm_pad_tutorial_forget();usm_touch_mark_direct_menu();
}
static bool profile_quad_reflow(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t a=LD32(c->esp+12),p=c->esi,ra=LD32(c->esp+16);
 if(!profile_valid(a)||!title_mem(p,0x48))return false;
 if(ra!=0x613dd9u&&ra!=0x613df7u&&ra!=0x613e0fu&&ra!=0x613e20u)return false;
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 float nl=0,nr=0,nt=0,nb=0;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 if(ra==0x613dd9u&&p==LD32(a+0x2c)&&title_panel_name(p,"mm_logo_medium")){
  float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f;
  float hh=128.f,ww=fminf(140.f,hh*(291.f/244.f)/d);
  nl=80-ww*.5f;nr=80+ww*.5f;nt=3;nb=131;
 }else if(ra==0x613e0fu&&p==LD32(a+0x94)&&title_panel_name(p,"mm_textbox_frame")){nl=70;nr=570;nt=125;nb=441;}
 else if(ra==0x613e0fu&&p==LD32(a+0x98)&&title_panel_name(p,"mm_textbox_gradient")){nl=77;nr=563;nt=132;nb=434;}
 else if(ra==0x613e0fu&&p==LD32(a+0x9c)&&title_panel_name(p,"mm_textbox_outline")){nl=75;nr=565;nt=130;nb=436;}
 else if(ra==0x613e0fu&&p==LD32(a+0xa0)&&title_panel_name(p,"mm_textbox_spider")){
  float cx=(l+r)*.5f,f=.92f;nl=405+(l-cx)*f*hx;nr=405+(r-cx)*f*hx;nt=18.f-(42.f*f*hy);nb=nt+(b-t)*f*hy;
 }else if(ra==0x613df7u&&(p==LD32(a+0x8c)||p==LD32(a+0x90))){
  bool inner=title_panel_name(p,"mm_newname_box_hilite_a");
  if(!inner&&!title_panel_name(p,"mm_newname_box_hilite_b"))return false;
  nl=inner?92:88;nr=inner?548:552;nt=inner?206:202;nb=inner?282:286;
 }else if(ra==0x613e20u&&p==LD32(a+0xa4)&&title_panel_name(p,"mm_newname_burst_hilite")){
  unsigned i=LD16(a+0x138);float cx=(l+r)*.5f,cy=(t+b)*.5f;
  float f=fminf(1.05f,92.f/fmaxf(1,(r-l)*hx));
  nl=profile_letter_x(a,i)+(l-cx)*f*hx;nr=profile_letter_x(a,i)+(r-cx)*f*hx;
  nt=244+(t-cy)*f*hy;nb=244+(b-cy)*f*hy;
 }else return false;
 profile_mark(a);
 for(unsigned i=0;i<4;i++){
  float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
  STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));
  STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));
 }
 static bool logged;if(!logged){logged=true;vlog("[PROFILE] original named panels reflowed for native touch\n");}
 return true;
}
static bool profile_text_reflow(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||!title_mem(c->esi,0x68)||LD32(c->esi)!=0x879fe0u)return false;
 uint32_t caller=LD32(sp+68),saved=LD32(sp+48),a=0,p=c->esi;int letter=-1,kind=-1;
 /* Original draw uses ESI actor except inside the eight-letter loop, where
    ESI walks the actual actor text-pointer array. */
 if(caller==0x613e57u){
  for(unsigned i=0;i<8;i++){uint32_t off=0xc4+4*i;if(saved<off)continue;uint32_t candidate=saved-off;
   if(profile_valid(candidate)&&LD32(candidate+off)==p){a=candidate;letter=(int)i;kind=2;break;}}
 }else if(profile_valid(saved)){
  a=saved;
  if(caller==0x613e2bu&&LD32(a+0x124)==p)kind=0;
  else if(caller==0x613e41u&&LD32(a+0x144)==p)kind=1;
  else if(caller==0x613e36u&&LD32(a+0xc0)==p){kind=2;letter=LD16(a+0x138);}
 }
 if(kind<0)return false;
 float ox=LDF32(p+0x34),oy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32);
 if(!isfinite(ox)||!isfinite(oy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy))return false;
 profile_mark(a);
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 float cx=kind==2?profile_letter_x(a,(unsigned)letter):320.f,cy=kind==0?114.f:kind==1?374.f:244.f;
 float f=frontend_fit(sp,kind==0?1.52f:kind==1?2.15f:1.28f,kind==0?475.f:kind==1?120.f:48.f);
 float w=frontend_run_width(sp);
 float nx=w>0?cx-w*f*hx*.5f:cx+(x-ox)*f*hx;
 float ny=cy+(y-oy)*f*hy;
 STF32(sp+12,title_unx(nx));STF32(sp+16,title_uny(ny));STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool marked;if(kind==1&&!marked){marked=true;vlog("[PROFILE] native keyboard ready; original OK anchor=%.1f,%.1f (no profile text logged)\n",(double)ox,(double)oy);}
 return true;
}
'''
def transform(s):
 def rep(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b,1)
 # Shared width helper prototype before original title and load text functions;
 # definition must follow their verified pointer helpers and load validity test.
 rep('static bool title_text_reflow(Ctx*c,uint32_t sp){','static float frontend_fit(uint32_t sp,float f,float available);\n'+ 'static bool title_text_reflow(Ctx*c,uint32_t sp){')
 rep('float f=row<0?1.12f:1.40f;','float f=frontend_fit(sp,row<0?1.55f:1.95f,245.f);')
 rep('float f=row<0?1.05f:(row%2?1.08f:1.26f),cy=row<0?25.f:load_row_center((unsigned)row/2)+(row%2?20.f:-20.f);','float f=frontend_fit(sp,row<0?1.18f:(row%2?1.50f:1.75f),245.f),cy=row<0?25.f:load_row_center((unsigned)row/2)+(row%2?24.f:-24.f);')
 # Existing profile context transformer has already added usm_touch_mark_native_menu.
 # Replace only text reflow function; preserve all exported native keyboard/pointer APIs.
 start=s.index('static bool profile_text_reflow(Ctx*c,uint32_t sp){')
 end=s.index('/* The original profile\'s actual mouse click test',start)
 s=s[:start]+PROFILE+'\n'+s[end:]
 # frontend_fit/run helpers are referenced by profile code; forward-declare width.
 rep('static float profile_letter_x(uint32_t a,unsigned i){','static float frontend_run_width(uint32_t sp);\nstatic float profile_letter_x(uint32_t a,unsigned i){')
 # True profile reflow uses same render wrappers and original event path.
 rep('void f_594df0(Ctx* c) {','static bool profile_recent(void);\nvoid f_594df0(Ctx* c) {')
 # Do not assume options/tutorial filter exact latest state, only add profile gate once.
 rep('&& !title_recent() && !load_recent()','&& !title_recent() && !profile_recent() && !load_recent()')
 rep('void f_77afe0(Ctx*c){','static bool profile_quad_reflow(Ctx*c,uint32_t q);\n'+CODE+'\nvoid f_77afe0(Ctx*c){')
 rep('changed=title_quad_reflow(c,q)||load_quad_reflow(c,q)','changed=frontend_spider_reflow(c,q)||profile_quad_reflow(c,q)||title_quad_reflow(c,q)||load_quad_reflow(c,q)')
 # Preserve original Options labels and slider logic; enlarge and vertically
 # align actual tab and row glyphs within their existing verified hit rectangles.
 rep('if(ra==0x5838cdu&&id!=7&&id!=8&&id!=9){','if(ra==0x5838cdu){')
 rep('(b-t-36*sy)*.5f','(b-t-42*sy)*.5f')
 rep('float scale=(id==7||id==8||id==9)?1.5f:(id==0x14||id==0x15||id==0x1a)?1.35f:1.45f;','''float scale=(id==7||id==8||id==9)?1.65f:(id==0x14||id==0x15||id==0x1a)?1.45f:1.55f;
 uint32_t text=LD32(sp+4);unsigned len=0;
 for(;len<96&&title_mem(text+len,1)&&LD8(text+len);len++){}
 if(len>30)scale*=fmaxf(.8f,30.f/(float)len);''')
 # Native profile OK target is visually larger but still dispatched to original rect.
 rep('abs(*x-atomic_load(&profile_ok_x))>56||abs(*y-atomic_load(&profile_ok_y))>34','abs(*x-atomic_load(&profile_ok_x))>72||abs(*y-atomic_load(&profile_ok_y))>40')
 return s

