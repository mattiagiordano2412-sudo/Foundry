"""Touch layout for the GPL settings overlay. Preserve its existing bitmap typeface and settings semantics."""
from pathlib import Path
import re,sys
def transform(s):
 s=s.replace('#include "options_menu.h"','#include "options_menu.h"\n#include "pad.h"\n#include "menu_layout.h"')
 s=s.replace('static int g_row = 0;','static int g_row = 0;\n#define VISIBLE_TABS USM_MENU_TABS\nstatic int menu_confirm = -1;')
 s=s.replace('{"Vibration / Rumble", 1, 2, {"Off", "On"}, "HD Rumble feedback on hits & web swing"}','{"Touch haptics", 1, 2, {"Off", "On"}, "Light feedback when pressing action buttons"}')
 s=s.replace('    init_gui_gl();','    usm_pad_swap_ab(options_get_swap_ab()!=0);\n    usm_pad_set_haptics(s_controls_rows[3].cur!=0);\n    init_gui_gl();',1)
 s=s.replace('    /* the Enable Culling row','    usm_pad_swap_ab(options_get_swap_ab()!=0);\n    usm_pad_set_haptics(s_controls_rows[3].cur!=0);\n    /* the Enable Culling row')
 s=s.replace('g_open = !g_open;','g_open = !g_open;\n    menu_confirm=-1;\n    usm_pad_menu_set_open(g_open!=0);')
 s=s.replace('g_open = 0;\n        vlog("options_menu: closed','g_open = 0;\n        usm_pad_menu_set_open(false);\n        menu_confirm=-1;\n        vlog("options_menu: closed')
 s=s.replace('(g_tab + NUM_TABS - 1) % NUM_TABS','(g_tab + VISIBLE_TABS - 1) % VISIBLE_TABS').replace('(g_tab + 1) % NUM_TABS','(g_tab + 1) % VISIBLE_TABS')
 s=s.replace('    u64 back_btn =', '''    USMMenuTouch touch;
    // Process a single completed tap or swipe each poll; never send it into the game.
    if (usm_pad_menu_pop(&touch)) {
        int n=s_tab_counts[g_tab];
        int top=g_row>=USM_MENU_ROWS?g_row-USM_MENU_ROWS+1:0;
        USMMenuHit hit=usm_menu_hit(touch.x,touch.y,top,n);
        if(touch.scroll){g_row+=touch.scroll;if(g_row<0)g_row=0;if(g_row>=n)g_row=n-1;menu_confirm=-1;}
        else if(hit.kind==USM_HIT_CLOSE){options_menu_toggle();return;}
        else if(hit.kind==USM_HIT_TAB){g_tab=hit.index;g_row=0;menu_confirm=-1;}
        else if(hit.kind==USM_HIT_ROW||hit.kind==USM_HIT_PREV||hit.kind==USM_HIT_NEXT){
            int row=hit.index;
            if(g_row!=row)menu_confirm=-1;
            g_row=row;
            if(hit.kind==USM_HIT_PREV&&g_tab!=TAB_SYSTEM){kDown|=HidNpadButton_Left;}
            else if(hit.kind==USM_HIT_NEXT){
                if(g_tab==TAB_SYSTEM&&row>0&&menu_confirm!=row){
                    menu_confirm=row;s_status_msg="Tap again to confirm";s_status_timer=120;
                }else{kDown|=HidNpadButton_Right;menu_confirm=-1;}
            }
        }
    }

    u64 back_btn =''')
 # Retain underlying settings indices; replace only user-facing controller jargon.
 a=s.index('    {"--- Controller Map ---"');b=s.index('\n};',a)
 s=s[:a]+'''    {"--- Touch controls ---",0,1,{"Mobile layout"},"Drag the left side to move; drag the right side to look"},
    {"Jump",0,1,{"Up arrow"},"Jump and release web swing"},
    {"Action",0,1,{"Hand tap"},"Interact, wall crawl, cancel"},
    {"Punch",0,1,{"Hand icon"},"Light attack combos"},
    {"Kick",0,1,{"Kick icon"},"Heavy attack combos"},
    {"Web Zip",0,1,{"Lightning"},"Quick web zip forward"},
    {"Web Swing",0,1,{"Web line"},"Swing or shoot web"},
    {"Pause",0,1,{"Pause icon"},"Original game pause menu"},
    {"Map",0,1,{"Map icon"},"In-game city map"},
    {"Center camera",0,1,{"Target icon"},"Reset camera behind Spider-Man"},
    {"Mobile settings",0,1,{"Gear icon"},"Open this touch settings menu"}''' + s[b:]
 s=s.replace('"Stick Sensitivity"','"Camera sensitivity"').replace('"Look stick sensitivity"','"Right-side drag sensitivity"').replace('"Save settings to SD"','"Save settings"').replace('"[ Press A to Save ]"','"Save"').replace('"[ Press A to Reset ]"','"Reset"').replace('"[ Press A to Exit ]"','"Exit"').replace('Settings saved to SD (settings.ini & resolution.txt)','Settings saved').replace('"Swap A/B buttons"','"Swap game confirm / cancel"').replace('"Off (B: Jump, A: Action)", "On (A: Jump, B: Action)"','"Default", "Swapped"')
 # Draw in a fixed logical 16:9 coordinate space independently of render scale.
 s=s.replace('glUniform2f(s_u_res, (float)screen_w, (float)screen_h);','screen_w=(uint32_t)USM_MENU_WIDTH; screen_h=(uint32_t)USM_MENU_HEIGHT;\n    glUniform2f(s_u_res, (float)screen_w, (float)screen_h);')
 s=s.replace('(screen_w - 160.0f) / NUM_TABS','(screen_w - 160.0f) / VISIBLE_TABS').replace('for (int t = 0; t < NUM_TABS; t++)','for (int t = 0; t < VISIBLE_TABS; t++)')
 s=s.replace('int max_vis = 11;','int max_vis = USM_MENU_ROWS;').replace('120.0f + (g_row - scroll_top) * 42.0f','USM_MENU_ROW_TOP + (g_row - scroll_top)*USM_MENU_ROW_HEIGHT').replace('38.0f, 0.16f, 0.32f, 0.60f','USM_MENU_ROW_HEIGHT-4, 0.30f, 0.08f, 0.10f')
 s=s.replace('124.0f + (r - scroll_top) * 42.0f','USM_MENU_ROW_TOP+12.0f + (r-scroll_top)*USM_MENU_ROW_HEIGHT')
 s=s.replace('120.0f + max_vis * 42.0f','USM_MENU_ROW_TOP + max_vis * USM_MENU_ROW_HEIGHT')
 s=s.replace('static void cleanup_gui_gl_state(void) {', '''static void draw_text_fit(float x,float y,float scale,float width,const char*text,float r,float g,float b,float a){
    float size=0;for(const char*p=text;*p;p++){unsigned char c=(unsigned char)*p;if(c<32||c>126)c=32;size+=menu_font_w[c-32]+1;}
    if(size>0&&size*scale>width)scale=width/size;
    draw_text(x,y,scale,text,r,g,b,a);
}
static void cleanup_gui_gl_state(void) {''')
 s=s.replace('draw_text(90.0f, ry, 0.95f, rows[r].name','draw_text_fit(90.0f, ry, 1.15f, 600.0f, rows[r].name')
 s=s.replace('draw_text(90.0f, screen_h - 96.0f, 0.85f, rows[g_row].help','draw_text_fit(90.0f, screen_h - 96.0f, 0.95f, 1070.0f, rows[g_row].help')
 s=s.replace('"<  %s  >"','"%s"')
 s=s.replace('draw_text(screen_w - 480.0f, ry, 0.95f, val_buf, vr, vg, vb, 1.0f);','''draw_text_fit(790.0f, ry, 1.06f, 325.0f, val_buf, vr, vg, vb, 1.0f);
            if(rows[r].num_opts>1) draw_text(744.0f,ry,1.3f,"<",1,1,1,1);
            if(rows[r].num_opts>1 || g_tab==TAB_SYSTEM) draw_text(1150.0f,ry,1.3f,">",1,1,1,1);''')
 s=s.replace('draw_rect(75.0f, screen_h - 110.0f, screen_w - 150.0f, 55.0f, 0.07f, 0.10f, 0.16f, 0.88f);','''draw_rect(75.0f, screen_h - 110.0f, screen_w - 150.0f, 55.0f, 0.07f, 0.10f, 0.16f, 0.88f);
    draw_rect(USM_MENU_CLOSE_LEFT,USM_MENU_CLOSE_TOP,88,48,.55f,.08f,.1f,.96f);''')
 s=s.replace('"L/R, ZL/ZR: Change Tab  |  D-Pad/Stick: Navigate  |  Left/Right, A: Change Value  |  B: Close Menu"','"Tap a tab or row  |  Swipe to scroll  |  < > change value"')
 s=s.replace('    flush_verts(1);\n\n    cleanup_gui_gl_state();','    draw_text(1121.0f,648.0f,1.0f,"Close",1,1,1,1);\n    flush_verts(1);\n\n    cleanup_gui_gl_state();')
 return s

if __name__=='__main__':
 p=Path(sys.argv[1]);p.write_text(transform(p.read_text()))
