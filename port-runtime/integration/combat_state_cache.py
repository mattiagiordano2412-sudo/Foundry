"""Lossless render-state optimizations; preserve draw order, animation, GPU uploads."""
def transform(s):
 def rep(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
 rep('GC_N = GC_CONST + 16','GC_VAO = GC_CONST + 16, GC_N')
 rep('    if (!count || !bind_target()) return;\n    if (g_main_vao) glBindVertexArray(g_main_vao);','    if (!count || !bind_target()) return;')
 rep('    if (g_gc_off) gc_reset();\n    static Layout L;','    if (g_gc_off) gc_reset();\n    if(g_main_vao) GC(GC_VAO,g_main_vao,0,0,0,glBindVertexArray(g_main_vao));\n    static Layout L;')
 rep('__attribute__((hot)) static void run(Arena* a) {','''static inline int usm_patch_overlaps(uint32_t off,uint32_t len,size_t field,size_t bytes) {
    return len!=0 && (uint64_t)off<(uint64_t)field+bytes && (uint64_t)off+len>(uint64_t)field;
}
static inline int usm_patch_raster(uint32_t off,uint32_t len) {
#define TOUCHES(f) usm_patch_overlaps(off,len,offsetof(D3DState,f),sizeof g_rst.f)
    return TOUCHES(rs)||TOUCHES(scissor)||TOUCHES(viewport);
#undef TOUCHES
}
__attribute__((hot)) static void run(Arena* a) {''')
 rep('        case C_PATCH: memcpy((uint8_t*)&g_rst + ((uint32_t*)q)[0], q + 8, ((uint32_t*)q)[1]), g_gc_state = 0; break;','''        case C_PATCH: {
            uint32_t off=((uint32_t*)q)[0],len=((uint32_t*)q)[1];
            memcpy((uint8_t*)&g_rst+off,q+8,len);
            if(usm_patch_raster(off,len)) g_gc_state=0;
            break;
        }''')
 return s

def active_samplers(s):
 def rep(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
 rep('    int used, id;','    int used, id;\n    unsigned sampler_mask;')
 rep('    for (int i = 0; i < 4; i++) {\n        char n[8];\n        snprintf(n, sizeof n, "s%d", i);','    p->sampler_mask = 0;\n    for (int i = 0; i < 4; i++) {\n        char n[8];\n        snprintf(n, sizeof n, "s%d", i);')
 rep('        if (l >= 0) glUniform1i(l, i);','        if (l >= 0) p->sampler_mask |= 1u << i, glUniform1i(l, i);')
 rep('    bind_textures();\n    DT(3);','    if (p->sampler_mask || d->icon || g_gc_off) bind_textures();\n    DT(3);')
 return s
