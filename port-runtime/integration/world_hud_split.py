"""Split only verified opaque world passes; fail closed on other render paths."""
def transform(s):
 def rep(a,b):
  nonlocal s
  assert s.count(a)==1,a
  s=s.replace(a,b)
 a='static int bind_target(void) {'
 rep(a,'''/* Only paired full clears in a single unpublished buffer tag a world pass. */
enum { USM_WORLD_BEGIN=0x100, USM_WORLD_END=0x200 };
static unsigned world_candidate, world_count, world_target;
static GLuint world_fb,world_color,world_ds;
static int world_w,world_h,world_active,world_failed;
static float world_scale;
static unsigned world_hold;
static void discard_world(void){
 if(world_fb)glDeleteFramebuffers(1,&world_fb);
 if(world_color)glDeleteRenderbuffers(1,&world_color);
 if(world_ds)glDeleteRenderbuffers(1,&world_ds);
 world_fb=world_color=world_ds=0;
}
static int make_world(int w,int h){
 if(world_failed||w<160||h<90||w>=g_screen_w||h>=g_screen_h)return 0;
 if(world_fb&&world_w==w&&world_h==h)return 1;
 discard_world();
 GLint rb=0;glGetIntegerv(GL_RENDERBUFFER_BINDING,&rb);
 glGenFramebuffers(1,&world_fb);glBindFramebuffer(GL_FRAMEBUFFER,world_fb);
 glGenRenderbuffers(1,&world_color);glBindRenderbuffer(GL_RENDERBUFFER,world_color);
 glRenderbufferStorage(GL_RENDERBUFFER,GL_RGBA8,w,h);
 glFramebufferRenderbuffer(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_RENDERBUFFER,world_color);
 glGenRenderbuffers(1,&world_ds);glBindRenderbuffer(GL_RENDERBUFFER,world_ds);
 glRenderbufferStorage(GL_RENDERBUFFER,GL_DEPTH24_STENCIL8,w,h);
 glFramebufferRenderbuffer(GL_FRAMEBUFFER,GL_DEPTH_STENCIL_ATTACHMENT,GL_RENDERBUFFER,world_ds);
 world_failed=!world_fb||!world_color||!world_ds||glCheckFramebufferStatus(GL_FRAMEBUFFER)!=GL_FRAMEBUFFER_COMPLETE;
 glBindFramebuffer(GL_FRAMEBUFFER,g_fb);glBindRenderbuffer(GL_RENDERBUFFER,(GLuint)rb);
 if(world_failed){discard_world();return 0;}
 world_w=w;world_h=h;
 vlog("world pass %dx%d, overlay %dx%d\\n",w,h,g_screen_w,g_screen_h);
 return 1;
}
'''+a+'''
    if(world_active)return 1;''')
 a='    if (!bind_target()) return;'
 rep(a,'''    int begin=(flags&USM_WORLD_BEGIN)!=0,end=(flags&USM_WORLD_END)!=0;
    flags &= ~(USM_WORLD_BEGIN|USM_WORLD_END);
    if(end&&world_active){
        world_active=0;glDisable(GL_SCISSOR_TEST);glBindFramebuffer(GL_READ_FRAMEBUFFER,world_fb);
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER,g_fb);
        glBlitFramebuffer(0,0,world_w,world_h,0,0,(int)(bb_w*bb_scale+.5f),(int)(bb_h*bb_scale+.5f),GL_COLOR_BUFFER_BIT,GL_LINEAR);
        glBindFramebuffer(GL_FRAMEBUFFER,g_fb);gc_reset();
    }
    if (!bind_target()) return;
    if(begin&&!world_failed){
        world_hold=4;
        int w=(int)(bb_w*world_scale+.5f),h=(int)(bb_h*world_scale+.5f);
        if(g_fb&&g_flip<0&&make_world(w,h)){
            world_active=1;glBindFramebuffer(GL_FRAMEBUFFER,world_fb);g_scale=world_scale;gc_reset();
        }
    }''')
 a='USMUiSize q=usm_ui_render_size(s_base_w,s_base_h,pct,dw,dh,native_ui);'
 rep(a,'''USMUiSize low=usm_ui_render_size(s_base_w,s_base_h,pct,dw,dh,false);
        if(bb_w&&bb_h)world_scale=fminf((float)low.w/bb_w,(float)low.h/bb_h);
        bool hud=world_hold&&!world_failed&&(int64_t)dw*dh<=3200000;
        if(world_hold)world_hold--;
        USMUiSize q=usm_ui_render_size(s_base_w,s_base_h,pct,dw,dh,native_ui||hud);''')
 for a,b in [('static void flush(void) {','world_candidate=0;'),('static void patch_state(void) {','if(world_candidate&&g_main->rt[0]!=world_target)world_candidate=0;')]:rep(a,a+'\n    '+b)
 a='    if (nr) memcpy(q + 6, H(rects), 16 * nr);'
 rep(a,a+'''
    if(world_candidate&&flags==6&&!count&&main_view(g_main)&&!g_cutscene&&g_world_draws>=world_count+24&&g_main->rt[0]==world_target){
        uint32_t* first=(uint32_t*)(g_ar[g_cur].p+world_candidate);first[1]|=USM_WORLD_BEGIN;q[1]|=USM_WORLD_END;
    }
    world_candidate=0;
    if(flags==7&&!count&&!g_cutscene&&g_main->rt[0]&&g_main->rt[0]!=g_backbuffer&&main_view(g_main)){
        world_target=g_main->rt[0];world_count=g_world_draws;world_candidate=(unsigned)((uint8_t*)q-g_ar[g_cur].p);
    }''')
 return s
