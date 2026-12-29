"""Preserve one-level original font sampling in the two exact restored atlas replacements.
Do not force point sampling, alter glyph metrics, or affect non-font world textures.
"""
def transform(s):
 marker='    int dxt = m->kind != TM_RGBA8;\n    int native = dxt && (m->kind == TM_DXT1 ? g_has_dxt1 : g_has_s3tc);'
 assert s.count(marker)==1;s=s.replace(marker,'''    /* The installed exact-metrics font atlases are single-level RGBA8. An
       original single-level font must not acquire mip-filtering just because
       its replacement has more texels. Keep the guest's original sampler. */
    int font_single = r->levels==1 && m->kind==TM_RGBA8 && m->levels==1 &&
        (idx==texmod_find(0x37793bd5u)||idx==texmod_find(0xa01f8bbeu));
'''+marker)
 marker='        mips = 1;\n        if (m->levels > 1) glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAX_LEVEL, m->levels - 1);'
 assert s.count(marker)==1;s=s.replace(marker,'''        mips = !font_single;
        if(font_single){glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAX_LEVEL,0);vlog("texmod: exact font keeps original single-level sampler %ux%u\\n",m->w,m->h);}
        else if (m->levels > 1) glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAX_LEVEL, m->levels - 1);''')
 return s
