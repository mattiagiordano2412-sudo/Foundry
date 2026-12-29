"""Exact caller/name reflow of verified original pre-main loading/title background.
Host captures confirm unchanged central art and no black sidebars.
"""

def transform(s):
    def r(a,b):
     nonlocal s
     assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b,1)
    a='static void title_original_77afe0(Ctx* c) {'
    b=r'''
    /* Host-verified actual original startup/pre-main art calls, distinct from
       loading_bkg and the later stable title actor. */
    static bool r8_pre_main_panel(uint32_t p,uint32_t caller){
     if(caller!=0x622ce7u)return false;
     return title_panel_name(p,"mm_pre_main_screen_01")||
     title_panel_name(p,"mm_pre_main_screen_02")||
     title_panel_name(p,"mm_pre_main_screen_03")||
     title_panel_name(p,"mm_pre_main_screen_04");
    }
    static bool r8_early_background(uint32_t p,uint32_t caller){
     return (caller==0x622ce7u||caller==0x61329cu)&&hp_name_prefix(p,"mm_bkg_");
    }
    '''
    from textwrap import dedent
    b=dedent(b)
    r(a,b+a)
    r('!pcopt_live() && !tutorial_recent() && HUD_BB(h)', '!pcopt_live() && !tutorial_recent() && !usm_loading_active() && !usm_press_start_active() && HUD_BB(h)')
    r('    } else if (ra == 0x629daeu) {','    } else if(ra==0x6160ccu&&title_mem(sp,20)&&r8_early_background(c->esi,LD32(sp+16))&&!title_panel_name(c->esi,"mm_bkg_white_01")){\n        /* Only the original animated scenery layers, not the logo composite. */\n        for(unsigned i=0;i<4;i++){STF32(q+20*i,UnX(&h,LDF32(q+20*i)));STF32(q+20*i+4,UnY(&h,LDF32(q+20*i+4)));}\n    } else if (ra == 0x629daeu) {')
    # Baseline source and diagnostic source have different single branch; accept either exact form.
    a='if(!(ra==0x6160ccu&&title_panel_name(c->esi,"loading_bkg")&&r8_loading_extend(c,&h,q,left,right,top,bottom)))side_bars(c,&h,z);'
    b='if(!(ra==0x6160ccu&&title_mem(sp,20)&&(title_panel_name(c->esi,"loading_bkg")||r8_pre_main_panel(c->esi,LD32(sp+16)))&&r8_loading_extend(c,&h,q,left,right,top,bottom)))side_bars(c,&h,z);'
    if a in s:r(a,b)
    else:
     a='bool r8extended=ra==0x6160ccu&&title_panel_name(c->esi,"loading_bkg")&&r8_loading_extend(c,&h,q,left,right,top,bottom);'
     assert a in s
     r(a,'bool r8extended=ra==0x6160ccu&&title_mem(sp,20)&&(title_panel_name(c->esi,"loading_bkg")||r8_pre_main_panel(c->esi,LD32(sp+16)))&&r8_loading_extend(c,&h,q,left,right,top,bottom);if(r8extended&&r8_pre_main_panel(c->esi,LD32(sp+16))){static unsigned count;if(count++<8)vlog("[R8LOADTRACE] pre-main extended exact art\\n");}')
    r('if(title_panel_name(c->esi,"loading_bkg"))r8_loading_backdrop_mark();','if(title_panel_name(c->esi,"loading_bkg")||r8_pre_main_panel(c->esi,LD32(c->esp+16))||r8_early_background(c->esi,LD32(c->esp+16)))r8_loading_backdrop_mark();')
    return s
