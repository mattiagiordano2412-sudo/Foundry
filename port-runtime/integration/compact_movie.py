"""Keep the original Bink path unchanged for full-size builds; optional local native MOV/HEVC adapter."""
def transform(s):
 def repl(a,b):
  nonlocal s
  assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
 repl('#include "pad.h"','#include "pad.h"\n#include "native_movie.h"')
 repl('static FILE* g_f;', 'static FILE* g_f;\nstatic USMNativeMovie *g_native;')
 repl('static void* movie_main(void* a) {','''static int read_native_frame(void) {
    // One second audio lookahead, bounded by the same FIFO as original Bink playback.
    if(g_ntracks){
        int16_t pcm[4096*2];
        while(atomic_load(&g_mrun) && g_aw-g_ar < 2u*g_arate){
            int n=usm_native_movie_audio(g_native,pcm,4096);if(n<=0)break;
            if(g_aw-g_ar+2u*(unsigned)n>AF_N)break;
            for(int i=0;i<2*n;i++)g_af[(g_aw+i)&(AF_N-1)]=pcm[i];
            __sync_synchronize();g_aw+=2u*(unsigned)n;
        }
    }
    pthread_mutex_lock(&g_mlock);int slot=0;while(slot==g_pub||slot==g_busy)slot++;pthread_mutex_unlock(&g_mlock);
    uint64_t t0=now_us();if(!usm_native_movie_frame(g_native,g_ring[slot],(size_t)g_w*g_h*3/2))return 0;
    pthread_mutex_lock(&g_mlock);g_pub=slot;g_seq++;pthread_mutex_unlock(&g_mlock);g_dec_us+=now_us()-t0;g_decoded++;return 1;
}
static void* movie_main(void* a) {''')
 repl('if (!read_frame(next)) break;','if (!(g_native ? read_native_frame() : read_frame(next))) break;')
 repl('    fclose(g_f), g_f = NULL;\n    pthread_mutex_destroy','    if(g_f)fclose(g_f);g_f=NULL;\n    if(g_native)usm_native_movie_close(g_native);g_native=NULL;\n    pthread_mutex_destroy')
 repl('/* the header as libavformat/bink.c reads it; 0 if it is not a Bink 1 movie we can play */','''/* Compact movie marker: magic USM1, then dimensions, exact frame count,
   fps numerator/denominator, rate and channel count from verified source data.
   The adjacent MP4 is the owner's local converted video. */
static int open_compact(const char *path) {
    if(strncmp(path,"romfs:/",7))return 0;
    FILE *marker=fopen(path,"rb");if(!marker)return 0;uint32_t h[8]={0};size_t n=fread(h,4,8,marker);fclose(marker);
    if(n!=8||h[0]!=0x314d5355u)return 0;
    if(!h[1]||!h[2]||!h[3]||h[3]>1000000||!h[4]||!h[5]||h[6]>65535||h[7]>2||(h[7]&&!h[6])||h[1]>4096||h[2]>4096||(h[1]&1)||(h[2]&1))return -1;
    char full[1024];int k=snprintf(full,sizeof full,"%s/%s",g_game_dir,path+7);if(k<5||k>=(int)sizeof full-1)return -1;
    char *ext=strrchr(full,'.');if(!ext||strcasecmp(ext,".dat"))return -1;strcpy(ext,".mp4");
    g_native=usm_native_movie_open(full,h[1],h[2],h[6],h[7]);if(!g_native)return -1;
    g_w=h[1];g_h=h[2];g_frames=h[3];g_fps_num=h[4];g_fps_den=h[5];g_arate=(uint16_t)h[6];g_ntracks=h[7]?1:0;g_aflags=h[7]==2?0x2000:0;
    for(int i=0;i<3;i++)g_ring[i]=malloc((size_t)g_w*g_h*3/2);
    if(!g_ring[0]||!g_ring[1]||!g_ring[2])goto fail;
    pthread_mutex_init(&g_mlock,NULL);g_mrun=1;g_mdone=0;g_seq=g_seen=0;g_pub=g_busy=-1;g_aw=g_ar=g_under=g_decoded=0;g_dec_us=0;g_mt0=now_us();
    if(pthread_create(&g_mthread,NULL,movie_main,NULL)!=0){pthread_mutex_destroy(&g_mlock);goto fail;}
    g_athread_on=g_ntracks&&pthread_create(&g_athread,NULL,audio_main,NULL)==0;
    g_open=1;usm_pad_context_movie(true);return 1;
fail:
    for(int i=0;i<3;i++){free(g_ring[i]);g_ring[i]=NULL;}usm_native_movie_close(g_native);g_native=NULL;return -1;
}
/* the header as libavformat/bink.c reads it; 0 if it is not a Bink 1 movie we can play */''')
 repl('    if (!open_movie(dat)) { vlog("movie %s: %s missing or not a Bink 1 movie, skipped\\n", base, dat); return; }','''    int compact=open_compact(dat);
    if(compact<0){fatal("Compact movie decoder failed; restore the full-size build.");return;}
    if (!compact && !open_movie(dat)) { vlog("movie %s: %s missing or not a Bink 1 movie, skipped\\n", base, dat); return; }''')
 return s
