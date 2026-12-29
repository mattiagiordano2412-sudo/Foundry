"""Use original DDS RGBA8 allocation directly for exact mask matches."""
def transform(s):
 a='    if (!cnt) { free(t), free(f); return NULL; }\n    uint8_t* blk = malloc(total);'
 b='''    if (!cnt) { free(t), free(f); return NULL; }
    /* Exact little-endian RGBA8: the validated allocation is the backing block.
       Keep the decoder path for every other DDS format. */
    if (bytes == 4 && (pff & 1) && rm == 0xffu && gm == 0xff00u &&
        bm == 0xff0000u && am == 0xff000000u) {
        size_t srcpos = off;
        for (uint32_t l = 0; l < cnt; l++) {
            size_t sz = (size_t)lv(w, l) * lv(h, l) * 4;
            t->data[l] = f + srcpos;
            t->size[l] = (uint32_t)sz;
            srcpos += sz;
        }
        t->levels = cnt;
        t->block = f;
        return t;
    }
    uint8_t* blk = malloc(total);'''
 assert s.count(a)==1
 return s.replace(a,b)
