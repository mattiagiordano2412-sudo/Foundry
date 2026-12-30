#define _POSIX_C_SOURCE 200809L
#include "wbk_validate.h"
#include <sys/stat.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#define WBK_MAX (512ull*1024*1024)
typedef struct {uint64_t lo,hi;bool stream;} Range;
typedef struct {uint8_t *header;uint32_t size,count;uint64_t file;Range *r;USMWbkInfo info;} Bank;
static uint32_t u32(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static bool rd(int f,uint64_t p,void *v,size_t n){uint8_t *b=v;while(n){ssize_t z=pread(f,b,n,(off_t)p);if(z<0&&errno==EINTR)continue;if(z<=0)return false;b+=z;n-=z;p+=z;}return true;}
static bool span(uint64_t a,uint64_t n,uint64_t max){return a<=max&&n<=max-a;}
static int cmp(const void*a,const void*b){uint64_t x=((const Range*)a)->lo,y=((const Range*)b)->lo;return (x>y)-(x<y);}
static void clear(Bank*b){free(b->header);free(b->r);memset(b,0,sizeof *b);}
static bool allowed_flags(uint32_t f){switch(f){case 0x7:case 0x107:case 0x207:case 0x307:case 0x807:case 0x907:case 0xa07:case 0xb07:case 0x2107:case 0x2207:case 0x2307:case 0x2907:case 0x30a07:case 0x32207:case 0x32307:return true;}return false;}
static bool rate(uint32_t r){switch(r){case 6000:case 12000:case 16000:case 18000:case 20000:case 22000:case 22050:case 24000:case 32000:case 36000:case 44100:case 48000:return true;}return false;}
static bool load(int fd,Bank*b){
 struct stat st;uint8_t h[128];if(fstat(fd,&st)||!S_ISREG(st.st_mode)||st.st_size<4096||(uint64_t)st.st_size>WBK_MAX||!rd(fd,0,h,sizeof h)||memcmp(h,"WAVEBK11",8))return false;
 b->file=(uint64_t)st.st_size;b->size=u32(h+16);uint32_t resident=u32(h+20),stream=u32(h+24),streamlen=u32(h+28);
 if(b->size<4096||b->size>1024*1024||(b->size%4096)||!span(0,b->size,b->file)||!span(b->size,resident,stream)||!span(stream,streamlen,b->file))return false;
 b->count=u32(h+64);uint32_t entries=u32(h+68),psz=u32(h+80),poff=u32(h+84),ssz=u32(h+96),soff=u32(h+100);
 if(!b->count||b->count>8192||entries!=256||!span(entries,(uint64_t)b->count*40,b->size)||!psz||psz%32||poff<entries+(uint64_t)b->count*40||!span(poff,psz,b->size)||u32(h+92)!=UINT32_MAX||!ssz||soff<(uint64_t)poff+psz||!span(soff,ssz,b->size))return false;
 const unsigned zeros[]={72,76,88,104,108,112,116,120,124};for(unsigned i=0;i<sizeof zeros/sizeof*zeros;i++)if(u32(h+zeros[i]))return false;
 b->header=malloc(b->size);b->r=calloc(b->count,sizeof *b->r);if(!b->header||!b->r||!rd(fd,0,b->header,b->size)||memcmp(h,b->header,sizeof h))return false;
 for(uint32_t i=0;i<b->count;i++){const uint8_t*p=b->header+entries+i*40;uint32_t flags=u32(p+4),z=u32(p+8),samples=u32(p+12),name=u32(p+16),par=u32(p+20),off=u32(p+28);bool streamed=(flags&0x200)!=0;unsigned channels=0;for(unsigned x=(flags>>16)&255;x;x>>=1)channels+=x&1;if(!channels)channels=1;
  if(!allowed_flags(flags)||channels>2||!z||z%32||!samples||samples>(uint64_t)z*2/channels+63||!rate(u32(p+32))||name>=ssz||!memchr(b->header+soff+name,0,ssz-name)||!span((uint64_t)soff+name,32,b->size)||par%32||!span(par,32,psz)||u32(p+24)!=UINT32_MAX||u32(p+36)||off%4)return false;
  uint64_t lo=streamed?off:(uint64_t)b->size+off;
  if(streamed? (off<stream||off%4096||!span(off,((uint64_t)z+4095)&~4095ull,(uint64_t)stream+streamlen)):!span(off,z,resident))return false;
  b->r[i]=(Range){lo,lo+z,streamed};if(streamed)b->info.streamed++;else b->info.resident++;
 }
 qsort(b->r,b->count,sizeof *b->r,cmp);
 for(uint32_t i=1;i<b->count;i++){Range prior=b->r[i-1];uint64_t end=prior.stream?(prior.hi+4095)&~4095ull:prior.hi;if(b->r[i].lo<end)return false;}
 b->info.entries=b->count;b->info.bytes=b->file;return true;
}
bool usm_wbk_validate_fd(int fd,USMWbkInfo*out){Bank b={0};bool ok=load(fd,&b);if(out)*out=ok?b.info:(USMWbkInfo){0};clear(&b);return ok;}
static bool equal_range(int a,int b,uint64_t p,uint64_t end){uint8_t x[32768],y[32768];while(p<end){size_t n=end-p>sizeof x?sizeof x:(size_t)(end-p);if(!rd(a,p,x,n)||!rd(b,p,y,n)||memcmp(x,y,n))return false;p+=n;}return true;}
bool usm_wbk_validate_replacement(int a,int b){Bank x={0},y={0};bool ok=false;
 if(!load(a,&x)||!load(b,&y)||x.file!=y.file||x.size!=y.size||memcmp(x.header,y.header,x.size))goto done;
 /* Native stream queues logical encoded bytes, with final physical read rounded to 4096. All outside those logical ranges remains immutable, including padding. */
 uint64_t pos=x.size;
 for(uint32_t i=0;i<x.count;i++){Range r=x.r[i];if(!equal_range(a,b,pos,r.lo))goto done;pos=r.hi;}
 ok=equal_range(a,b,pos,x.file);
 done:clear(&x);clear(&y);return ok;
}
/* ID13 catalog guarantees exact original hash; gate either WBK-looking side, including format magic changes. */
bool usm_wbk_gate_pair(int a,int b){
 uint8_t x[6],y[6];struct stat ax,by;
 if(fstat(a,&ax)||fstat(b,&by)||ax.st_size<0||by.st_size<0)return false;
 bool am=ax.st_size>=6,bm=by.st_size>=6;
 if((am&&!rd(a,0,x,6))||(bm&&!rd(b,0,y,6)))return false;
 if((am&&!memcmp(x,"WAVEBK",6))||(bm&&!memcmp(y,"WAVEBK",6)))return usm_wbk_validate_replacement(a,b);
 return true;
}

bool usm_wbk_gate_path(const char*path,int a,int b){
 if(!path||b<0)return false;
 size_t n=strlen(path);
 bool named=n>=4&&!strcmp(path+n-4,".WBK");
 if(named)return a>=0&&usm_wbk_validate_replacement(a,b);
 if(a>=0)return usm_wbk_gate_pair(a,b);
 struct stat st;uint8_t x[6];if(fstat(b,&st)||st.st_size<0)return false;
 return st.st_size<6||(rd(b,0,x,6)&&memcmp(x,"WAVEBK",6)!=0);
}
