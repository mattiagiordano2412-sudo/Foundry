"""Correct estimated OpenGL texture-storage accounting and bounded fallback telemetry."""

def one(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)

def transform(s):
    i=s.index('static void upload_(Res* r, uint32_t level,');j=s.index('\n#ifndef GL_TEXTURE_MAX_LEVEL',s.index('r->uploaded = 1 | (mips ? 2 : 0) | (native ? 4 : 0);',i))
    a=s[:i];q=s[i:j];b=s[j:]
    q=one(q,'    int native = 0;','    uint64_t diag_start=now_us();\n    int native = 0;')
    q=one(q,'    g_tex_live -= r->gl_bytes, r->gl_bytes = pitch_of(f, w) * rows_of(f, h), g_tex_live += r->gl_bytes;','    uint32_t aw=w,ah=h,bpp=0;\n    uint64_t bytes=(uint64_t)pitch_of(f,w)*rows_of(f,h);')
    q=one(q,'''    if (is_dxt(f) && !(r->usage & 0x601) && r->levels > 1 && !dxt_mips(r) && upload_dxt_small(f, p, w, h))
        mips = 0;  /* vitaGL's glGenerateMipmap garbles RGBA5551 on the Vita (rainbow noise past the first mip) */''','''    if (is_dxt(f) && !(r->usage & 0x601) && r->levels > 1 && !dxt_mips(r) && upload_dxt_small(f, p, w, h)) {
        uint32_t shift=3;while(shift>1&&((w>>shift)<8||(h>>shift)<8))shift--;
        aw=w>>shift; ah=h>>shift; bpp=2; mips=0;
    }''')
    q=one(q,'            dxt1_to_565(p, w, h, o);','            dxt1_to_565(p, w, h, o);\n            bpp=2;')
    q=one(q,'            dxt_decode_any(f, p, w, h, o);','            dxt_decode_any(f, p, w, h, o);\n            bpp=4;')
    q=one(q,'case 21: case 22: {  /*','case 21: case 22: { bpp=4; /*')
    q=one(q,'case 23: glTexImage2D','case 23: bpp=2; glTexImage2D')
    q=one(q,'case 24: case 25: case 26: case 30: {  /*','case 24: case 25: case 26: case 30: { bpp=2; /*')
    for f in (28,50,51):q=one(q,f'case {f}: {{  /*',f'case {f}: {{ bpp=4; /*')
    q=one(q,'    if (mips) glGenerateMipmap(GL_TEXTURE_2D);\n    r->uploaded =', '''    if (mips) glGenerateMipmap(GL_TEXTURE_2D);
    if(bpp){
        uint32_t mw=aw,mh=ah;bytes=(uint64_t)mw*mh*bpp;
        if(mips)while(mw>1||mh>1){mw=mw>1?mw/2:1;mh=mh>1?mh/2:1;bytes+=(uint64_t)mw*mh*bpp;}
    }
    g_tex_live-=r->gl_bytes; r->gl_bytes=bytes>UINT32_MAX?UINT32_MAX:(uint32_t)bytes;g_tex_live+=r->gl_bytes;
    uint64_t elapsed=now_us()-diag_start;
    static unsigned slow_reports;
    if(elapsed>8000 && slow_reports<64){++slow_reports;vlog("gl: slow texture upload frame=%u format=%u original=%ux%u storage=%ux%u approx_bytes=%llu elapsed_us=%llu\\n",g_frame,f,w,h,aw,ah,(unsigned long long)bytes,(unsigned long long)elapsed);}
    r->uploaded =''')
    s=a+q+b
    s=one(s,'        int plain = !r || r->cube || !r->uploaded;  /* never written (render targets): transparent black adds nothing */', '''        int plain = !r || r->cube || !r->uploaded;  /* never written (render targets): transparent black adds nothing */
        /* Missing real RGB texture draws white; NULL textures are intentional and are not logged. */
        if(plain && r && !r->cube && !(r->usage&1)) {
            static uint32_t seen[32];static unsigned count;
            uint32_t id=st.tex[i];unsigned k=0;while(k<count&&seen[k]!=id)k++;
            if(k==count&&count<32){seen[count++]=id;vlog("gl: missing texture fallback frame=%u id=%08x unit=%d size=%ux%u format=%u usage=%u\\n",g_frame,id,i,r->w,r->h,r->fmt,r->usage);}
        }''')
    return s
