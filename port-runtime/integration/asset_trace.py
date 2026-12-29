"""Bounded evidence of actual runtime texture replacement, distinct from ZIP indexing."""
def transform(s):
    a='    r->tmstate = 2, r->tmidx = (uint32_t)idx;'
    b='    int dxt = m->kind != TM_RGBA8;\n    int native = dxt && (m->kind == TM_DXT1 ? g_has_dxt1 : g_has_s3tc);'
    assert s.count(a)==s.count(b)==1
    s=s.replace(a,a+'''\n    static unsigned replacement_matches; if(replacement_matches++<256)
        vlog("texmod: matched %08x original %ux%u format %u replacement index %d\\n",hs,r->w,r->h,r->fmt,idx);''')
    return s.replace(b,'''    static unsigned replacement_uploads;if(replacement_uploads++<256)
        vlog("texmod: decoded replacement index %d %ux%u levels=%u kind=%d\\n",idx,m->w,m->h,m->levels,m->kind);
'''+b)
