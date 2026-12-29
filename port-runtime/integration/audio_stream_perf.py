"""Conservative PCM mixer performance/correctness transforms; original samples unchanged."""
from progression_safety import once

def sound(s):
    s=once(s,'        memset(acc, 0, sizeof acc);\n        pthread_mutex_lock(&g_mix);','        memset(acc, 0, sizeof acc);\n        uint32_t dry_log=0;\n        pthread_mutex_lock(&g_mix);')
    s=once(s,'            uint32_t fb = frame_bytes(b), frames = b->bytes / fb;\n            double step = (double)b->freq / RATE;','''            uint32_t fb = frame_bytes(b);
            if(!fb||!b->bytes||b->bytes<fb){ b->playing=0;b->pos=0;continue; }
            uint32_t frames=b->bytes/fb;
            if(!isfinite(b->pos)||b->pos<0||b->pos>=frames){
                if(b->looping&&isfinite(b->pos)&&b->pos>=0)b->pos=fmod(b->pos,frames);
                else {b->playing=0;b->pos=0;continue;}
            }
            double step = (double)b->freq / RATE;
            // A muted voice still advances the exact same playback cursor/stream budget.
            int audible=b->gl!=0.f||b->gr!=0.f;''')
    s=once(s,'                    if (!(g_waits++ & 1023)) vlog("sound: stream ran dry (%u times), waiting for the game\\n", g_waits);','                    if (!(g_waits++ & 1023)) dry_log=g_waits;')
    s=once(s,'                uint32_t f = (uint32_t)b->pos;\n                const uint8_t* p = b->data + f * fb;','                uint32_t f = (uint32_t)b->pos;\n                if(audible){\n                const uint8_t* p = b->data + f * fb;')
    s=once(s,'                acc[2 * s] += l * b->gl, acc[2 * s + 1] += r * b->gr;\n                uint32_t before','                acc[2 * s] += l * b->gl, acc[2 * s + 1] += r * b->gr;\n                }\n                uint32_t before')
    s=once(s,'                    if (b->looping) b->pos -= frames;','                    if (b->looping) { b->pos -= frames; if(b->pos>=frames)b->pos=fmod(b->pos,frames); }')
    s=once(s,'        pthread_mutex_unlock(&g_mix);\n        for (int s = 0; s < GRAIN * 2; s++)','        pthread_mutex_unlock(&g_mix);\n        if(dry_log)vlog("sound: stream ran dry (%u times), waiting for the game\\n",dry_log);\n        for (int s = 0; s < GRAIN * 2; s++)')
    s=once(s,'    if (b->playing && b->looping && !b->stream)  /* a looping buffer written while it plays: a stream */\n        b->stream = 1, vlog("sound: a %u-byte buffer is a stream (refilled while it plays)\\n", b->bytes);','''    unsigned new_stream_bytes=0;
    if (b->playing && b->looping && !b->stream) { b->stream=1;new_stream_bytes=b->bytes; }''')
    s=once(s,'    if (b->fresh > b->bytes) b->fresh = b->bytes;\n    pthread_mutex_unlock(&g_mix);','    if (b->fresh > b->bytes) b->fresh = b->bytes;\n    pthread_mutex_unlock(&g_mix);\n    if(new_stream_bytes)vlog("sound: a %u-byte buffer is a stream (refilled while it plays)\\n",new_stream_bytes);')
    s=once(s,'static void b_SetVolume(Ctx* c) { Buf* b = buf(c); b->vol = (int32_t)ARG(1); gains(b); c->eax = 0; }','static void b_SetVolume(Ctx* c) { Buf* b=buf(c);int32_t v=(int32_t)ARG(1);pthread_mutex_lock(&g_mix);if(b->vol!=v){b->vol=v;gains(b);}pthread_mutex_unlock(&g_mix);c->eax=0; }')
    s=once(s,'static void b_SetPan(Ctx* c) { Buf* b = buf(c); b->pan = (int32_t)ARG(1); gains(b); c->eax = 0; }','static void b_SetPan(Ctx* c) { Buf* b=buf(c);int32_t v=(int32_t)ARG(1);pthread_mutex_lock(&g_mix);if(b->pan!=v){b->pan=v;gains(b);}pthread_mutex_unlock(&g_mix);c->eax=0; }')
    # Don't introduce lock contention by attempting to fix all preexisting guest metadata races here.
    return s

def pcm_ring(s):
    # A consumed scratch slot is logically inaccessible until overwritten by a full next grain.
    return once(s,'memset(r->frames[r->head],0,sizeof r->frames[0]);r->head=','r->head=')

def filesystem(s):
    # Positive cache only. Keep the pre-cache exact stat check and never touch save:/ paths.
    s=once(s,'#define CASE_CACHE_SIZE 256','#define CASE_CACHE_SIZE 1024u')
    s=once(s,'static unsigned s_case_cache_count = 0;\nstatic pthread_mutex_t s_case_lock = PTHREAD_MUTEX_INITIALIZER;',"""static pthread_mutex_t s_case_lock = PTHREAD_MUTEX_INITIALIZER;
static unsigned case_cache_index(const char*path){
    unsigned h=2166136261u;for(;*path;path++)h=(h^(unsigned char)*path)*16777619u;
    return h&(CASE_CACHE_SIZE-1u);
}
// Caller holds s_case_lock; stop on first empty slot, or report a full table.
static unsigned case_cache_slot(const char*path){unsigned start=case_cache_index(path);
    for(unsigned n=0;n<CASE_CACHE_SIZE;n++){
        unsigned i=(start+n)&(CASE_CACHE_SIZE-1u);
        if(!s_case_cache[i].orig[0]||!strcmp(s_case_cache[i].orig,path))return i;
    }return CASE_CACHE_SIZE;
}""")
    s=once(s,'''    pthread_mutex_lock(&s_case_lock);
    for (unsigned i = 0; i < s_case_cache_count; i++) {
        if (!strcmp(s_case_cache[i].orig, path)) {
            strcpy(path, s_case_cache[i].resolved);
            pthread_mutex_unlock(&s_case_lock);
            return;
        }
    }
    pthread_mutex_unlock(&s_case_lock);''','''    pthread_mutex_lock(&s_case_lock);
    unsigned slot=case_cache_slot(path);
    if(slot<CASE_CACHE_SIZE&&s_case_cache[slot].orig[0]){
        strcpy(path,s_case_cache[slot].resolved);
        pthread_mutex_unlock(&s_case_lock);return;
    }
    pthread_mutex_unlock(&s_case_lock);''')
    # Cache only fully representable strings, preventing truncated entries being mistaken for paths.
    s=once(s,'''        if (s_case_cache_count < CASE_CACHE_SIZE) {
            strncpy(s_case_cache[s_case_cache_count].orig, orig_path, sizeof(s_case_cache[0].orig) - 1);
            strncpy(s_case_cache[s_case_cache_count].resolved, resolved, sizeof(s_case_cache[0].resolved) - 1);
            s_case_cache_count++;
        }''','''        if(strlen(path)<sizeof s_case_cache[0].orig&&strlen(resolved)<sizeof s_case_cache[0].resolved){
            // Another thread could insert while the directory was read. Recompute under lock.
            slot=case_cache_slot(orig_path);
            if(slot<CASE_CACHE_SIZE){strcpy(s_case_cache[slot].orig,orig_path);strcpy(s_case_cache[slot].resolved,resolved);}
        }''')
    return s
