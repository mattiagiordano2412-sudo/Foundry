"""Scale original verified hero/boss gauge groups only, retaining the actual bar fill and icons."""
CODE=r'''
typedef struct {float s,x,y;} HealthFit;
static HealthFit health_fit={1,0,0};
static bool hp_name_prefix(uint32_t p,const char*n){if(!title_mem(p,0x48))return false;uint32_t a=LD32(p+0x44);size_t l=strlen(n);return title_mem(a,l)&&!memcmp(H(a),n,l);}
static HealthFit health_layout(const Hud*h,uint32_t panel,uint32_t caller,float off){
 HealthFit none={1,0,0};
 if(caller!=0x6359e4u&&caller!=0x6359f0u&&caller!=0x6359fcu)return none;
 if(!title_mem(panel,0x20)||LD32(panel+0x18))return none;
 uint32_t n=LD32(panel+4),vec=LD32(panel+8);if(!n||n>64||!title_mem(vec,4*n))return none;
 int side=0;for(uint32_t i=0;i<n;i++){uint32_t p=LD32(vec+4*i);if(title_panel_name(p,"HG_hero_gauge_frame"))side|=1;if(title_panel_name(p,"HG_boss_gauge_frame"))side|=2;}if(side!=1&&side!=2)return none;
 const char*prefix=side==1?"HG_hero_":"HG_boss_";
 float l=INFINITY,r=-INFINITY,t=INFINITY,b=-INFINITY;unsigned visible=0;
 for(uint32_t i=0;i<n;i++){
  uint32_t p=LD32(vec+4*i);if(!title_mem(p,0x48)||!hp_name_prefix(p,prefix)||LD32(p+0x30))return none;
  uint32_t ni=LD32(p+0x20),vi=LD32(p+0x24);if(ni>32||(ni&&!title_mem(vi,4*ni)))return none;
  for(uint32_t j=0;j<ni;j++){uint32_t o=LD32(vi+4*j);if(!title_mem(o,0x79))return none;if(!LD8(o+0x78))continue;uint32_t q=o+0x14;visible++;
   for(unsigned k=0;k<4;k++){float x=LDF32(q+20*k),y=LDF32(q+20*k+4);if(!isfinite(x)||!isfinite(y)||x<0||x>640||y<0||y>160)return none;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
  }
 }
 if(!visible||r-l<5||r-l>220||b-t<5||b-t>120||(side==1?r>320:l<320))return none;
 float lx=HudX(h,l+off),rx=HudX(h,r+off),ty=HudY(h,t),by=HudY(h,b);
 float s=fminf(1.30f,(side==1?295.f-lx:rx-345.f)/(rx-lx));s=fminf(s,(118.f-ty)/(by-ty));
 if(!isfinite(s)||s<1.05f)return none;
 return (HealthFit){s,side==1?l:r,t};
}
'''
def transform(s):
 a='static bool title_quad_reflow(Ctx*c,uint32_t q){';assert s.count(a)==1
 s=s.replace(a,CODE+'\n'+a)
 a='WITH_OFFSET(fo_61a3a0, panel_edge_offset(&h, panel));';assert s.count(a)==1
 s=s.replace(a,'''float off=panel_edge_offset(&h,panel);HealthFit prior=health_fit;health_fit=health_layout(&h,panel,LD32(c->esp),off);WITH_OFFSET(fo_61a3a0,off);health_fit=prior;''')
 a='} else if (g_woff != 0.0f) {';assert s.count(a)==1
 s=s.replace(a,''' } else if(health_fit.s>1.f){
            for(int i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
                STF32(q+20*i,health_fit.x+(x-health_fit.x)*health_fit.s+g_woff);
                STF32(q+20*i+4,health_fit.y+(y-health_fit.y)*health_fit.s);}
        } else if (g_woff != 0.0f) {''')
 return s
