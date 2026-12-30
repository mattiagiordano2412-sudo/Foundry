"""Source-only, optional City Lights grade; no additional pass or texture reads."""
from pathlib import Path
def one(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
def options(s):
    s=one(s,'{"Color grade", 0, 2, {"Off", "On"}, "Save + restart. Optional color processing."}', '{"Color grade", 0, 3, {"Off", "Comic", "City lights"}, "Save + restart. Rich night and sunset colors, world-only."}')
    s=one(s,'mobile_max[3]={2,3,1}', 'mobile_max[3]={2,3,2}')
    return one(s,'return v==1;', 'return v>=0&&v<=2?v:0;')
def gl(s):
    s=one(s,'return options_get_color_grade() && usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;',
            'return options_get_color_grade()==1 && usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;')
    anchor='static float g_fog_start = 0.6f, g_fog_curve = 1.f;'
    s=one(s,anchor,anchor+'''
/* Only the original world fog predicate can enable City Lights. Original
   color grade=1 is unchanged; color grade=2 needs no screen copy/pass. */
static float city_grade_strength(uint32_t c) {
    static int enabled=-1;
    static uint32_t last;
    static float cached;
    if(enabled<0)enabled=options_get_color_grade()==2 && usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;
    if(!enabled || !c)return 0.f;
    if(last==c)return cached;
    last=c;
    float r=((c>>16)&255)/255.f,g=((c>>8)&255)/255.f,b=(c&255)/255.f;
    float l=.2126f*r+.7152f*g+.0722f*b;
    /* Dark blue original sky and warm sunset are independent, smoothly
       weighted bands. Neutral grey overcast and bright daylight are untouched. */
    float n=fminf(1.f,fmaxf(0.f,(.27f-l)/.12f))*fminf(1.f,fmaxf(0.f,(b-r-.025f)/.075f));
    float warm=fminf(1.f,fmaxf(0.f,(r-b-.06f)/.18f))*fminf(1.f,fmaxf(0.f,(.79f-l)/.18f));
    cached=n-warm;
    return cached;
}
''')
    return one(s,'v4[3] = g_fog_curve;  /* the shader\'s fall-off: 1 eased, 0 straight */',
       '''/* Encode curve (base 2 or 6) and signed city grade (-1..1)
           in existing uniform, preserving binding and draw count. */
        const int32_t *grade_sc=(const int32_t*)st.scissor;
        bool grade_world=on&&st.rs[28]&&st.rs[7]&&st.rs[14]&&st.vs&&!st.rs[27]&&
           (!st.rs[174]||(grade_sc[0]<=0&&grade_sc[1]<=0&&grade_sc[2]>=(int32_t)st.viewport[2]&&grade_sc[3]>=(int32_t)st.viewport[3]));
        v4[3] = 2.f+4.f*g_fog_curve+(grade_world?city_grade_strength(st.rs[34]):0.f);''')
def cg(s):
    anchor='"  vec4 oCol;\\n"'
    # grading function placed inside main, just before fog mix, not before alpha test
    assert s.count('if (u_fogc.w > 0.5)')==2
    s=s.replace('if (u_fogc.w > 0.5)','if (u_fogc.w > 4.0)')
    grade='''"  float cityGrade = u_fogc.w - (u_fogc.w > 4.0 ? 6.0 : 2.0);\\n"
                            "  if (u_fog.z > 0.0 && abs(cityGrade) > 0.001) {\\n"
                            "    vec3 x = clamp(oCol.rgb, 0.0, 1.0);\\n"
                            "    float l = dot(x, vec3(0.2126,0.7152,0.0722));\\n"
                            "    float mid = 4.0*l*(1.0-l);\\n"
                            "    vec3 accent = cityGrade > 0.0 ? vec3(0.006,0.016,0.05) : vec3(0.055,0.012,-0.024);\\n"
                            "    vec3 delta = 0.25*(x-vec3(l))*mid + 0.28*x*(1.0-x) + accent*mid;\\n"
                            "    oCol.rgb = clamp(x + abs(cityGrade)*delta,0.0,1.0);\\n"
                            "  }\\n"
                            '''
    # grade prior to fog; distant geometry and sky clear remain exact.
    s=one(s,'static const char* PS_END = "  highp float', 'static const char* PS_END = '+grade+'"  highp float')
    return one(s,'static const char* PS_END_MED = "  if (u_fog.z > 0.0)', 'static const char* PS_END_MED = '+grade+'"  if (u_fog.z > 0.0)')
if __name__=='__main__':
    root=Path('../r8-host/runtime')
    for f,fn in [('gl.c',gl),('d3d_cg.c',cg),('options_menu.c',options)]:
        Path(f).write_text(fn((root/f).read_text()))
