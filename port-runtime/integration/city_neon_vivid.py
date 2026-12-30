"""Adds optional V3 vivid signage grade, preserves V2 when color_grade=2."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
import city_neon
one=city_neon.one
def options(s):
 s=city_neon.options(s)
 s=one(s,'{"Color grade", 0, 3, {"Off", "Comic", "City lights"}, "Save + restart. Rich night and sunset colors, world-only."}', '{"Color grade", 0, 4, {"Off", "Comic", "City lights", "Neon NY"}, "Save + restart. City lights with colorful signs."}')
 s=one(s,'mobile_max[3]={2,3,2}', 'mobile_max[3]={2,3,3}')
 return one(s,'v>=0&&v<=2?v:0','v>=0&&v<=3?v:0')
def gl(s):
 s=city_neon.gl(s)
 s=one(s,'if(enabled<0)enabled=options_get_color_grade()==2 && usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;','if(enabled<0){int mode=options_get_color_grade();enabled=mode>=2 && usm_visual_preset_current()!=USM_VISUAL_ORIGINAL?mode:0;}')
 s=one(s,'if(last==c)return cached;','if(last==c)return cached+(enabled==3&&cached!=0.f?12.f:0.f);')
 return one(s,'return cached;\n}', 'return cached+(enabled==3&&cached!=0.f?12.f:0.f);\n}')
def cg(s):
 s=city_neon.cg(s)
 assert s.count('float cityGrade = u_fogc.w - (u_fogc.w > 4.0 ? 6.0 : 2.0);')==2
 s=s.replace('float cityGrade = u_fogc.w - (u_fogc.w > 4.0 ? 6.0 : 2.0);','float cityPacked = mod(u_fogc.w,12.0); float cityGrade = cityPacked - (cityPacked > 4.0 ? 6.0 : 2.0);')
 s=s.replace('if (u_fogc.w > 4.0)', 'if (cityPacked > 4.0)')
 old='"    oCol.rgb = clamp(x + abs(cityGrade)*delta,0.0,1.0);\\n"'
 new='''"    if (u_fogc.w >= 12.0) {\\n"
 "      float peak = max(x.r,max(x.g,x.b));\\n"
 "      float chroma = peak-min(x.r,min(x.g,x.b));\\n"
 "      float signage = smoothstep(0.28,0.72,peak)*smoothstep(0.08,0.32,chroma);\\n"
 "      vec3 glow = (x-vec3(l))*0.36 + 0.18*x*(1.0-x);\\n"
 "      delta += glow*signage;\\n"
 "    }\\n"
 "    oCol.rgb = clamp(x + abs(cityGrade)*delta,0.0,1.0);\\n"'''
 assert s.count(old)==2
 return s.replace(old,new)
if __name__=='__main__':
 root=Path('../../r8-host/runtime')
 for f,fn in [('gl.c',gl),('d3d_cg.c',cg),('options_menu.c',options)]:
  Path(f).write_text(fn((root/f).read_text()))
