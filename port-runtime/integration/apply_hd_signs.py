"""Deterministic source-only transform on an isolated copy of current R8. Never stages assets/main."""
from pathlib import Path
import sys
HERE=Path(__file__).resolve().parent
def once(s,a,b):
 if s.count(a)!=1:raise ValueError(f'expected one marker, got {s.count(a)}: {a[:100]}')
 return s.replace(a,b)
def preset_h(s):
 s=once(s,'USM_VISUAL_COMIC=2','USM_VISUAL_COMIC=2, USM_VISUAL_RESTORED_HD_SIGNS=3')
 return once(s,'const char *usm_visual_skin_dir(void);','const char *usm_visual_skin_dir(void);\nconst char *usm_visual_world_dir(void);')
def preset_c(s):
 s=once(s,'p>USM_VISUAL_COMIC','p>USM_VISUAL_RESTORED_HD_SIGNS')
 s=once(s,'case USM_VISUAL_RESTORED: return','case USM_VISUAL_RESTORED_HD_SIGNS:\n        case USM_VISUAL_RESTORED: return')
 return s+'''\nconst char *usm_visual_world_dir(void) {
    return usm_visual_preset_current()==USM_VISUAL_RESTORED_HD_SIGNS ? "romfs:/texmod/world-hd/" : NULL;
}
'''
def options(s):
 s=once(s,'{"Visual style", 1, 3, {"Original", "Restored", "Comic"}, "Save + restart. Choose the installed visual pack."}','{"Visual style", 1, 4, {"Original", "Restored", "Comic", "HD Signs"}, "Restored UI + sharper city signs. Save + restart; memory-bounded."}')
 return once(s,'mobile_max[3]={2,2,1}','mobile_max[3]={2,3,1}')
def app(s):
 s=once(s,'@"visual_preset",2,prior','@"visual_preset",3,prior')
 return once(s,'p>USM_VISUAL_COMIC','p>USM_VISUAL_RESTORED_HD_SIGNS')
def tex_h(s):
 return once(s,'void texmod_init_roots(const char* common,const char* skin);','''void texmod_init_roots(const char* common,const char* skin);
void texmod_init_roots3(const char* common,const char* skin,const char* world);
uint32_t texmod_world_bytes(int idx); /* validated whitelist reservation bytes, zero for existing packs */''')
def tex_c(s):
 s=once(s,'#include "texmod.h"','#include "texmod.h"\n#include "hd_sign_budget.h"')
 s=once(s,'uint8_t is_dds;','uint8_t is_dds, world;')
 s=once(s,'static void texmod_init_internal(const char* dir,const char* skin,const char* dump_flag)', 'static void texmod_init_internal(const char* dir,const char* skin,const char* world,const char* dump_flag)')
 s=once(s,'    if(skin){scan_dir(skin,0,1);scan_dir(skin,0,0);}', '''    if(skin){scan_dir(skin,0,1);scan_dir(skin,0,0);}
    if(world){
        const int base=g_nent;
        scan_dir(world,0,1);  /* only packed data from private bundled world-hd/ */
        int keep=base;
        for(int i=base;i<g_nent;i++){
            Entry e=g_ent[i];const USMHDSign*d=usm_hd_sign_descriptor(e.hash);
            int duplicate=0;for(int j=0;j<keep;j++)if(g_ent[j].hash==e.hash){duplicate=1;break;}
            /* Never override original/restored/comic pack entries, never admit unknown hashes,
               no loose files, and verify exact uncompressed DDS size before allocation. */
            if(!d||duplicate||e.pack<0||!e.is_dds||e.usize!=d->bytes+128){free(e.path);continue;}
            e.world=1;g_ent[keep++]=e;
        }
        g_nent=keep;
        tlog("texmod: admitted %d bounded HD sign(s)\\n",keep-base);
    }''')
 s=once(s,'texmod_init_internal(dir,NULL,dump_flag);','texmod_init_internal(dir,NULL,NULL,dump_flag);')
 s=once(s,'texmod_init_internal(common,skin,NULL);','texmod_init_internal(common,skin,NULL,NULL);')
 s=once(s,'int texmod_active(void) {','''void texmod_init_roots3(const char* common,const char* skin,const char* world){texmod_init_internal(common,skin,world,NULL);}
uint32_t texmod_world_bytes(int idx){
    if(idx<0||idx>=g_nent||!g_ent[idx].world)return 0;
    const USMHDSign*d=usm_hd_sign_descriptor(g_ent[idx].hash);return d?d->bytes:0;
}
int texmod_active(void) {''')
 return once(s,'    return (e->is_dds || (n > 4 && !memcmp(buf, "DDS ", 4))) ? from_dds(buf, n) : from_image(buf, n);','''    TmTex*t=(e->is_dds || (n > 4 && !memcmp(buf, "DDS ", 4))) ? from_dds(buf, n) : from_image(buf, n);
    if(e->world&&t){
        const USMHDSign*d=usm_hd_sign_descriptor(e->hash);uint64_t total=0;
        for(uint32_t l=0;l<t->levels;l++)total+=t->size[l];
        if(!d||t->kind!=TM_RGBA8||t->w!=d->w||t->h!=d->h||t->levels!=d->levels||total!=d->bytes){texmod_free(t);return NULL;}
    }
    return t;''')
def d3d_h(s):
 return once(s,'uint32_t tmstate, tmidx;', 'uint32_t tm_hd_bytes;                           /* queued + live HD sign reservation; released on FIFO C_FREE */\n    uint32_t tmstate, tmidx;')
def gl_c(s):
 s=once(s,'#include "mod_preset.h"','#include "mod_preset.h"\n#include "hd_sign_budget.h"\nstatic _Atomic uint32_t g_hd_sign_reserved=0;')
 s=once(s,'texmod_init_roots(usm_visual_common_dir(), usm_visual_skin_dir());','texmod_init_roots3(usm_visual_common_dir(), usm_visual_skin_dir(), usm_visual_world_dir());')
 s=once(s,'    r->tmstate = 2, r->tmidx = (uint32_t)idx;', '''    uint32_t hd_bytes=texmod_world_bytes(idx);
    if(hd_bytes&&!usm_hd_sign_reserve(&g_hd_sign_reserved,hd_bytes,(uint64_t)os_proc_available_memory())){
        static unsigned hd_rejected;
        if(hd_rejected++<32)vlog("texmod: HD sign stock fallback %08x reserve=%u\\n",hs,atomic_load(&g_hd_sign_reserved));
        r->tmstate=1;return;  /* stock level was queued; future original writes are NOT blocked */
    }
    r->tm_hd_bytes=hd_bytes;
    r->tmstate = 2, r->tmidx = (uint32_t)idx;''')
 s=once(s,'    g_tex_live -= r->gl_bytes, r->gl_bytes = 0;','''    g_tex_live -= r->gl_bytes, r->gl_bytes = 0;
    if(r->tm_hd_bytes){
        uint32_t reserved=r->tm_hd_bytes;r->tm_hd_bytes=0;
        if(!usm_hd_sign_release(&g_hd_sign_reserved,reserved))vlog("texmod: HD sign reservation mismatch\\n");
    }''')
 return s
def test_mobile(s):
 s=once(s,'"visual_preset=3","color_grade=2"','"visual_preset=4","color_grade=2"')
 s=once(s,'assert(parse_mobile_option("color_grade=1",','assert(parse_mobile_option("visual_preset=3", &idx,&v)&&idx==1&&v==3);assert(parse_mobile_option("color_grade=1",')
 s=once(s,' assert(options_startup_mobile_value("visual_preset")==2);',''' assert(options_startup_mobile_value("visual_preset")==2);
 assert(s_graphics_rows[11].num_opts==4);
 s_graphics_rows[11].cur=3;assert(save_settings());
 reset_defaults();load_settings();assert(s_graphics_rows[11].cur==3);
 assert(options_startup_mobile_value("visual_preset")==3);
 assert(!parse_mobile_option("visual_preset=4",&idx,&v));
''')
 return s
def test_preset(s):
 s=once(s,'assert(!usm_visual_common_dir()&&!usm_visual_skin_dir());','assert(!usm_visual_common_dir()&&!usm_visual_skin_dir()&&!usm_visual_world_dir());')
 s=once(s,'assert(strstr(usm_visual_skin_dir(),"restored"));','''assert(strstr(usm_visual_skin_dir(),"restored"));
 assert(!usm_visual_world_dir());
 assert(usm_visual_preset_select(USM_VISUAL_RESTORED_HD_SIGNS));
 assert(usm_visual_preset_current()==3&&strstr(usm_visual_skin_dir(),"restored")&&strstr(usm_visual_world_dir(),"world-hd"));
 assert(!usm_visual_preset_select((USMVisualPreset)4));
 assert(usm_visual_preset_select(USM_VISUAL_RESTORED));''')
 return s
TRANSFORMS={
'port-runtime/mods/mod_preset.h':preset_h,'port-runtime/mods/mod_preset.c':preset_c,
'port-app/USMApp.m':app,'ios-runtime-draft/options_menu.c':options,
'ios-runtime-draft/texmod.h':tex_h,'ios-runtime-draft/texmod.c':tex_c,
'ios-runtime-draft/d3d9.h':d3d_h,'ios-runtime-draft/gl.c':gl_c,
'simulator-smoke/test_mobile_graphics.py':test_mobile,'port-runtime/mods/test_mod_preset.c':test_preset}
def process(src,out):
 assert src.resolve()!=out.resolve()
 for rel,fn in TRANSFORMS.items():
  p=out/rel;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(fn((src/rel).read_text()))
 (out/'port-runtime/mods/hd_sign_budget.h').write_bytes((HERE/'hd_sign_budget.h').read_bytes())
 print('10 exact source/test transforms + budget header; no assets copied')
if __name__=='__main__':
 process(Path(sys.argv[1]),Path(sys.argv[2]))
