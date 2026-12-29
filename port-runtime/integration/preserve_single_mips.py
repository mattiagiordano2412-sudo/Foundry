"""Preserve original one-mip sampling for all one-mip RGBA replacements, not just fonts."""
from pathlib import Path
import sys
def transform(s):
 old='''    /* The installed exact-metrics font atlases are single-level RGBA8. An
       original single-level font must not acquire mip-filtering just because
       its replacement has more texels. Keep the guest's original sampler. */
    int font_single = r->levels==1 && m->kind==TM_RGBA8 && m->levels==1 &&
        (idx==texmod_find(0x37793bd5u)||idx==texmod_find(0xa01f8bbeu));'''
 new='''    /* Preserve original mip availability for single-level RGBA replacements.
       All 224 installed owner DDS sources originally expose one level.
       Explicit replacement mip chains stay available for world HD textures. */
    int original_single = r->levels==1 && m->kind==TM_RGBA8 && m->levels==1;'''
 assert s.count(old)==1;s=s.replace(old,new)
 s=s.replace('mips = !font_single;','mips = !original_single;')
 old='if(font_single){glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAX_LEVEL,0);vlog("texmod: exact font keeps original single-level sampler %ux%u\\n",m->w,m->h);}'
 new='if(original_single){glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAX_LEVEL,0);if(replacement_uploads<=256)vlog("texmod: preserves original single-level sampler %ux%u\\n",m->w,m->h);}'
 assert s.count(old)==1;return s.replace(old,new)
if __name__=='__main__':
 O=Path(__file__).resolve().parent
 src=Path(sys.argv[1]) if len(sys.argv)>1 else O.parent/'r8-integrated/ios-runtime-draft/gl.c'
 (O/'gl-original-single.c').write_text(transform(src.read_text()))
