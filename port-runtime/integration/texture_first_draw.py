"""Ensure a texture's upload arrives before its first draw on the FIFO renderer."""

def transform(s):
    a='''    { extern uint32_t g_tris; g_tris += n; }
    if (gpu) {'''
    b='''    /* a managed texture drawn with is on the GPU: our copy only doubles its memory */
    for (int i = 0; i < 4; i++) {
        Res* r = m->tex[i] ? res(m->tex[i]) : NULL;
        if (r && !r->tmstate && g_tm_on) texmod_probe(r);
        if (r && !r->sent && !r->cube && r->bits[0] && !(r->usage & 1))  /* its capped level never came: full size */
            upload_level(r, 0);
        if (r && r->sent && !r->dropped && !r->cube && r->pool == 1 && !(r->usage & 0x201)) res_drop_bits(r);
    }'''
    assert s.count(a)==s.count(b)==1
    s=s.replace(a,'''    { extern uint32_t g_tris; g_tris += n; }
    /* FIFO renderer: queue stock texture before draw, then any optional replacement. */
    for (int i = 0; i < 4; i++) {
        Res* r = m->tex[i] ? res(m->tex[i]) : NULL;
        if (r && !r->sent && !r->cube && r->bits[0] && !(r->usage & 1))
            upload_level(r, 0);
        if (r && !r->tmstate && g_tm_on) texmod_probe(r);
    }
    if (gpu) {''')
    return s.replace(b,'''    /* Upload commands own their copies before these CPU mirrors are released. */
    for (int i = 0; i < 4; i++) {
        Res* r = m->tex[i] ? res(m->tex[i]) : NULL;
        if (r && r->sent && !r->dropped && !r->cube && r->pool == 1 && !(r->usage & 0x201)) res_drop_bits(r);
    }''')
