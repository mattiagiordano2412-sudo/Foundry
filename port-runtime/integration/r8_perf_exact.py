"""Lossless vertex-layout cache and compact internal state commands; unchanged guest/render values."""
def rep(s,a,b):
 assert s.count(a)==1,(a,s.count(a));return s.replace(a,b)
def layout_cache(s):
 a=s.index('__attribute__((hot)) static void draw_(const DrawCmd* d, uint32_t cmd_size) {');b=s.index('\nstatic void free_',a);part=s[a:b]
 part=rep(part,'    static Layout L;\n    if (g_gc_off || L.decl != st.decl || L.fvf != st.fvf || L.vs0 != st.vs || L.gen != g_layout_gen) layout_make(&L);','''    static Layout layouts[64];static bool layout_valid[64];
    uint32_t slot=((st.vs>>4)*2654435761u^(st.decl>>4)*40503u^st.fvf*9973u)&63u;
    Layout *L=&layouts[slot];
    if(!layout_valid[slot]||g_gc_off||L->decl!=st.decl||L->fvf!=st.fvf||L->vs0!=st.vs||L->gen!=g_layout_gen){layout_make(L);layout_valid[slot]=true;}''')
 part=part.replace('L.','L->');return s[:a]+part+s[b:]
def state_wire16(s):
 s=rep(s,'typedef struct {uint32_t off,len;} PatchSpan;','_Static_assert(sizeof(D3DState)<=UINT16_MAX,"state wire exceeds uint16");\ntypedef struct {uint32_t off,len;} PatchSpan;')
 s=rep(s,'for(unsigned i=0;i<n;i++)bytes+=8+spans[i].len;','for(unsigned i=0;i<n;i++){if(spans[i].off>sizeof g_sent||spans[i].len>sizeof g_sent-spans[i].off)fatal("Invalid state span");bytes+=4+spans[i].len;}')
 s=rep(s,'memcpy(q,&a,4);memcpy(q+4,&len,4);q+=8;','uint16_t ao=(uint16_t)a,ln=(uint16_t)len;memcpy(q,&ao,2);memcpy(q+2,&ln,2);q+=4;')
 s=rep(s,'uint32_t off,len;\n                if(left<8)fatal("Malformed internal state header");\n                memcpy(&off,v,4);memcpy(&len,v+4,4);v+=8;left-=8;','uint16_t off,len;\n                if(left<4)fatal("Malformed internal state header");\n                memcpy(&off,v,2);memcpy(&len,v+2,2);v+=4;left-=4;')
 s=rep(s,'if(usm_patch_raster(off,len))g_gc_state=0;','if(g_gc_state&&usm_patch_raster(off,len))g_gc_state=0;')
 return s
def transform(s):return state_wire16(layout_cache(s))
