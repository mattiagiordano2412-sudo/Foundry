"""Large original-typeface mobile menu, broad targets, and device-specific prompts."""
def transform(s):
 def rep(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a,s.count(a),n);s=s.replace(a,b)
 # Both hit and draw geometry share menu_layout.h.
 rep('draw_rect(60.0f, 40.0f, screen_w - 120.0f, 54.0f,','draw_rect(60.0f, USM_MENU_TAB_TOP, screen_w - 120.0f, USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP,')
 rep('draw_rect(tab_x - 6.0f, 44.0f, tab_spacing - 8.0f, 46.0f,','draw_rect(tab_x, USM_MENU_TAB_TOP+4, tab_spacing-6.0f, USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP-8,')
 rep('draw_rect(75.0f, row_y - 4.0f, screen_w - 150.0f, USM_MENU_ROW_HEIGHT-4,','draw_rect(USM_MENU_ROW_LEFT, row_y+2, USM_MENU_ROW_RIGHT-USM_MENU_ROW_LEFT, USM_MENU_ROW_HEIGHT-4,')
 rep('    /* Bottom help box */','''    for(int r=scroll_top;r<end_vis;r++){
        float y=USM_MENU_ROW_TOP+(r-scroll_top)*USM_MENU_ROW_HEIGHT;
        if(s_tab_rows[g_tab][r].num_opts>1 && g_tab!=TAB_SYSTEM)
            draw_rect(USM_MENU_VALUE_LEFT+4,y+4,USM_MENU_PREV_RIGHT-USM_MENU_VALUE_LEFT-8,USM_MENU_ROW_HEIGHT-8,.13f,.19f,.32f,.92f);
        if(s_tab_rows[g_tab][r].num_opts>1||g_tab==TAB_SYSTEM)
            draw_rect(USM_MENU_NEXT_LEFT+4,y+4,USM_MENU_ROW_RIGHT-USM_MENU_NEXT_LEFT-8,USM_MENU_ROW_HEIGHT-8,.13f,.19f,.32f,.92f);
    }
    /* Bottom help box */''')
 rep('draw_rect(75.0f, screen_h - 110.0f, screen_w - 150.0f, 55.0f,','draw_rect(75.0f, 534.0f, 940.0f, 134.0f,')
 rep('draw_rect(USM_MENU_CLOSE_LEFT,USM_MENU_CLOSE_TOP,88,48,','draw_rect(USM_MENU_CLOSE_LEFT,USM_MENU_CLOSE_TOP,USM_MENU_CLOSE_WIDTH,USM_MENU_CLOSE_HEIGHT,')
 rep('draw_text(tx, 56.0f, 1.0f, kTabNames[t],','draw_text_fit(tx+8, 31.0f, 1.65f, tab_spacing-16, kTabNames[t],',2)
 rep('USM_MENU_ROW_TOP+12.0f + (r-scroll_top)*USM_MENU_ROW_HEIGHT','USM_MENU_ROW_TOP+22.0f + (r-scroll_top)*USM_MENU_ROW_HEIGHT')
 rep('draw_text_fit(90.0f, ry, 1.15f, 600.0f,','draw_text_fit(90.0f, ry, 1.8f, 540.0f,')
 rep('draw_text_fit(790.0f, ry, 1.06f, 325.0f,','draw_text_fit(770.0f, ry, 1.65f, 320.0f,')
 rep('if(rows[r].num_opts>1) draw_text(744.0f,ry,1.3f,"<",1,1,1,1);','if(rows[r].num_opts>1&&g_tab!=TAB_SYSTEM) draw_text(685.0f,ry-4,1.8f,"<",1,1,1,1);')
 rep('draw_text(1150.0f,ry,1.3f,">",','draw_text(1136.0f,ry-4,1.8f,">",')
 # Reworked help area; wrap long text rather than shrinking it to unreadable sizes.
 rep('static void cleanup_gui_gl_state(void) {','''static void draw_help_wrapped(const char *text){
    const float scale=1.4f,maxw=920;char line[160];unsigned used=0;float width=0;unsigned row=0;
    for(const char*p=text;*p&&row<3;){
        while(*p==' ')p++;if(!*p)break;const char *q=p;float ww=0;
        while(*q&&*q!=' '){unsigned char c=(unsigned char)*q++;if(c<32||c>126)c=32;ww+=(menu_font_w[c-32]+1)*scale;}
        unsigned n=(unsigned)(q-p);float space=used?(menu_font_w[0]+1)*scale:0;
        if(used&&(width+space+ww>maxw||used+n+2>=sizeof line)){line[used]=0;draw_text(90,535+row*38,scale,line,.85f,.9f,.95f,1);row++;used=0;width=0;continue;}
        if(n>=sizeof line-2)n=sizeof line-2;if(used){line[used++]=' ';width+=space;}memcpy(line+used,p,n);used+=n;width+=ww;p=q;
    }
    if(row<3&&used){line[used]=0;draw_text_fit(90,535+row*38,scale,maxw,line,.85f,.9f,.95f,1);}
}
static void cleanup_gui_gl_state(void) {''')
 rep('draw_text(screen_w / 2 - 20.0f, 105.0f, 0.8f, "^ More ^", 0.5f, 0.8f, 1.0f, 0.7f);','draw_text(30, 118, 1.15f, "^", .5f,.8f,1,1);')
 rep('draw_text(screen_w / 2 - 20.0f, USM_MENU_ROW_TOP + max_vis * USM_MENU_ROW_HEIGHT, 0.8f, "v More v", 0.5f, 0.8f, 1.0f, 0.7f);','draw_text(30, 494, 1.15f, "v", .5f,.8f,1,1);')
 rep('draw_text_fit(90.0f, screen_h - 96.0f, 0.95f, 1070.0f, rows[g_row].help, 0.85f, 0.90f, 0.95f, 0.95f);','draw_help_wrapped(rows[g_row].help);')
 rep('draw_text(screen_w - 460.0f, screen_h - 70.0f, 0.85f, s_status_msg, 0.3f, 1.0f, 0.4f, 1.0f);','draw_text_fit(90,652,1.35f,905,s_status_msg,.3f,1,.4f,1);')
 rep('draw_text(90.0f, screen_h - 30.0f, 0.75f,\n              "Tap a tab or row  |  Swipe to scroll  |  < > change value",\n              0.55f, 0.60f, 0.70f, 0.9f);','if(s_status_timer<=0)draw_text_fit(90, 652, 1.3f, 905, "Swipe to scroll  |  Tap value to change", .7f,.76f,.85f,1);')
 rep('draw_text(1121.0f,648.0f,1.0f,"Close",','draw_text_fit(1054,591,1.75f,145,"Close",')
 # Compact display labels preserve underlying choice indexes and behaviors.
 for a,b in [('Max (Far City) (Default)','Max (Default)'),('High (Ultra Smooth)','Ultra Smooth'),('FSR 1.0 (EASU+RCAS)','FSR 1.0'),('High Quality (Untested)','High (Untested)'),('Safe (Vita profile)','Safe'),('Swap game confirm / cancel','Swap confirm / cancel'),('Camera Invert X','Invert camera X'),('Camera Invert Y','Invert camera Y')]:
  s=s.replace('"'+a+'"','"'+b+'"')
 s=s.replace('60 FPS (Interpolated)','60 FPS (Interp.)').replace('On (+10 FPS Boost to 40)','On (+10 FPS)').replace('On (Double-buffered)','On (Double buffer)')
 s=s.replace('"Quick web zip forward"','"Tap to web or feed; hold ZIP and SWING together to zip"')
 return s

def prompts(s):
 a=s.index('static int prompt_style(void) {');b=s.index('static int icons_on',a)
 s=s[:a]+'''static int prompt_style(void) { return 0; } /* iPhone touch labels; not PS/Xbox prompts */\n'''+s[b:]
 s=s.replace('"JUMP", "ACT", "PUNCH", "KICK", "ZIP", "SWING"','"JUMP", "ACTION", "PUNCH", "KICK", "ZIP", "SWING"')
 for old,new in [('LEFT STICK RIGHT','MOVE RIGHT'),('LEFT STICK LEFT','MOVE LEFT'),('LEFT STICK DOWN','MOVE BACK'),('LEFT STICK UP','MOVE FORWARD'),('RIGHT STICK RIGHT','LOOK RIGHT'),('RIGHT STICK LEFT','LOOK LEFT'),('RIGHT STICK DOWN','LOOK DOWN'),('RIGHT STICK UP','LOOK UP'),('D-PAD RIGHT','MOVE RIGHT'),('D-PAD LEFT','MOVE LEFT'),('D-PAD DOWN','MOVE BACK'),('D-PAD UP','MOVE FORWARD')]:s=s.replace('"'+old+'"','"'+new+'"')
 s=s.replace('s = "R3";','s = "CENTER CAMERA";');return s
