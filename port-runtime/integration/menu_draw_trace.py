"""Opt-in trace of true NGL frontend draws, no guest writes or raw text.
Requires menu_trace.py first (shared range/check/log helpers).
"""
def transform(s):
    anchor='void f_594df0(Ctx* c) {'
    assert s.count(anchor)==1
    s=s.replace(anchor,'''static void menu_trace_frontend(Ctx*c);
static void menu_trace_quad(Ctx*c);
static void menu_trace_ngl_text(Ctx*c);
static void menu_trace_mesh(Ctx*c);
'''+anchor+'\n    menu_trace_frontend(c);\n')
    for target,call in (('77afe0','menu_trace_quad(c);'),('779c40','menu_trace_ngl_text(c);'),('770360','menu_trace_mesh(c);')):
        anchor='void f_'+target+'(Ctx* c) {'
        assert s.count(anchor)==1
        s=s.replace(anchor,anchor+'\n    '+call+'\n    ')
    s+=r'''
#include <time.h>
static unsigned menu_draw_trace_active,menu_draw_trace_hits,menu_draw_trace_title;
static bool menu_draw_trace_ready(void){
    if(!menu_trace_on())return false;
    static uint64_t start;static unsigned delay=20;
    struct timespec ts;if(clock_gettime(CLOCK_MONOTONIC,&ts))return menu_draw_trace_active!=0;
    uint64_t now=(uint64_t)ts.tv_sec*1000000000ull+(uint64_t)ts.tv_nsec;
    if(!start){start=now;const char*s=getenv("USM_MENU_TRACE_START");if(s){unsigned d=(unsigned)strtoul(s,NULL,10);if(d<=120)delay=d;}}
    if(!menu_draw_trace_active&&now>=start+(uint64_t)delay*1000000000ull){menu_draw_trace_active=1;vlog("[MENUDRAW] elapsed activation delay=%u\n",delay);}
    return menu_draw_trace_active!=0;
}
static void menu_trace_frontend(Ctx*c){
    if(!menu_trace_on()||!menu_trace_range(c->esp,4))return;
    uint32_t ra=LD32(c->esp);
    static unsigned calls;if(calls++<8)vlog("[MENUDRAW] cursor hook ra=%08x\n",ra);
    if(ra==0x6191f3u||ra==0x60c107u){
        if(!menu_draw_trace_active)vlog("[MENUDRAW] frontend cursor call ra=%08x\n",ra);
        menu_draw_trace_active=1;menu_draw_trace_hits++;
    }
}
static void menu_trace_quad(Ctx*c){
    static uint64_t seen[256];static unsigned used;
    if(!menu_draw_trace_ready()||!menu_draw_trace_title||menu_draw_trace_hits>menu_draw_trace_title+2||used>=256||!menu_trace_range(c->esp,8))return;
    uint32_t q=LD32(c->esp+4),ra=LD32(c->esp);if(!menu_trace_range(q,0x64))return;
    float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
    for(unsigned i=0;i<4;i++){float x=LDF32(q+i*20),y=LDF32(q+i*20+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192)return;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
    uint32_t tex=LD32(q+0x60),blend=LD32(q+0x58);
    uint64_t h=menu_trace_mix(1469598103934665603ull,ra);h=menu_trace_mix(h,tex);
    float v[4]={l,t,r,b};for(unsigned i=0;i<4;i++)h=menu_trace_mix(h,(uint32_t)(int32_t)lroundf(v[i]/8.f));
    if(!menu_trace_new(seen,&used,256,h))return;
    char panel_name[65]={0};uint32_t panel=c->esi,caller=0;
    if(ra==0x6160ccu&&menu_trace_range(panel,0x48)&&menu_trace_range(c->esp,20)){
        caller=LD32(c->esp+16);uint32_t np=LD32(panel+0x44);
        for(unsigned j=0;j<64&&np&&np<=UINT32_MAX-j&&menu_trace_range(np+j,1);j++){
            uint8_t ch=LD8(np+j);if(!ch)break;if(ch<32||ch>126){panel_name[0]=0;break;}panel_name[j]=(char)ch;
        }
    }
    vlog("[MENUDRAW] quad n=%u framehint=%u ra=%08x tex=%08x blend=%u box=%.1f,%.1f,%.1f,%.1f z=%.5f panel=%08x caller=%08x name=%s verts=%.1f,%.1f:%.1f,%.1f:%.1f,%.1f:%.1f,%.1f\n",used,menu_draw_trace_hits,ra,tex,blend,(double)l,(double)t,(double)r,(double)b,(double)LDF32(q+0x50),panel,caller,panel_name,(double)LDF32(q),(double)LDF32(q+4),(double)LDF32(q+20),(double)LDF32(q+24),(double)LDF32(q+40),(double)LDF32(q+44),(double)LDF32(q+60),(double)LDF32(q+64));
}
static void menu_trace_ngl_text(Ctx*c){
    static uint64_t seen[192];static unsigned used;
    if(!menu_draw_trace_ready()||used>=192||!menu_trace_range(c->esp,36))return;
    uint32_t sp=c->esp,p=LD32(sp+8),ra=LD32(sp),font=LD32(sp+4);if(!p)return;
    unsigned len=0;uint64_t th=1469598103934665603ull;
    for(;len<96;len++){if(p>UINT32_MAX-len||!menu_trace_range(p+len,1))return;uint8_t v=LD8(p+len);if(!v)break;th=menu_trace_mix(th,v);}
    float x=LDF32(sp+12),y=LDF32(sp+16),z=LDF32(sp+20),sx=LDF32(sp+28),sy=LDF32(sp+32);
    if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192||!isfinite(sx)||!isfinite(sy))return;
    if(!menu_draw_trace_title&&ra==0x61774au&&th==0xa1c7698ae138497aull&&fabsf(x-180.f)<3.f&&fabsf(y-237.67f)<3.f&&fabsf(z-901.25f)<.01f){menu_draw_trace_title=menu_draw_trace_hits;vlog("[MENUDRAW] stable title capture begins framehint=%u\n",menu_draw_trace_title);}
    uint64_t h=menu_trace_mix(th,ra);h=menu_trace_mix(h,(uint32_t)(int32_t)lroundf(x/8.f));h=menu_trace_mix(h,(uint32_t)(int32_t)lroundf(y/8.f));
    if(!menu_trace_new(seen,&used,192,h))return;
    uint32_t obj=0,vt=0,caller=0;
    if(ra==0x61774au&&menu_trace_range(c->esi,0x68)&&menu_trace_range(sp,72)){obj=c->esi;vt=LD32(obj);caller=LD32(sp+68);}
    vlog("[MENUDRAW] string framehint=%u ra=%08x font=%08x fingerprint=%016llx n=%u xy=%.2f,%.2f z=%.5f scale=%.4f,%.4f obj=%08x vt=%08x caller=%08x\n",menu_draw_trace_hits,ra,font,(unsigned long long)th,len,(double)x,(double)y,(double)z,(double)sx,(double)sy,obj,vt,caller);
}
static void menu_trace_mesh(Ctx*c){
    static uint64_t seen[64];static unsigned used;
    if(!menu_draw_trace_ready()||!menu_draw_trace_title||menu_draw_trace_hits>menu_draw_trace_title+2||used>=64||!menu_trace_range(c->esp,20))return;
    uint32_t sp=c->esp,ra=LD32(sp),mesh=LD32(sp+4),m=LD32(sp+8);
    if(ra!=0x615f9eu||!menu_trace_range(mesh,4)||!menu_trace_range(m,64))return;
    uint32_t name=LD32(mesh),id=menu_trace_range(name,4)?LD32(name):0;float x=LDF32(m+48),y=LDF32(m+52),z=LDF32(m+56);
    if(!isfinite(x)||!isfinite(y)||!isfinite(z)||fabsf(x)>8192||fabsf(y)>8192)return;
    uint64_t h=menu_trace_mix(1469598103934665603ull,mesh);h=menu_trace_mix(h,LD32(m+48));h=menu_trace_mix(h,LD32(m+52));
    if(!menu_trace_new(seen,&used,64,h))return;
    vlog("[MENUDRAW] mesh framehint=%u ra=%08x mesh=%08x id=%08x pos=%.2f,%.2f,%.2f diag=%.4f,%.4f,%.4f eax=%08x\n",menu_draw_trace_hits,ra,mesh,id,(double)x,(double)y,(double)z,(double)LDF32(m),(double)LDF32(m+20),(double)LDF32(m+40),c->eax);
}
'''
    return s

