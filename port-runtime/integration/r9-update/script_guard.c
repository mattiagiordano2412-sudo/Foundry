#define _POSIX_C_SOURCE 200809L
#include "script_guard.h"
#include <stddef.h>
#include <stdint.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>
#include <errno.h>
#include <sys/stat.h>
typedef struct {uint32_t h[8]; uint64_t n; uint8_t b[64]; size_t used;} SHA;
static uint32_t rot(uint32_t x,unsigned n){return (x>>n)|(x<<(32-n));}
static void block(SHA*s,const uint8_t*b){
 static const uint32_t k[64]={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2};
 uint32_t w[64];for(int i=0;i<16;i++)w[i]=(uint32_t)b[4*i]<<24|(uint32_t)b[4*i+1]<<16|(uint32_t)b[4*i+2]<<8|b[4*i+3];
 for(int i=16;i<64;i++){uint32_t x=w[i-15],y=w[i-2];w[i]=w[i-16]+(rot(x,7)^rot(x,18)^(x>>3))+w[i-7]+(rot(y,17)^rot(y,19)^(y>>10));}
 uint32_t a=s->h[0],bb=s->h[1],c=s->h[2],d=s->h[3],e=s->h[4],f=s->h[5],g=s->h[6],h=s->h[7];
 for(int i=0;i<64;i++){uint32_t t=h+(rot(e,6)^rot(e,11)^rot(e,25))+((e&f)^(~e&g))+k[i]+w[i],z=(rot(a,2)^rot(a,13)^rot(a,22))+((a&bb)^(a&c)^(bb&c));h=g;g=f;f=e;e=d+t;d=c;c=bb;bb=a;a=t+z;}
 uint32_t v[]={a,bb,c,d,e,f,g,h};for(int i=0;i<8;i++)s->h[i]+=v[i];
}
static void push(SHA*s,const uint8_t*p,size_t n){s->n+=n;while(n){size_t z=64-s->used;if(z>n)z=n;memcpy(s->b+s->used,p,z);s->used+=z;p+=z;n-=z;if(s->used==64){block(s,s->b);s->used=0;}}}
static SHA sha_start(void){SHA s={.h={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}};return s;}
static void sha_finish(SHA*s,uint8_t out[32]){uint64_t bits=s->n*8;uint8_t pad[128]={0x80};size_t z=s->used<56?56-s->used:120-s->used;for(int i=0;i<8;i++)pad[z+i]=(uint8_t)(bits>>(56-8*i));push(s,pad,z+8);for(int i=0;i<32;i++)out[i]=(uint8_t)(s->h[i/4]>>(24-8*(i%4)));}
#define LIMIT (1024ull*1024ull*1024ull)
#define META_MAX (16u*1024u*1024u)
#define SCRIPT_MAX (16u*1024u*1024u)
#define ROW_MAX 65535u
typedef struct {uint32_t hash,type,offset,size;} Row;
typedef struct {uint64_t size;uint32_t data,dir,count;uint8_t *meta;Row*rows;bool sensitive;} Pack;
static uint32_t u32(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static uint16_t u16(const uint8_t*p){return (uint16_t)p[0]|(uint16_t)p[1]<<8;}
static bool read_at(int fd,uint64_t pos,void*output,size_t n){
 uint8_t*p=output;while(n){ssize_t z=pread(fd,p,n,(off_t)pos);if(z<0&&errno==EINTR)continue;if(z<=0)return false;p+=z;pos+=(uint64_t)z;n-=(size_t)z;}return true;
}
static bool sensitive(uint32_t t){return t==15||t==16||t==27||t==29||t==42||t==43;}
bool usm_script_is_pcpack(const char*p){
 if(!p)return false;
 if(!strcasecmp(p,"Data/packs/SCNANIMS_PC.PAK"))return true;
 if(strncasecmp(p,"Data/packs/pc/",14))return false;
 size_t n=strlen(p);return n>21&&!strcasecmp(p+n-7,".PCPACK");
}
static void free_pack(Pack*p){free(p->meta);free(p->rows);memset(p,0,sizeof*p);}
static bool parse_pack(int fd,Pack*p){
 uint8_t hdr[0x300];struct stat st;
 if(fstat(fd,&st)||!S_ISREG(st.st_mode)||st.st_size<(off_t)sizeof hdr||(uint64_t)st.st_size>LIMIT||!read_at(fd,0,hdr,sizeof hdr))return false;
 /* Exact owner format; no guessed fallback layout. */
 if(u32(hdr)!=14||u32(hdr+4)!=589||u32(hdr+8)!=301||u32(hdr+12)!=585||u32(hdr+16)!=277||u32(hdr+24)!=48||u32(hdr+0x2fc)!=0xe3e3e3e3u)return false;
 uint32_t d=u32(hdr+28),n=u32(hdr+0x44)&0xffffff,r=u32(hdr+0x4c)&0xffffff;
 uint64_t z=0x300ull+(n?4ull*(n+1):0);
 if(d> META_MAX||d>(uint64_t)st.st_size||z>d||r>ROW_MAX||16ull*r>d-z)return false;
 p->meta=malloc(d);p->rows=calloc(r?r:1,sizeof *p->rows);
 if(!p->meta||!p->rows||!read_at(fd,0,p->meta,d))goto fail;
 p->size=st.st_size;p->data=d;p->dir=z;p->count=r;
 for(unsigned i=0;i<r;i++){
  const uint8_t*b=p->meta+z+16*i;Row*a=&p->rows[i];*a=(Row){u32(b),u32(b+4),u32(b+8),u32(b+12)};
  if(!a->type||a->type>69||!a->size||(uint64_t)a->offset+a->size>p->size-d)goto fail;
  if(i){Row*q=a-1;if(q->type>a->type||(q->type==a->type&&q->hash>=a->hash))goto fail;}
  if(sensitive(a->type))p->sensitive=true;
 }
 return true;
fail:free_pack(p);return false;
}
static bool sha_fd(int f,uint64_t at,uint64_t n,uint8_t out[32]){
 SHA s=sha_start();uint8_t b[16384];while(n){size_t z=n<sizeof b?(size_t)n:sizeof b;if(!read_at(f,at,b,z))return false;push(&s,b,z);n-=z;at+=z;}sha_finish(&s,out);return true;
}
static bool equal_span(int a,uint64_t x,int b,uint64_t y,uint64_t n){
 uint8_t l[8192],r[8192];while(n){size_t q=n<sizeof l?(size_t)n:sizeof l;if(!read_at(a,x,l,q)||!read_at(b,y,r,q)||memcmp(l,r,q))return false;n-=q;x+=q;y+=q;}return true;
}
static bool known(unsigned op){
 switch(op){case 0:case 1:case 2:case 3:case 4:case 5:case 6:case 7:case 8:case 9:case 10:case 11:case 12:case 13:case 14:case 15:case 16:case 18:case 20:case 21:case 22:case 23:case 24:case 27:case 28:case 29:case 30:case 33:case 34:case 37:case 38:case 43:case 44:case 45:case 46:case 47:case 49:case 50:case 51:case 53:case 54:case 55:case 56:case 57:case 58:case 59:return true;default:return false;}
}
static unsigned operand(unsigned mode){return mode>=4&&mode<=7?2:((mode>=1&&mode<=3)||(mode>=8&&mode<=11)||(mode>=15&&mode<=17)?4:0);}
static uint32_t literal(const uint8_t*p){return (uint32_t)u16(p+2)<<16|u16(p+4);}
static float as_float(uint32_t x){float v;memcpy(&v,&x,4);return v;}
bool usm_script_approval_valid(const USMScriptApproval*a){
 if(!a||!memchr(a->path,0,sizeof a->path)||!a->path[0]||a->semantic!=1||!a->resource_hash||a->resource_size<0x72||a->resource_size>SCRIPT_MAX||
  a->literal_offset<0x6c||(a->literal_offset&1)||a->literal_offset>a->resource_size-6||a->old_bits==a->new_bits)return false;
 float old=as_float(a->old_bits),v=as_float(a->new_bits);
 return isfinite(old)&&isfinite(v)&&isfinite(a->minimum)&&isfinite(a->maximum)&&
  old>=0.125f&&old<=120.f&&v>=0.125f&&v<=120.f&&a->minimum>=old*0.875f&&a->maximum<=old*1.125f&&
  a->minimum>=0.125f&&a->maximum<=120.f&&a->minimum<=a->maximum&&v>=a->minimum&&v<=a->maximum;
}
static bool verify_edit(const uint8_t*b,const uint8_t*c,uint32_t n,const USMScriptApproval*a){
 if(n<0x6c||a->literal_offset<0x6c||a->literal_offset>n-6||a->resource_size!=n||
 !isfinite(a->minimum)||!isfinite(a->maximum)||a->minimum>a->maximum)return false;
 uint32_t len=u32(b+0x34);if(len&1||len>n-0x6c)return false;
 if(memcmp(b,c,a->literal_offset+2)||memcmp(b+a->literal_offset+6,c+a->literal_offset+6,n-a->literal_offset-6))return false;
 unsigned off=0x6c,end=off+len;bool found=false;
 while(off<end){
  if(end-off<2)return false;
  uint16_t w=u16(b+off);unsigned op=w>>8,mode=w&0x7f;
  if(!known(op)||mode>17)return false;
  unsigned delta=2+((w&0x80)?2:0)+operand(mode);if(delta>end-off)return false;
  if(off==a->literal_offset){if(w!=0x1d01||delta!=6||literal(b+off)!=a->old_bits||!isfinite(as_float(a->old_bits)))return false;float v=as_float(literal(c+off));if(literal(c+off)!=a->new_bits||!isfinite(v)||v<a->minimum||v>a->maximum)return false;found=true;}
  off+=delta;
 }
 return found;
}
static bool reviewed(const char*path,int b,int c,uint32_t base_off,const Row*r,const uint8_t*base_sha,const USMScriptApproval*list,size_t n,uint64_t*used){
 const USMScriptApproval*a=NULL;
 if(r->size>SCRIPT_MAX||!base_sha)return false;
 for(size_t i=0;i<n;i++)if(list[i].path[0]&&!strcmp(path,list[i].path)&&list[i].resource_hash==r->hash&&list[i].resource_size==r->size&&!memcmp(list[i].pack_sha256,base_sha,32)){
  if(a)return false;
  a=&list[i];
 }
 if(!a||!usm_script_approval_valid(a))return false;
 uint8_t digest[32];if(!sha_fd(b,(uint64_t)base_off+r->offset,r->size,digest)||memcmp(digest,a->script_sha256,32))return false;
 uint8_t *before=malloc(r->size),*after=malloc(r->size);bool ok=before&&after&&read_at(b,(uint64_t)base_off+r->offset,before,r->size)&&read_at(c,(uint64_t)base_off+r->offset,after,r->size)&&verify_edit(before,after,r->size,a);
 free(before);free(after);if(ok)*used|=UINT64_C(1)<<(a-list);return ok;
}
bool usm_script_guard_fd(const char*path,int base,int output,const uint8_t*base_sha,const USMScriptApproval*a,size_t n){
 if(!usm_script_is_pcpack(path))return false;
 if(n>64||(!a&&n)||output<0)return false;
 uint64_t expected=0,used=0;for(size_t i=0;i<n;i++)if(!strcmp(path,a[i].path))expected|=UINT64_C(1)<<i;
 Pack p={0},q={0};bool ok=false;
 if(!parse_pack(output,&q))goto end;
 /* New data packs may not introduce any script/mission rows. Catalog and safe
    content validation are independent; this guard does not authorize creation. */
 if(base<0){ok=!q.sensitive&&!expected;goto end;}
 if(!parse_pack(base,&p)||!base_sha)goto end;
 uint8_t real[32];if(!sha_fd(base,0,p.size,real)||memcmp(real,base_sha,32))goto end;
 if(!p.sensitive&&!q.sensitive){ok=!expected;goto end;}
 /* Sensitive packs: keep directory, relocation/dependency metadata, every
    nonliteral script byte and all mission/instance/global resources exact. */
 if(p.data!=q.data||p.size!=q.size||p.count!=q.count||memcmp(p.meta,q.meta,p.data))goto end;
 for(unsigned i=0;i<p.count;i++){
  Row*r=&p.rows[i];if(!sensitive(r->type))continue;uint64_t off=(uint64_t)p.data+r->offset;
  if(equal_span(base,off,output,off,r->size))continue;
  for(unsigned j=0;j<p.count;j++)if(j!=i){Row*x=&p.rows[j];if((uint64_t)r->offset<x->offset+(uint64_t)x->size&&(uint64_t)x->offset<r->offset+(uint64_t)r->size)goto end;}
  if(r->type!=15||!reviewed(path,base,output,p.data,r,real,a,n,&used))goto end;
 }
 ok=used==expected;
end:free_pack(&p);free_pack(&q);return ok;
}

/* Original aggregate catalog is a separate format: preserve it exactly until
   a specifically verified new mission authoring schema exists. Do not let a
   standard PCPACK be disguised as an unrelated data file. Known SCNANIMS
   ordinary resource container is validated by usm_script_guard_fd. */
bool usm_script_check_other_asset(const char*path,int base,int out){
 if(!path||out<0)return false;
 struct stat a,b;if(fstat(out,&b)||!S_ISREG(b.st_mode)||b.st_size<0)return false;
 if(!strcasecmp(path,"Data/packs/amalga_PC.PAK")){
  return base>=0&&!fstat(base,&a)&&S_ISREG(a.st_mode)&&a.st_size==b.st_size&&equal_span(base,0,out,0,(uint64_t)b.st_size);
 }
 if(b.st_size>=20){uint8_t h[20];if(!read_at(out,0,h,sizeof h))return false;
  if(u32(h)==14&&u32(h+4)==589&&u32(h+8)==301&&u32(h+12)==585&&u32(h+16)==277)return false;}
 return true;
}
