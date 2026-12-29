"""Original PC Options native widget reflow, constrained to verified manager/callsites.
Keeps original texture, Font/text, slider and button target objects. Apply after options_native/load_mobile.
"""
CODE=r'''
static bool pcopt_active(uint32_t m){
 return title_mem(0x965c21u,1)&&LD8(0x965c21u)&&title_mem(0x965de0u,4)
 &&m&&LD32(0x965de0u)==m&&title_mem(m,0x34)&&LD32(m)==0x88ebacu;
}
static bool pcopt_live(void){return title_mem(0x965de0u,4)&&pcopt_active(LD32(0x965de0u));}
typedef struct {int x,y,w,h;} PCOptRect;
static bool pcopt_rect(Ctx*c,uint32_t w,PCOptRect*r){
 if(!title_mem(w,0x54)||!title_mem(c->esp,20)||!pcopt_active(LD32(w+0x1c)))return false;
 uint32_t ra=LD32(c->esp),parent=c->esi,id=LD32(w+0x2c);
 int x=0,y=0,ww=0,hh=0;
 switch(ra){
 case 0x5a702f:x=0;y=0;ww=640;hh=480;break;
 case 0x5a7078:x=0;y=0;ww=640;hh=113;break;
 case 0x5a70c5:x=32;y=113;ww=576;hh=365;break;
 case 0x5a7115:x=38;y=119;ww=564;hh=353;break;
 case 0x5a7162:{float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f;
    hh=102;ww=(int)lroundf(hh*(199.f/173.f)/d);if(ww>128)ww=128;x=87-ww/2;y=6;break;}
 case 0x5a71ac:x=150;y=46;ww=456;hh=66;break;
 case 0x5a724b:x=150;y=46;ww=152;hh=66;break;
 case 0x5a73a1:x=302;y=46;ww=152;hh=66;break;
 case 0x5a74de:x=454;y=46;ww=152;hh=66;break;
 case 0x5a75ca:x=42;y=418;ww=556;hh=52;break;
 case 0x5a7647:x=324;y=418;ww=272;hh=52;break;
 case 0x5a76fa:x=48;y=126;ww=544;hh=78;break;
 case 0x5a786e:x=388;y=133;ww=172;hh=64;break;
 case 0x5a78cf:x=362;y=147;ww=24;hh=40;break;
 case 0x5a7996:x=569;y=147;ww=24;hh=40;break;
 case 0x5a7a86:x=48;y=212;ww=544;hh=78;break;
 case 0x5a7be8:x=388;y=219;ww=172;hh=64;break;
 case 0x5a7c49:x=362;y=233;ww=24;hh=40;break;
 case 0x5a7d10:x=569;y=233;ww=24;hh=40;break;
 case 0x5a80fd:x=48;y=124;ww=544;hh=62;break;
 case 0x5a82a8:x=388;y=124;ww=172;hh=62;break;
 case 0x5a8311:x=362;y=138;ww=24;hh=40;break;
 case 0x5a83a0:x=569;y=138;ww=24;hh=40;break;
 case 0x5a8b15:x=48;y=190;ww=544;hh=64;break;
 case 0x5a8c06:x=388;y=190;ww=172;hh=64;break;
 case 0x5a8c6a:x=362;y=204;ww=24;hh=40;break;
 case 0x5a8cf5:x=569;y=204;ww=24;hh=40;break;
 case 0x5a86f2:x=388;y=305;ww=172;hh=48;break;
 case 0x5a877b:x=337;y=315;ww=48;hh=36;break;
 case 0x5a8831:x=563;y=315;ww=32;hh=36;break;
 case 0x5a8fa2:x=48;y=418;ww=270;hh=52;break;
 case 0x5a913f:x=48;y=125;ww=505;hh=282;break;
 case 0x5a9346:x=553;y=125;ww=44;hh=282;break;
 case 0x5a9428:x=48;y=418;ww=270;hh=52;break;
 case 0x583a30:
 case 0x583a47:
  if(ra==0x583a47){if(!title_mem(parent,0x9c)||LD32(parent)!=0x88f1e8u||LD32(parent+0x98)!=w||LD32(parent+0x1c)!=LD32(w+0x1c))return false;id=LD32(parent+0x2c);}
  else if(LD32(w)!=0x88f1e8u)return false;
  x=48;ww=544;
  switch(id){case 0x12:y=298;hh=78;break;case 0x19:y=190;hh=62;break;case 0x1a:y=256;hh=100;break;case 0x1c:y=360;hh=52;break;case 0x1d:y=124;hh=62;break;case 0x14:y=258;hh=62;break;case 0x15:y=324;hh=62;break;default:return false;}
  if(ra==0x583a47){x=579;y+=(hh>80?11:(hh-36)/2);ww=hh=0;}
  break;
 default:return false;
 }
 *r=(PCOptRect){x,y,ww,hh};return true;
}
static void pcopt_set(uint32_t w,const PCOptRect*r){
 uint32_t m=LD32(w+0x1c);float sx=LDF32(m+44),sy=LDF32(m+48);
 if(!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>32||sy>32)return;
 ST32(w+4,(uint32_t)(int32_t)lroundf(r->x*sx));
 ST32(w+8,(uint32_t)(int32_t)lroundf(r->y*sy));
 ST32(w+12,(uint32_t)(int32_t)lroundf((r->x+r->w-1)*sx));
 ST32(w+16,(uint32_t)(int32_t)lroundf((r->y+r->h-1)*sy));
}
static void pcopt_text(Ctx*c,uint32_t mgr){
 if(!pcopt_active(mgr)||!title_mem(c->esp,40)||!title_mem(c->esi,0x54)||LD32(c->esi+0x1c)!=mgr)return;
 uint32_t sp=c->esp,ra=LD32(sp),id=LD32(c->esi+0x2c);
 if(ra!=0x5838cdu&&ra!=0x583640u)return;
 /* Preserve original text and center rows vertically, except two-line video row. */
 if(ra==0x5838cdu&&id!=7&&id!=8&&id!=9){
  float sy=LDF32(mgr+48);int32_t t=(int32_t)LD32(sp+12),b=(int32_t)LD32(sp+20);
  if(isfinite(sy)&&sy>0&&sy<32&&b>t){int dy=id==0x1a?(int)lroundf(10*sy):(int)fmaxf(0,(b-t-36*sy)*.5f);ST32(sp+12,(uint32_t)(t+dy));}
 }
 float scale=(id==7||id==8||id==9)?1.5f:(id==0x14||id==0x15||id==0x1a)?1.35f:1.45f;
 for(unsigned i=32;i<=36;i+=4){float s=LDF32(sp+i);if(isfinite(s)&&s>0&&s<=2.f)STF32(sp+i,s*scale);}
}
'''
def transform(s):
    anchor='void f_582e40(Ctx* c) {'
    assert s.count(anchor)==1
    s=s.replace(anchor,CODE+'\n'+anchor)
    anchor='int x = (int)LD32(sp + 4), y = (int)LD32(sp + 8), width = (int)LD32(sp + 12), height = (int)LD32(sp + 16);'
    pos=s.index('void f_582e40')
    before,tail=s[:pos],s[pos:]
    assert anchor in tail
    tail=tail.replace(anchor,anchor+'\n    PCOptRect mobile;bool mobileRect=pcopt_rect(c,w,&mobile);',1)
    tail=tail.replace('set_rect(&h, w, 1, x, y, width, height);','if(mobileRect)pcopt_set(w,&mobile);else set_rect(&h, w, 1, x, y, width, height);',2)
    tail=tail.replace('if (!LD8(w + 0x50)) { fo_582e40(c); return; }','if (!mobileRect&&!LD8(w + 0x50)) { fo_582e40(c); return; }',1)
    s=before+tail
    anchor='float sx = LDF32(mgr + 44), sy = LDF32(mgr + 48);'
    pos=s.index('void f_5b24f0')
    before,tail=s[:pos],s[pos:]
    assert anchor in tail
    tail=tail.replace(anchor,'pcopt_text(c,mgr);\n    '+anchor,1)
    s=before+tail
    # Forward declaration for earlier side-bar hook.
    s=s.replace('void f_594df0(Ctx* c) {','static bool pcopt_live(void);\nvoid f_594df0(Ctx* c) {',1)
    s=s.replace('&& !load_recent() && HUD_BB(h))','&& !load_recent() && !pcopt_live() && HUD_BB(h))',1)
    return s

