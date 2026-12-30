#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>
#include <errno.h>
#define USM_MOVIE_MAX_BYTES (256u*1024u*1024u)
#define USM_MOVIE_MAX_FRAMES 120000u
#define USM_MOVIE_MAX_PACKET (16u*1024u*1024u)
static const char*const usm_movie_stems[]={"ATVI spin logo 640 none","beenox_short","S08_ClTr_IGC2","S01_FaPr_IGC1","S13_FnBt_IGC1","S13_FnBt_IGC2","V08_ElFn_IGC1","Treyarch_USM_logo","mlogonosound","V09_IGC1_03and4","V08_ElFn_IGC3"};
/* Canonical archive paths only, no caller pathname accepted as substitute. */
static inline unsigned usm_movie_kind(const uint8_t*p,size_t n){
 const char*root="Data/movies/pc/";size_t rn=strlen(root);if(n<rn+5||memcmp(p,root,rn))return 0;
 for(unsigned i=0;i<sizeof usm_movie_stems/sizeof usm_movie_stems[0];i++){size_t z=strlen(usm_movie_stems[i]);if(n!=rn+z+4||memcmp(p+rn,usm_movie_stems[i],z))continue;
 if(!memcmp(p+rn+z,".dat",4))return 1;
 if(!memcmp(p+rn+z,".mp4",4))return 2;}return 0;
}
static inline uint32_t usm_movie_le(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static inline uint32_t usm_movie_be(const uint8_t*p){return (uint32_t)p[3]|(uint32_t)p[2]<<8|(uint32_t)p[1]<<16|(uint32_t)p[0]<<24;}
static inline bool usm_movie_read(int fd,uint64_t at,void*p,size_t n){if(at>USM_MOVIE_MAX_BYTES||n>USM_MOVIE_MAX_BYTES-at)return false;size_t got=0;while(got<n){ssize_t z=pread(fd,(uint8_t*)p+got,n-got,(off_t)(at+got));if(z<0&&errno==EINTR)continue;if(z<=0)return false;got+=z;}return true;}
typedef struct {uint32_t w,h,frames,fps_num,fps_den,tracks,arate,aflags;} USMBinkShape;
static inline bool usm_bink_validate(int fd,USMBinkShape*out){
 uint8_t h[44];struct stat st;if(fstat(fd,&st)||!S_ISREG(st.st_mode)||st.st_size<44||st.st_size>USM_MOVIE_MAX_BYTES||!usm_movie_read(fd,0,h,sizeof h))return false;
 if(memcmp(h,"BIK",3)||!strchr("bdfghik",h[3])||(uint64_t)usm_movie_le(h+4)+8!=(uint64_t)st.st_size)return false;
 uint32_t frames=usm_movie_le(h+8),max=usm_movie_le(h+12),w=usm_movie_le(h+20),height=usm_movie_le(h+24),fn=usm_movie_le(h+28),fdn=usm_movie_le(h+32),tracks=usm_movie_le(h+40);
 if(!frames||frames>USM_MOVIE_MAX_FRAMES||!max||max>USM_MOVIE_MAX_PACKET||!w||!height||w>4096||height>4096||!fn||!fdn||(uint64_t)fn>120ull*fdn||tracks>8)return false;
 uint64_t table=44u+(h[3]=='k'?4u:0u)+12ull*tracks,indexend=table+4ull*frames;
 if(indexend>=(uint64_t)st.st_size)return false;
 uint8_t r[4];uint32_t rate=0,flags=0;
 if(tracks){if(!usm_movie_read(fd,44u+(h[3]=='k'?4u:0u)+4u*tracks,r,4))return false;rate=r[0]|(uint32_t)r[1]<<8;flags=r[2]|(uint32_t)r[3]<<8;if(rate<8000||rate>65535)return false;}
 uint32_t last=0;
 for(uint32_t i=0;i<=frames;i++){
  uint32_t now;if(i==frames)now=(uint32_t)st.st_size;else{if(!usm_movie_read(fd,table+4ull*i,r,4))return false;now=usm_movie_le(r)&~1u;}
  if(now<indexend||now>(uint32_t)st.st_size||(i&&(now<=last||now-last>max)))return false;
  last=now;
 }
 if(out)*out=(USMBinkShape){w,height,frames,fn,fdn,tracks,rate,flags};
 return true;
}
typedef struct {uint64_t start,end;uint32_t type;} USMMovieBox;
#define USM_BOX(a,b,c,d) ((uint32_t)(a)<<24|(uint32_t)(b)<<16|(uint32_t)(c)<<8|(uint32_t)(d))
static inline bool usm_mp4_box(int fd,uint64_t *a,uint64_t end,USMMovieBox*out){
 uint8_t b[16];if(*a>end||end-*a<8||!usm_movie_read(fd,*a,b,8))return false;
 uint64_t z=usm_movie_be(b),head=8;if(z==1){if(end-*a<16||!usm_movie_read(fd,*a+8,b+8,8))return false;z=(uint64_t)usm_movie_be(b+8)<<32|usm_movie_be(b+12);head=16;}
 if(z<head||z>end-*a)return false;
 *out=(USMMovieBox){*a+head,*a+z,usm_movie_be(b+4)};*a+=z;return true;
}
static inline bool usm_mp4_child(int fd,USMMovieBox parent,uint32_t kind,USMMovieBox*out){
 bool found=false;unsigned boxes=0;uint64_t a=parent.start;while(a<parent.end){USMMovieBox child;if(++boxes>4096||!usm_mp4_box(fd,&a,parent.end,&child))return false;if(child.type==kind){if(found)return false;found=true;*out=child;}}return found;
}
/* Nonfragmented MP4 with exactly one local data reference per track.
 * Reject alternate sample refs/URL/URN imports; media decoder remains final
 * codec/dimensions/timing validation. No external URL can be used to load data. */
static inline bool usm_mp4_track(int fd,USMMovieBox track){
 USMMovieBox mdia,minf,dinf,dref,stbl,stsd,entry,url;
 if(!usm_mp4_child(fd,track,USM_BOX('m','d','i','a'),&mdia)||!usm_mp4_child(fd,mdia,USM_BOX('m','i','n','f'),&minf)||
 !usm_mp4_child(fd,minf,USM_BOX('d','i','n','f'),&dinf)||!usm_mp4_child(fd,dinf,USM_BOX('d','r','e','f'),&dref)||
 !usm_mp4_child(fd,minf,USM_BOX('s','t','b','l'),&stbl)||!usm_mp4_child(fd,stbl,USM_BOX('s','t','s','d'),&stsd))return false;
 uint8_t b[8];if(dref.end-dref.start<8||!usm_movie_read(fd,dref.start,b,8)||usm_movie_be(b)||usm_movie_be(b+4)!=1)return false;
 uint64_t a=dref.start+8;if(!usm_mp4_box(fd,&a,dref.end,&url)||a!=dref.end||url.type!=USM_BOX('u','r','l',' ')||url.end-url.start!=4||!usm_movie_read(fd,url.start,b,4)||usm_movie_be(b)!=1)return false;
 if(stsd.end-stsd.start<8||!usm_movie_read(fd,stsd.start,b,8)||usm_movie_be(b)||usm_movie_be(b+4)!=1)return false;
 a=stsd.start+8;if(!usm_mp4_box(fd,&a,stsd.end,&entry)||a!=stsd.end||entry.end-entry.start<8||!usm_movie_read(fd,entry.start,b,8)||b[6]||b[7]!=1)return false;
 uint32_t k=entry.type;return k==USM_BOX('h','v','c','1')||k==USM_BOX('h','e','v','1')||k==USM_BOX('a','v','c','1')||k==USM_BOX('a','l','a','c')||k==USM_BOX('m','p','4','a')||k==USM_BOX('l','p','c','m');
}
static inline bool usm_mp4_validate(int fd){
 struct stat st;if(fstat(fd,&st)||!S_ISREG(st.st_mode)||st.st_size<32||st.st_size>USM_MOVIE_MAX_BYTES)return false;
 uint64_t a=0;unsigned ftyp=0,mdat=0,moov=0,tracks=0,boxes=0;USMMovieBox box,m={0};
 while(a<(uint64_t)st.st_size){if(++boxes>128||!usm_mp4_box(fd,&a,st.st_size,&box))return false;
  switch(box.type){case USM_BOX('f','t','y','p'):if(++ftyp!=1||box.end-box.start<8||box.start!=8)return false;break;
  case USM_BOX('m','d','a','t'):if(++mdat!=1||box.end==box.start)return false;break;
  case USM_BOX('m','o','o','v'):if(++moov!=1||box.end-box.start>16u*1024u*1024u)return false;m=box;break;
  case USM_BOX('f','r','e','e'):case USM_BOX('s','k','i','p'):case USM_BOX('w','i','d','e'):break;default:return false;}
 }
 if(ftyp!=1||mdat!=1||moov!=1)return false;
 a=m.start;boxes=0;
 while(a<m.end){if(++boxes>128||!usm_mp4_box(fd,&a,m.end,&box))return false;if(box.type==USM_BOX('t','r','a','k')){if(++tracks>2||!usm_mp4_track(fd,box))return false;}else if(box.type==USM_BOX('m','v','e','x'))return false;}
 return tracks>=1;
}
static inline bool usm_movie_media_pair(int base,int output,unsigned kind){
 if(kind==1){USMBinkShape a,b;return usm_bink_validate(base,&a)&&usm_bink_validate(output,&b)&&!memcmp(&a,&b,sizeof a);}
 return kind==2&&usm_mp4_validate(base)&&usm_mp4_validate(output);
}
