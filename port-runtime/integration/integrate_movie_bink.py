from pathlib import Path
import sys
def x(s,a,b):
 if s.count(a)!=1:raise RuntimeError("movie anchor "+a[:120]+" count="+str(s.count(a)))
 return s.replace(a,b)
def transform(s):
 compact='static int open_compact(' in s
 s=x(s,'#include "android_compat.h"','#include "android_compat.h"\n#ifdef USM_UPDATE_ENABLED\n#include "content_overlay.h"\n#include "movie_media.h"\n#include <fcntl.h>\n#include <stdatomic.h>\nstatic _Atomic bool g_movie_bad=false;\nstatic bool g_movie_signed=false;\nstatic int g_signed_prefetched=0;\nstatic void movie_patch_fault(void){if(g_movie_signed){atomic_store(&g_movie_bad,true);usm_content_movie_fault();}}\n#endif')
 if compact:
  s=x(s,'static USMNativeMovie *g_native;','static USMNativeMovie *g_native;\n#ifdef USM_UPDATE_ENABLED\nstatic USMMovieLease g_movie_lease={.fd=-1};\n#endif')
  s=x(s,'if(g_native)usm_native_movie_close(g_native);g_native=NULL;','if(g_native)usm_native_movie_close(g_native);g_native=NULL;\n#ifdef USM_UPDATE_ENABLED\n    usm_content_movie_release(&g_movie_lease);\n#endif')
  # acquire verified MP4 direct path with lifetime lease only for selected exact canonical movie
  s=x(s,'g_native=usm_native_movie_open(full,h[1],h[2],h[6],h[7]);if(!g_native)return -1;', '''#ifdef USM_UPDATE_ENABLED
    char resource[256];int rn=snprintf(resource,sizeof resource,"%s",path);
    if(rn<0||(size_t)rn>=sizeof resource)return -1;
    char*rext=strrchr(resource,'.');if(!rext)return -1;strcpy(rext,".mp4");
    if(!atomic_load(&g_movie_bad)&&usm_content_movie_claimed(resource,2)){
        g_movie_signed=true;
        if(!usm_content_movie_acquire(resource,&g_movie_lease)){
            g_native=usm_native_movie_open_timed(g_movie_lease.path,h[1],h[2],h[6],h[7],h[3],h[4],h[5]);
            if(g_native&&!usm_content_movie_check(&g_movie_lease)){usm_native_movie_close(g_native);g_native=NULL;}
        }
        if(!g_native){movie_patch_fault();usm_content_movie_release(&g_movie_lease);g_movie_signed=false;}
    }
    if(!g_native)
#endif
    g_native=usm_native_movie_open(full,h[1],h[2],h[6],h[7]);if(!g_native)return -1;''')
  s=x(s,'usm_native_movie_close(g_native);g_native=NULL;return -1;','usm_native_movie_close(g_native);g_native=NULL;\n#ifdef USM_UPDATE_ENABLED\n    if(g_movie_signed){movie_patch_fault();usm_content_movie_release(&g_movie_lease);g_movie_signed=false;return open_compact(path);}\n#endif\n    return -1;')
  s=x(s,'static int read_native_frame(void) {','static int read_native_frame(void) {\n#ifdef USM_UPDATE_ENABLED\n    if(g_movie_signed&&!usm_content_movie_check(&g_movie_lease))return 0;\n#endif')
  s=x(s,'if(n<0){vlog("movie: compact audio decode failed\\n");break;}','if(n<0){vlog("movie: compact audio decode failed\\n");\n#ifdef USM_UPDATE_ENABLED\n                if(g_movie_signed){movie_patch_fault();return 0;}\n#endif\n                break;}')
 # safe decode bounds actual source frame validation; mark invalid frame instead of unsafe copying.
 s=x(s,'            pthread_mutex_lock(&g_mlock);\n            int s = 0;','''            if(g_fr->width!=(int)g_w||g_fr->height!=(int)g_h||
                (g_fr->format!=AV_PIX_FMT_YUV420P&&g_fr->format!=AV_PIX_FMT_YUVA420P&&g_fr->format!=AV_PIX_FMT_YUVJ420P))continue;
            bool valid=true;for(int pl=0;pl<3;pl++){int w=pl?(int)(g_w+1)/2:(int)g_w;if(!g_fr->data[pl]||g_fr->linesize[pl]<w)valid=false;}if(!valid)continue;
            pthread_mutex_lock(&g_mlock);
            int s = 0;''')
 s=x(s,'    decode(g_vc, g_pkt + at, n - at, 1);','''#ifdef USM_UPDATE_ENABLED
    uint32_t previous=g_seq;
#endif
    decode(g_vc, g_pkt + at, n - at, 1);
#ifdef USM_UPDATE_ENABLED
    if(g_movie_signed&&g_seq==previous)return 0;
#endif''')
 s=x(s,'    uint32_t next = 0;','''    uint32_t next = 0;
#ifdef USM_UPDATE_ENABLED
    next=(uint32_t)g_signed_prefetched;
#endif''')
 if compact:
  s=x(s,'{vlog("movie: decoder stopped at %u of %u frames\\n",next,g_frames);break;}','{vlog("movie: decoder stopped at %u of %u frames\\n",next,g_frames);\n#ifdef USM_UPDATE_ENABLED\n        movie_patch_fault();\n#endif\n        break;}')
 else:
  s=x(s,'if (!read_frame(next)) break;','if (!read_frame(next)){\n#ifdef USM_UPDATE_ENABLED\n        movie_patch_fault();\n#endif\n        break;}')
 # use independent verified FD for signed Bink, absolute trusted base for fallback
 s=x(s,'    if (!(g_f = fopen(path, "rb"))) return 0;','''#ifdef USM_UPDATE_ENABLED
    if(g_movie_signed){
        int fd=usm_content_open(path,O_RDONLY);if(fd<0)return 0;
        if(!usm_bink_validate(fd,NULL)){close(fd);return 0;}
        g_f=fdopen(fd,"rb");if(!g_f){close(fd);return 0;}
    }else if(usm_content_movie_claimed(path,1)){
        extern char g_game_dir[512];char original[1024];int n=snprintf(original,sizeof original,"%s/%s",g_game_dir,path+7);
        if(n<0||(size_t)n>=sizeof original||!(g_f=fopen(original,"rb")))return 0;
    }else
#endif
    if (!(g_f = fopen(path, "rb"))) return 0;''')
 # signed Bink first-frame decoding synchronous; same cleanup on thread startup failure.
 a='    pthread_attr_setstacksize(&at, 512 * 1024);'
 s=x(s,a,a+'''
#ifdef USM_UPDATE_ENABLED
    if(g_movie_signed){
        if(!read_frame(0)){
            pthread_attr_destroy(&at);g_mrun=0;pthread_mutex_destroy(&g_mlock);
            avcodec_free_context(&g_vc);avcodec_free_context(&g_ac);av_frame_free(&g_fr);
            for(int i=0;i<3;i++){free(g_ring[i]);g_ring[i]=NULL;}
            free(g_index);g_index=NULL;free(g_pkt);g_pkt=NULL;fclose(g_f);g_f=NULL;return 0;
        }
        g_signed_prefetched=1;
    }
#endif''')
 s=x(s,'    close_movie();\n','    close_movie();\n#ifdef USM_UPDATE_ENABLED\n    g_movie_signed=false;g_signed_prefetched=0;\n#endif\n') if s.count('    close_movie();\n')==1 else s
 # close_movie also appears BinkClose_, use exact next line to reset after BinkOpen only
 if 'g_movie_signed=false;g_signed_prefetched=0;' not in s:
  a='    close_movie();\n    g_shown = 0;' if compact else '    close_movie();\n    usm_pad_context_movie(false);\n    g_shown = 0;'
  s=x(s,a,a.replace('    close_movie();','    close_movie();\n#ifdef USM_UPDATE_ENABLED\n    g_movie_signed=false;g_signed_prefetched=0;\n#endif'))
 a='    if (!compact && !open_movie(dat))' if compact else '    if (!open_movie(dat))'
 cond='!compact' if compact else 'true'
 s=x(s,a,'''#ifdef USM_UPDATE_ENABLED
    if('''+cond+'''&&!atomic_load(&g_movie_bad)&&usm_content_movie_claimed(dat,1))g_movie_signed=true;
    int patched_open=0;if(g_movie_signed&&'''+cond+'''){
        patched_open=open_movie(dat);
        if(!patched_open){movie_patch_fault();g_movie_signed=false;g_signed_prefetched=0;}
    }
    if('''+cond+'''&&!patched_open&&!open_movie(dat))
#else
'''+a+'''
#endif''')
 # ensure #endif newline before original brace
 s=s.replace('#endif {','#endif\n    {')
 return s
if __name__=='__main__':
 p=Path(sys.argv[1]);p.write_text(transform(p.read_text()))
