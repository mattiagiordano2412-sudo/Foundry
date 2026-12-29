"""Bounded tutorial-only draw trace. Apply after title/profile/load/options; no guest writes."""
CODE=r'''
static unsigned tut_trace_count;
static bool tut_trace_on(void){const char*p=getenv("USM_TUTORIAL_TRACE");return p&&*p=='1';}
static bool tut_trace_new(uint64_t h){static uint64_t seen[256];if(tut_trace_count>=256)return false;for(unsigned i=0;i<tut_trace_count;i++)if(seen[i]==h)return false;seen[tut_trace_count++]=h;return true;}
static void tut_trace_quad(Ctx*c){
 if(!tut_trace_on()||!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu)return;
 uint32_t p=c->esi,q=LD32(c->esp+4),actor=LD32(c->esp+12),ra=LD32(c->esp+16);
 if(!title_mem(p,0x48)||!title_mem(q,0x64)||!title_mem(actor,4))return;
 uint32_t vt=LD32(actor);if(vt==0x8947a8||vt==0x895790||title_recent()||load_recent()||pcopt_live())return;
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192)return;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 uint32_t np=LD32(p+0x44);char name[65]={0};for(unsigned i=0;i<64;i++){if(!title_mem(np+i,1))return;unsigned ch=LD8(np+i);if(!ch)break;if(ch<32||ch>126)return;name[i]=(char)ch;}
 if(!tut_trace_new(((uint64_t)ra<<32)|p))return;
 vlog("[TUTDRAW] quad ra=%08x actor=%08x vt=%08x panel=%08x name=%s box=%.2f,%.2f,%.2f,%.2f\n",ra,actor,vt,p,name,(double)l,(double)t,(double)r,(double)b);
}
static void tut_trace_text(Ctx*c){
 if(!tut_trace_on()||!title_mem(c->esp,72)||title_recent()||load_recent()||pcopt_live())return;
 uint32_t sp=c->esp,p=LD32(sp+8),ra=LD32(sp),ob=c->esi,caller=LD32(sp+68);if(!title_mem(p,1))return;
 unsigned len=0;uint64_t h=1469598103934665603ull;for(;len<200;len++){if(!title_mem(p+len,1))return;uint8_t v=LD8(p+len);if(!v)break;h=(h^v)*1099511628211ull;}
 uint32_t vt=title_mem(ob,4)?LD32(ob):0;
 if(!tut_trace_new(h^((uint64_t)ra<<32)))return;
 vlog("[TUTDRAW] text ra=%08x actor=%08x vt=%08x caller=%08x n=%u fp=%016llx xy=%.2f,%.2f z=%.2f scale=%.3f,%.3f\n",ra,ob,vt,caller,len,(unsigned long long)h,(double)LDF32(sp+12),(double)LDF32(sp+16),(double)LDF32(sp+20),(double)LDF32(sp+28),(double)LDF32(sp+32));
}
'''
def transform(s):
 a='void f_77afe0(Ctx* c) {';assert s.count(a)==1
 s=s.replace(a,'static void tut_trace_quad(Ctx*c);\n'+a+'\n    tut_trace_quad(c);',1)
 a='void f_779c40(Ctx*c){';assert s.count(a)==1
 s=s.replace(a,'static void tut_trace_text(Ctx*c);\n'+a+'\n    tut_trace_text(c);',1)
 return s+CODE
