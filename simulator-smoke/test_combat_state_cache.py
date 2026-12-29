"""Compile the actual newly generated state range predicate with boundary tests."""
from pathlib import Path
import tempfile, subprocess, re, os
root=Path(__file__).resolve().parents[1]
runtime=Path(os.environ.get("USM_GENERATED_RUNTIME",root/"ios-runtime-draft"))
s=(runtime/"gl.c").read_text()
start=s.index("static inline int usm_patch_overlaps")
end=s.index("__attribute__((hot)) static void run(Arena* a)",start)
func=s[start:end]
c='''#include <assert.h>
#include <stdint.h>
#include <stddef.h>
typedef struct {uint8_t rs[1024], gap[3380], scissor[16], viewport[24], material[332], vsc[4096], psc[32];} D3DState;
D3DState g_rst;
'''+func+'''
int main(void){
 assert(offsetof(D3DState,scissor)==4404);
 assert(offsetof(D3DState,viewport)==4420);
 assert(usm_patch_raster(0,1));
 assert(usm_patch_raster(1023,1));
 assert(!usm_patch_raster(1024,1));
 assert(usm_patch_raster(4403,2));
 assert(usm_patch_raster(4404,1));
 assert(usm_patch_raster(4419,1));
 assert(usm_patch_raster(4420,1));
 assert(usm_patch_raster(4443,1));
 assert(!usm_patch_raster(4444,1));
 assert(!usm_patch_raster(0,0));
 assert(!usm_patch_raster(0xfffffff0u,64));
 return 0;
}
'''
assert "GC_VAO,g_main_vao,0,0,0,glBindVertexArray(g_main_vao)" in s
assert "if(g_gc_state&&usm_patch_raster(off,len))" in s
assert "if (p->sampler_mask || d->icon || g_gc_off) bind_textures();" in s
assert "p->sampler_mask = 0;" in s
with tempfile.TemporaryDirectory() as d:
 p=Path(d)/"cache.c";p.write_text(c)
 exe=Path(d)/"cache"
 subprocess.run(["cc","-std=c11","-Wall","-Wextra","-Werror",str(p),"-o",str(exe)],check=True)
 subprocess.run([str(exe)],check=True)
print("Actual generated combat state range, cache and sampler guards passed (11 boundary cases)")
