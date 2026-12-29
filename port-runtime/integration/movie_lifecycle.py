"""Keep cutscene timing stable across iOS backgrounding and drain the final audio grain.
No decoder failure may hard-lock a story mission; retain a diagnostic in the log.
"""
def transform(s):
 # Native platform lifecycle implementation returns int; declare before use in the C movie module.
 s='extern int usm_android_paused(void);\n'+s
 def rep(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a,s.count(a));s=s.replace(a,b)
 rep('static _Atomic int g_mrun, g_mdone;','static _Atomic int g_mrun, g_mdone, g_audio_finished;\nstatic _Atomic uint64_t g_mdone_at;')
 rep('if(n<=0)break;','if(n<0){vlog("movie: compact audio decode failed\\n");break;}if(!n)break;')
 rep('    while (g_mrun && next < g_frames) {\n        double t','''    while (g_mrun && next < g_frames) {
        if(usm_android_paused()) {uint64_t paused_at=now_us();while(g_mrun&&usm_android_paused())svcSleepThread(10000000ull);t0+=now_us()-paused_at;continue;}
        double t''')
 rep('if (!(g_native ? read_native_frame() : read_frame(next))) break;','if (!(g_native ? read_native_frame() : read_frame(next))) {vlog("movie: decoder stopped at %u of %u frames\\n",next,g_frames);break;}')
 rep('    g_mdone = 1;\n    return NULL;','    atomic_store(&g_mdone_at,now_us());g_mdone = 1;\n    return NULL;')
 rep('if(!stream||!usm_audio_start(stream)){if(stream)usm_audio_close(stream);vlog("movie: native audio unavailable\\n");return NULL;}','if(!stream||!usm_audio_start(stream)){if(stream)usm_audio_close(stream);vlog("movie: native audio unavailable\\n");g_audio_finished=1;return NULL;}\n    bool active=true;')
 rep('    while(atomic_load(&g_mrun)) {\n        const uint32_t rd','''    while(atomic_load(&g_mrun)) {
        if(usm_android_paused()){if(active){usm_audio_pause(stream);active=false;}svcSleepThread(10000000ull);continue;}
        if(!active){if(!usm_audio_start(stream))break;active=true;}
        const uint32_t rd''')
 rep('        } else if(atomic_load(&g_mdone)) break;','''        } else if(atomic_load(&g_mdone)) {
            uint32_t left=(wr-rd)/2;memset(pcm,0,sizeof pcm);
            for(unsigned k=0;k<grain&&left;k++){
                double x=pos+k*step;uint32_t j=(uint32_t)x;if(j>=left)break;
                uint32_t k1=j+1<left?j+1:j;float f=(float)(x-j);
                for(unsigned channel=0;channel<2;channel++){
                    int16_t v0=g_af[(rd+2*j+channel)&(AF_N-1)],v1=g_af[(rd+2*k1+channel)&(AF_N-1)];
                    pcm[2*k+channel]=(int16_t)(v0+(v1-v0)*f);
                }
            }
            atomic_store(&g_ar,wr);if(left)usm_audio_write(stream,pcm,100000000LL);
            // Give queued audio a bounded drain window on natural completion, not manual skip.
            for(int i=0;i<10&&g_mrun&&!usm_android_paused();i++)svcSleepThread(10000000ull);
            break;
        }''')
 rep('    usm_audio_close(stream);\n    return NULL;','    usm_audio_close(stream);g_audio_finished=1;\n    return NULL;')
 rep('g_mrun=1;g_mdone=0;','g_mrun=1;g_mdone=0;g_audio_finished=0;g_mdone_at=0;')
 rep('g_mrun = 1, g_mdone = 0,','g_audio_finished=0;g_mdone_at=0;\n    g_mrun = 1, g_mdone = 0,')
 rep('if(compact<0){fatal("Compact movie decoder failed; restore the full-size build.");return;}','if(compact<0){vlog("movie %s: compact decoder failed; use full-size fallback\\n",base);return;}')
 rep('else if (g_mdone) ST32(bink + 12, LD32(bink + 8));','else if (g_mdone && (!g_athread_on || atomic_load(&g_audio_finished) || now_us()-atomic_load(&g_mdone_at)>250000)) ST32(bink + 12, LD32(bink + 8));')
 return s
