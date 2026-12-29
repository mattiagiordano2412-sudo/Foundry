"""R6 mobile settings overlay: actual owner-native glyph atlas optional private asset, centered text and hit geometry."""
from progression_safety import once

def transform(s):
    s=once(s,'"Graphics", "Controls", "Performance", "QoL", "System", "Debug"','"Graphics", "Touch", "Perf.", "Extras", "System", "Debug"')
    # Display-only strings; numeric indices and settings callbacks unchanged.
    for old,new in {'120 m (Vita)':'120 m','Max (Default)':'Max','Full (Default)':'Full','100% (Default)':'100%','Low (Light)':'Low','Medium (Smooth)':'Medium','Ultra Smooth':'Ultra','FSR Ultra Sharp':'FSR Ultra','4x (Default)':'4x','High (Untested)':'High (Test)','1.0x (Normal)':'1.0x','30 FPS (Stock)':'30 FPS','40 FPS (Boost)':'40 FPS','60 FPS (Interp.)':'60 Interp.','60 FPS (Native)':'60 Native','On (Double buffer)':'On','Full (PC) (Default)':'Full','Off (Default)':'Off','Full rate (Default)':'Full rate','Rescaling / Sharpening':'Upscale / sharp','Reset to player defaults':'Reset defaults','Swap confirm / cancel':'Swap confirm/cancel','Anisotropic filtering':'Anisotropic filter','Anti-Aliasing (FXAA)':'Anti-aliasing','--- Touch controls ---':'Touch controls'}.items():s=s.replace('"'+old+'"','"'+new+'"')
    # concise help, not a feature claim. Preserve important warnings/meaning.
    h={
    'Restart needed. Smaller textures: less memory and bandwidth on a mid-range GPU':'Save + restart. Smaller textures reduce memory use.',
    "Live: the GPU draws this share of the launcher's Internal resolution per side (50% = a quarter of the pixels). The screen scales it up":"Live. 50% means one quarter of the pixels.",
    'Restart needed. Shader 2.0 paths: effects the port cannot translate yet are skipped':'Save + restart. High is experimental; effects may be missing.',
    "Restart needed. The game's own detailed-shadows option (untested)":"Save + restart. Original detailed shadows, experimental.",
    "Restart needed. The game's shiny reflection pass (untested)":"Save + restart. Original reflections, experimental.",
    'Save settings and reopen. Higher resolution uses more GPU memory.':'Save + restart. HD and Max need more GPU memory.',
    'Save settings and reopen. Uses the installed visual pack.':'Save + restart. Choose the installed visual pack.',
    'Save settings and reopen. Optional extra post-processing pass.':'Save + restart. Optional color processing.',
    'Interpolated = 30 real + 30 blended frames. Native = game logic and rendering at 60 (needs a fast CPU/GPU)':'Interp: 30 real + 30 blended. Native: 60 real frames.',
    'Synthesize 10 intermediate frames per sec to reach 40 FPS without blur':'Adds 10 intermediate frames to a 30 FPS base.',
    'Skips draws the fog has hidden, the ones outside the screen and tiny specks: more FPS. Writes culling.txt':'Skips hidden and tiny draws for performance.',
    'Characters farther than this from Spider-Man animate every other tick: much less CPU in crowds. Writes anim_half.txt':'Far characters animate every other tick.',
    'Large smoke and fire emitters draw every 2nd, 3rd or 4th particle: less CPU and GPU in a burning street. Writes smoke.txt':'Lowers smoke and fire detail to reduce load.',
    'Skips the four startup logo movies (more names can go in skip_movies.txt)':'Skip the four startup logo movies.',
    'Tap to web or feed; hold ZIP and SWING together to zip':'Web or feed. Hold ZIP + SWING to zip.',
    'Drag the left side to move; drag the right side to look':'Drag left to move, right to look.'}
    for a,b in h.items():s=once(s,'"'+a+'"','"'+b+'"')
    # Confirmation cannot remain armed once prompt expires; applies to external controllers too.
    s=once(s,'''                if(g_tab==TAB_SYSTEM&&row>0&&menu_confirm!=row){
                    menu_confirm=row;s_status_msg="Tap again to confirm";s_status_timer=120;
                }else{kDown|=HidNpadButton_Right;menu_confirm=-1;}''','''                if(s_tab_rows[g_tab][row].num_opts>1||g_tab==TAB_SYSTEM)kDown|=HidNpadButton_Right;''')
    s=once(s,'    MenuRow* r = &s_tab_rows[g_tab][g_row];\n    if (kDown & (HidNpadButton_Left','    MenuRow* r = &s_tab_rows[g_tab][g_row];\n    if(g_tab!=TAB_SYSTEM||g_row!=menu_confirm||!s_status_timer)menu_confirm=-1;\n    if (kDown & (HidNpadButton_Left')
    s=once(s,'        if (g_tab == TAB_SYSTEM && g_row == 0) {','''        if(g_tab==TAB_SYSTEM&&g_row>0&&menu_confirm!=g_row){
            menu_confirm=g_row;s_status_msg="Confirm again to proceed";s_status_timer=120;return;
        }
        menu_confirm=-1;
        if (g_tab == TAB_SYSTEM && g_row == 0) {''')
    # Font loader; binary privately supplied and validated before any GL upload.
    s=once(s,'static float s_char_u0[95], s_char_v0[95], s_char_u1[95], s_char_v1[95];','''static float s_char_u0[95], s_char_v0[95], s_char_u1[95], s_char_v1[95];
typedef struct{float w,h,gx,gy,advance;} MenuGlyph;
static MenuGlyph s_glyph[95];
static int s_original_font;
static unsigned font_u16(const unsigned char*p){return (unsigned)p[0]|(unsigned)p[1]<<8;}
static int font_i16(const unsigned char*p){unsigned v=font_u16(p);return v>=32768?(int)v-65536:(int)v;}
static int load_native_font(void){
    FILE*f=fopen("romfs:/native-original-font.bin","rb");if(!f)return 0;
    unsigned char head[16],rec[95][14];const unsigned W=1024,H=512,S=3;
    int ok=fread(head,1,sizeof head,f)==sizeof head&&!memcmp(head,"USMFNT1\\0",8)&&font_u16(head+8)==W&&font_u16(head+10)==H&&font_u16(head+12)==S&&font_u16(head+14)==24&&fread(rec,1,sizeof rec,f)==sizeof rec;
    for(int i=0;ok&&i<95;i++){
        unsigned x=font_u16(rec[i]),y=font_u16(rec[i]+2),w=font_u16(rec[i]+4),h=font_u16(rec[i]+6);
        int a=font_i16(rec[i]+8),gx=font_i16(rec[i]+10),gy=font_i16(rec[i]+12);
        if(w>48||h>48||x>W||y>H||x+w*S>W||y+h*S>H||a<0||a>48||gx<-24||gx>24||gy<-24||gy>32){ok=0;break;}
    }
    unsigned char*rgba=ok?malloc(W*H*4u):NULL;
    if(!rgba||fread(rgba,1,W*H*4u,f)!=W*H*4u||fgetc(f)!=EOF)ok=0;
    fclose(f);if(!ok){free(rgba);return 0;}
    for(int i=0;i<95;i++){
        unsigned x=font_u16(rec[i]),y=font_u16(rec[i]+2),w=font_u16(rec[i]+4),h=font_u16(rec[i]+6);
        s_char_u0[i]=(float)x/W;s_char_v0[i]=(float)y/H;s_char_u1[i]=(float)(x+w*S)/W;s_char_v1[i]=(float)(y+h*S)/H;
        s_glyph[i]=(MenuGlyph){w,h,font_i16(rec[i]+10),font_i16(rec[i]+12),font_i16(rec[i]+8)};
    }
    glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA,W,H,0,GL_RGBA,GL_UNSIGNED_BYTE,rgba);free(rgba);
    GLenum err=glGetError();if(err!=GL_NO_ERROR){vlog("options_menu: original glyph texture upload failed %x\\n",err);return 0;}return 1;
}''')
    s=once(s,'    /* Create 256x256 RGBA atlas for Aileron font */','''    GLint prior_font_binding=0;glGetIntegerv(GL_TEXTURE_BINDING_2D,&prior_font_binding);
    GLenum pre=glGetError();if(pre!=GL_NO_ERROR){vlog("options_menu: pre-existing GL error %x\\n",pre);for(int i=0;i<15&&glGetError()!=GL_NO_ERROR;i++){} }
    glGenTextures(1,&s_font_tex);if(!s_font_tex){vlog("options_menu: cannot allocate font texture\\n");return;}glBindTexture(GL_TEXTURE_2D,s_font_tex);
    GLenum binderr=glGetError();if(binderr!=GL_NO_ERROR){vlog("options_menu: font texture bind failed %x\\n",binderr);glDeleteTextures(1,&s_font_tex);s_font_tex=0;glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);return;}
    s_original_font=load_native_font();
    if(s_original_font)vlog("options_menu: loaded original game glyph atlas\\n");
    else {vlog("options_menu: original glyph atlas unavailable, fallback Aileron\\n");
    /* Create 256x256 RGBA atlas for Aileron font */''')
    s=once(s,'        int w = menu_font_w[i];\n        if (cx + w','        int w = menu_font_w[i];\n        s_glyph[i]=(MenuGlyph){w,MENU_FONT_H,0,0,w+1};\n        if (cx + w')
    s=once(s,'    glGenTextures(1, &s_font_tex);\n    glBindTexture(GL_TEXTURE_2D, s_font_tex);\n    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 256, 256, 0, GL_RGBA, GL_UNSIGNED_BYTE, atlas);','    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 256, 256, 0, GL_RGBA, GL_UNSIGNED_BYTE, atlas);\n        GLenum err=glGetError();if(err!=GL_NO_ERROR){vlog("options_menu: fallback glyph upload failed %x\\\\n",err);glDeleteTextures(1,&s_font_tex);s_font_tex=0;glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);return;}\n    }')
    s=once(s,'    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);\n\n    static const char* vs =','    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);\n    GLenum texerr=glGetError();if(texerr!=GL_NO_ERROR){vlog("options_menu: font sampling setup failed %x\\n",texerr);glDeleteTextures(1,&s_font_tex);s_font_tex=0;glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);return;}\n    glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);\n\n    static const char* vs =')
    start=s.index('static void draw_text(float');end=s.index('static void cleanup_gui_gl_state',start)
    s=s[:start]+'''static int glyph_index(unsigned char c){return c>=32&&c<=126?c-32:0;}
static float text_advance(const char*s){float w=0;for(;*s;s++)w+=s_glyph[glyph_index((unsigned char)*s)].advance;return w;}
static void text_bounds(const char*s,float*left,float*right,float*top,float*bottom){
    float pen=0;int seen=0;*left=*right=*top=*bottom=0;
    for(;*s;s++){int i=glyph_index((unsigned char)*s);MenuGlyph g=s_glyph[i];
        if(i&&g.w&&g.h){float lo=pen+g.gx,hi=lo+g.w;
            if(!seen||lo<*left)*left=lo;if(!seen||hi>*right)*right=hi;
            if(!seen||g.gy<*top)*top=g.gy;if(!seen||g.gy+g.h>*bottom)*bottom=g.gy+g.h;seen=1;
        }pen+=g.advance;
    }
}
static void draw_text(float x,float y,float scale,const char*str,float r,float g,float b,float a){
    if(!str)return;float pen=x;for(;*str;str++){
       int i=glyph_index((unsigned char)*str);MenuGlyph m=s_glyph[i];
       if(i&&m.w&&m.h)add_quad(pen+m.gx*scale,y+m.gy*scale,pen+(m.gx+m.w)*scale,y+(m.gy+m.h)*scale,s_char_u0[i],s_char_v0[i],s_char_u1[i],s_char_v1[i],r,g,b,a);
       pen+=m.advance*scale;
    }
}
/* Fit both dimensions and center real glyph bearings, not the advance box. */
static void draw_text_box(float x,float y,float w,float h,float scale,const char*str,int center,float r,float g,float b,float a){
    float l,rt,t,bt;text_bounds(str,&l,&rt,&t,&bt);
    float tw=rt-l,th=bt-t;if(tw<=0||th<=0)return;
    if(tw*scale>w)scale=w/tw;if(th*scale>h)scale=h/th;
    draw_text(x+(center?(w-tw*scale)*.5f:0)-l*scale,y+(h-th*scale)*.5f-t*scale,scale,str,r,g,b,a);
}
static void draw_text_fit(float x,float y,float scale,float width,const char*str,float r,float g,float b,float a){draw_text_box(x,y,width,58,scale,str,0,r,g,b,a);}
static void draw_help_wrapped(const char*text){
    const float scale=s_original_font?2.5f:2.5f,maxw=900;char line[160];unsigned used=0,row=0;
    for(const char*p=text;*p&&row<2;){
        while(*p==' ')p++;if(!*p)break;const char*q=p;while(*q&&*q!=' ')q++;
        unsigned n=(unsigned)(q-p);if(n>sizeof line-2)n=sizeof line-2;
        char word[160];memcpy(word,p,n);word[n]=0;
        if(used&&(text_advance(line)+s_glyph[0].advance+text_advance(word))*scale>maxw-24){
            draw_text_box(94,532+row*56,maxw,55,scale,line,0,.98f,.95f,.89f,1);row++;used=0;continue;
        }
        if(used+n+2>=sizeof line)break;
        if(used)line[used++]=' ';memcpy(line+used,word,n+1);used+=n;p=q;
    }
    if(row<2&&used)draw_text_box(94,532+row*56,maxw,55,scale,line,0,.98f,.95f,.89f,1);
}
''' +s[end:]
    # Fix help loop initialized string: text_advance only accesses line when used>0; copy null terminator every step.
    s=once(s,'    draw_rect(60.0f, 40.0f, screen_w - 120.0f, screen_h - 80.0f, 0.05f, 0.07f, 0.12f, 0.94f);','    draw_rect(60,8,screen_w-120,screen_h-24,.025f,.02f,.025f,.91f);')
    s=once(s,'0.09f, 0.13f, 0.22f, 0.98f','0.14f,0.07f,0.09f,.98f')
    s=once(s,'0.18f, 0.38f, 0.72f, 0.95f','.46f,.075f,.055f,.98f')
    s=once(s,'0.30f, 0.08f, 0.10f, 0.65f','.33f,.065f,.055f,.88f')
    s=s.replace(',.13f,.19f,.32f,.92f',',.22f,.11f,.10f,.98f')
    s=once(s,'    draw_rect(75.0f, 534.0f, 940.0f, 134.0f, 0.07f, 0.10f, 0.16f, 0.88f);','    draw_rect(75,530,940,168,.10f,.075f,.09f,.96f);')
    s=once(s,'        float tx = 80.0f + t * tab_spacing;\n        if (t == g_tab) {\n            draw_text_fit(tx+8, 31.0f, 1.65f, tab_spacing-16, kTabNames[t], 1.0f, 1.0f, 1.0f, 1.0f);\n        } else {\n            draw_text_fit(tx+8, 31.0f, 1.65f, tab_spacing-16, kTabNames[t], 0.6f, 0.65f, 0.75f, 0.8f);\n        }','''        float tx=80+t*tab_spacing;
        draw_text_box(tx+8,USM_MENU_TAB_TOP+8,tab_spacing-16,USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP-16,s_original_font?2.9f:2.45f,kTabNames[t],1,t==g_tab?1:.96f,t==g_tab?.95f:.73f,t==g_tab?.84f:.40f,1);''')
    s=once(s,'        float ry = USM_MENU_ROW_TOP+22.0f + (r-scroll_top)*USM_MENU_ROW_HEIGHT;','        float ry=USM_MENU_ROW_TOP+(r-scroll_top)*USM_MENU_ROW_HEIGHT;')
    s=once(s,'        draw_text_fit(90.0f, ry, 1.8f, 540.0f, rows[r].name, cr, cg, cb, 1.0f);','        draw_text_box(96,ry+8,530,84,s_original_font?3.2f:2.5f,rows[r].name,0,active?1:.98f,active?.96f:.81f,active?.88f:.56f,1);')
    s=once(s,'            draw_text_fit(770.0f, ry, 1.65f, 320.0f, val_buf, vr, vg, vb, 1.0f);\n            if(rows[r].num_opts>1&&g_tab!=TAB_SYSTEM) draw_text(685.0f,ry-4,1.8f,"<",1,1,1,1);\n            if(rows[r].num_opts>1 || g_tab==TAB_SYSTEM) draw_text(1136.0f,ry-4,1.8f,">",1,1,1,1);','''            draw_text_box(USM_MENU_PREV_RIGHT+8,ry+8,USM_MENU_NEXT_LEFT-USM_MENU_PREV_RIGHT-16,84,s_original_font?3.1f:2.4f,val_buf,1,1,.95f,.84f,1);
            if(rows[r].num_opts>1&&g_tab!=TAB_SYSTEM)draw_text_box(USM_MENU_VALUE_LEFT+4,ry+4,USM_MENU_PREV_RIGHT-USM_MENU_VALUE_LEFT-8,92,3.0f,"<",1,1,.78f,.4f,1);
            if(rows[r].num_opts>1||g_tab==TAB_SYSTEM)draw_text_box(USM_MENU_NEXT_LEFT+4,ry+4,USM_MENU_ROW_RIGHT-USM_MENU_NEXT_LEFT-8,92,3.0f,">",1,1,.78f,.4f,1);''')
    s=once(s,'        draw_text_fit(90,652,1.35f,905,s_status_msg,.3f,1,.4f,1);','        draw_text_box(94,644,900,52,s_original_font?2.35f:2.35f,s_status_msg,0,1,.8f,.42f,1);')
    s=once(s,'''    /* Scroll indicators if needed */
    if (scroll_top > 0) {
        draw_text(30, 118, 1.15f, "^", .5f,.8f,1,1);
    }
    if (end_vis < count) {
        draw_text(30, 494, 1.15f, "v", .5f,.8f,1,1);
    }
''','''    /* Scroll position is shown as readable text in the footer, not tiny arrows. */
''')
    s=once(s,'    if(s_status_timer<=0)draw_text_fit(90, 652, 1.3f, 905, "Swipe to scroll  |  Tap value to change", .7f,.76f,.85f,1);','    if(s_status_timer<=0){char hint[96];if(count>USM_MENU_ROWS)snprintf(hint,sizeof hint,"Swipe %d-%d/%d  /  Tap a value",scroll_top+1,end_vis,count);else snprintf(hint,sizeof hint,"Tap a value or Close");draw_text_box(94,644,900,52,s_original_font?2.35f:2.35f,hint,0,.98f,.88f,.7f,1);}')
    s=once(s,'    draw_text_fit(1054,591,1.75f,145,"Close",1,1,1,1);','    draw_text_box(USM_MENU_CLOSE_LEFT+10,USM_MENU_CLOSE_TOP+8,USM_MENU_CLOSE_WIDTH-20,USM_MENU_CLOSE_HEIGHT-16,s_original_font?3.1f:2.5f,"Close",1,1,.95f,.82f,1);')
    s=once(s,'    init_gui_gl();\n\n    glBindVertexArray(s_vao);','    init_gui_gl();\n    if(!s_prog||!s_font_tex)return;\n\n    glBindVertexArray(s_vao);')
    # FPS readout is not a touch target, but still too small. Fit centered at bottom.
    s=once(s,'float x=screen_w*.5f-146.0f,y=screen_h-38.0f;\n        draw_rect(x,y,292.0f,30.0f,0.05f,0.05f,0.05f,0.68f);','float x=screen_w*.5f-280,y=screen_h-66;\n        draw_rect(x,y,560,52,.05f,.04f,.05f,.74f);')
    s=once(s,'        draw_text_fit(x+9.0f,y+4.0f,0.70f,274.0f,fps_str,0.8f,1.0f,0.8f,1.0f);','        draw_text_box(x+8,y+2,544,48,s_original_font?1.85f:2.0f,fps_str,1,.98f,.95f,.82f,1);')
    return s
