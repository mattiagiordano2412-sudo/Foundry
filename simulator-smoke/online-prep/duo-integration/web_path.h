#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <math.h>
/* Exact world-space samples from the original visible primary web actor.
   Payload is covered by the existing authenticated Duo packet. Never use
   this as an authentication mechanism by itself. Candidate, not shipping. */
enum { WEB_POINTS=4, WEB_DATA_BYTES=52, WEB_HISTORY=32 };
typedef struct { bool visible; float p[WEB_POINTS][3]; } WebPath;
static inline float web_distance(const float*a,const float*b){
 return hypotf(hypotf(a[0]-b[0],a[1]-b[1]),a[2]-b[2]);
}
static inline bool web_path_valid(const WebPath*w,const float root[3]){
 if(!w||!root)return false;
 for(unsigned j=0;j<3;j++)if(!isfinite(root[j])||fabsf(root[j])>5000.f)return false;
 if(!w->visible)return true;
 for(unsigned i=0;i<WEB_POINTS;i++)for(unsigned j=0;j<3;j++)if(!isfinite(w->p[i][j])||fabsf(w->p[i][j])>5000.f)return false;
 if(web_distance(w->p[0],root)>4.f)return false;
 float direct=web_distance(w->p[0],w->p[3]),total=0;
 for(unsigned i=1;i<WEB_POINTS;i++)total+=web_distance(w->p[i-1],w->p[i]);
 /* Fail closed on hand-only effects, corrupted vectors and implausible paths. */
 return direct>=4.f&&direct<=120.f&&total<=180.f;
}
static inline void web_u32_write(uint8_t*b,uint32_t x){for(unsigned i=0;i<4;i++)b[i]=(uint8_t)(x>>(8*i));}
static inline uint32_t web_u32_read(const uint8_t*b){return (uint32_t)b[0]|(uint32_t)b[1]<<8|(uint32_t)b[2]<<16|(uint32_t)b[3]<<24;}
static inline bool web_path_encode(const WebPath*w,const float root[3],uint8_t out[WEB_DATA_BYTES]){
 if(!out||!web_path_valid(w,root))return false;
 _Static_assert(sizeof(float)==4,"32-bit float required");
 memset(out,0,WEB_DATA_BYTES);if(!w->visible)return true;out[0]=1;out[1]=WEB_POINTS;
 for(unsigned i=0;i<WEB_POINTS;i++)for(unsigned j=0;j<3;j++){uint32_t bits;memcpy(&bits,&w->p[i][j],4);web_u32_write(out+4+12*i+4*j,bits);}
 return true;
}
static inline bool web_path_decode(const uint8_t*b,size_t n,const float root[3],WebPath*out){
 if(!b||!out||n!=WEB_DATA_BYTES||b[0]>1||b[2]||b[3]||b[1]!=(b[0]?WEB_POINTS:0))return false;
 WebPath w={.visible=b[0]!=0};
 for(unsigned i=0;i<WEB_POINTS;i++)for(unsigned j=0;j<3;j++){uint32_t bits=web_u32_read(b+4+12*i+4*j);if(!w.visible&&bits)return false;memcpy(&w.p[i][j],&bits,4);}
 if(!web_path_valid(&w,root))return false;
 *out=w;return true;
}
typedef struct {uint32_t seq;uint64_t time;bool used;WebPath w;} WebSample;
typedef struct {WebSample slots[WEB_HISTORY];} WebQueue;
static inline bool web_queue_add(WebQueue*q,uint32_t seq,uint64_t time,const WebPath*w){
 if(!q||!w)return false;
 WebSample *s=&q->slots[seq%WEB_HISTORY];
 if(s->used&&(int32_t)(seq-s->seq)<=0)return false;
 *s=(WebSample){.seq=seq,.time=time,.used=true,.w=*w};return true;
}
static inline bool web_queue_get(const WebQueue*q,uint32_t seq,uint64_t now,WebPath*w){
 if(!q||!w)return false;
 const WebSample*s=&q->slots[seq%WEB_HISTORY];
 if(!s->used||s->seq!=seq||now<s->time||now-s->time>400||!s->w.visible)return false;
 *w=s->w;return true;
}
/* Interpolate two actual samples only when their physical building anchor
   agrees; never lerp toward a different building or invent a missing rope. */
static inline bool web_blend(const WebPath*a,const WebPath*b,float u,WebPath*out){
 if(!a||!b||!out||!a->visible||!b->visible||!isfinite(u)||u<0||u>1||web_distance(a->p[3],b->p[3])>.25f)return false;
 WebPath w={.visible=true};for(unsigned i=0;i<WEB_POINTS;i++)for(unsigned j=0;j<3;j++)w.p[i][j]=a->p[i][j]+u*(b->p[i][j]-a->p[i][j]);*out=w;return true;
}

/* Exact displayed pose pair, not packet arrival order. Both paths are
   authenticated original samples and must share the same physical anchor
   to interpolate. If not, retain only the older exact path while its root
   still agrees with the displayed body; never predict or bridge buildings. */
static inline bool web_select_playout(const WebQueue*q,uint32_t a,uint32_t b,float alpha,unsigned anim_a,unsigned anim_b,uint64_t now,const float root[3],WebPath*out){
 if(!isfinite(alpha)||alpha<0||alpha>1||!q||!out)return false;
 WebPath p,z,m;
 if(alpha>=1.f){return anim_b==1&&web_queue_get(q,b,now,out)&&web_path_valid(out,root);}
 if(anim_a!=1||!web_queue_get(q,a,now,&p)||(a!=b&&anim_b!=1&&alpha>=.5f))return false;
 if(alpha>0&&a!=b&&anim_b==1&&web_queue_get(q,b,now,&z)&&web_blend(&p,&z,alpha,&m)&&web_path_valid(&m,root)){*out=m;return true;}
 if(!web_path_valid(&p,root))return false;
 *out=p;return true;
}
