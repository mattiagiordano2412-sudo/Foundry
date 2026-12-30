#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include "update_store.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <errno.h>

/* Store is main-thread-owned. Rendering sees only immutable selected view until
   process termination. Explicit prestart rejection happens before any readers. */
static const USMUpdateView*active_view;
void usm_update_bind(const USMUpdateView*v){active_view=v;}
const USMUpdateView*usm_update_selected(void){return active_view;}
const uint8_t*usm_patch_module(size_t*length){if(length)*length=active_view?active_view->module.length:0;return active_view?active_view->module.text:NULL;}
const USMLayoutProfile*usm_patch_layout(void){return active_view&&active_view->layout_present?&active_view->layout:NULL;}
int32_t usm_patch_value(USMPatchSetting id,int32_t fallback){return active_view&&id>0&&id<=USM_PATCH_MAX&&(active_view->settings.mask&(1u<<id))?active_view->settings.value[id]:fallback;}
static bool path(const USMUpdateStore*s,const char*n,char*out){int l=snprintf(out,1100,"%s/%s",s->root,n);return l>0&&l<1100;}
/* 1 present (including invalid special file), 0 absent, -1 I/O error. */
static int exists(const USMUpdateStore*s,const char*n){char p[1100];struct stat st;if(!path(s,n,p))return -1;if(!lstat(p,&st))return 1;return errno==ENOENT?0:-1;}
static bool sync_root(const USMUpdateStore*s){int dir=open(s->root,O_RDONLY);if(dir<0)return false;int r=fsync(dir);int q=close(dir);return r==0&&q==0;}
static bool remove_file(const USMUpdateStore*s,const char*n){char p[1100];return path(s,n,p)&&(!unlink(p)||errno==ENOENT)&&sync_root(s);}
static bool mv(const USMUpdateStore*s,const char*a,const char*b){char p[1100],q[1100];return path(s,a,p)&&path(s,b,q)&&rename(p,q)==0&&sync_root(s);}
static bool save(const USMUpdateStore*s,const char*n,const uint8_t*p,size_t z){
 char t[1100],d[1100];if(!path(s,"tmp-XXXXXX",t)||!path(s,n,d))return false;
 int f=mkstemp(t);if(f<0)return false;size_t i=0;
 while(i<z){ssize_t k=write(f,p+i,z-i);if(k<=0){if(k<0&&errno==EINTR)continue;break;}i+=(size_t)k;}
 bool ok=i==z&&fsync(f)==0;if(close(f)!=0)ok=false;
 if(ok)ok=rename(t,d)==0&&sync_root(s);
 if(!ok)unlink(t);
 return ok;
}
/* Portable regular-file check, including Apple SDK variants without O_NOFOLLOW. */
static int open_regular(const char*p,struct stat*st){
 struct stat before,after;if(lstat(p,&before)||!S_ISREG(before.st_mode))return -1;
 int flags=O_RDONLY|O_NONBLOCK;
#if defined(O_NOFOLLOW) && !defined(USM_FORCE_PORTABLE_OPEN)
 flags|=O_NOFOLLOW;
#endif
 int f=open(p,flags);if(f<0)return -1;
 if(fstat(f,st)||lstat(p,&after)||!S_ISREG(st->st_mode)||!S_ISREG(after.st_mode)||before.st_dev!=st->st_dev||before.st_ino!=st->st_ino||after.st_dev!=st->st_dev||after.st_ino!=st->st_ino){close(f);return -1;}
 return f;
}
static bool fullread(int f,uint8_t*p,size_t z){size_t i=0;while(i<z){ssize_t k=read(f,p+i,z-i);if(k<=0){if(k<0&&errno==EINTR)continue;break;}i+=(size_t)k;}uint8_t extra;ssize_t tail;do{tail=read(f,&extra,1);}while(tail<0&&errno==EINTR);return i==z&&tail==0;}
static bool load(const USMUpdateStore*s,const char*n,uint32_t min,uint8_t**b,size_t*length,USMUpdateView*v){
 char p[1100];if(!path(s,n,p))return false;struct stat st;int f=open_regular(p,&st);if(f<0)return false;
 if(st.st_size<=0||st.st_size>USM_UPDATE_MAX_BYTES){close(f);return false;}size_t z=(size_t)st.st_size;uint8_t*x=malloc(z);if(!x){close(f);return false;}
 bool ok=fullread(f,x,z);close(f);if(!ok||!usm_update_parse(x,z,min,s->verify,s->key,v)){free(x);return false;}
 *b=x;if(length)*length=z;return true;
}
static uint32_t rdver(const uint8_t*b){return (uint32_t)b[0]|(uint32_t)b[1]<<8|(uint32_t)b[2]<<16|(uint32_t)b[3]<<24;}
/* version marker status: 0 missing,1 verified local four-byte version,2 legacy one-byte attempt,-1 malformed/error. */
static int marker(const USMUpdateStore*s,const char*n,uint32_t*v,bool legacy){
 int e=exists(s,n);if(e<=0)return e;char p[1100];if(!path(s,n,p))return -1;struct stat st;int f=open_regular(p,&st);if(f<0)return -1;
 uint8_t b[4];if(legacy&&st.st_size==1){bool ok=fullread(f,b,1);close(f);return ok&&b[0]==1?2:-1;}
 bool ok=st.st_size==4&&fullread(f,b,4);close(f);if(!ok)return -1;*v=rdver(b);return *v>s->baseline?1:-1;
}
static bool writever(const USMUpdateStore*s,const char*n,uint32_t v){uint8_t b[4]={v,v>>8,v>>16,v>>24};return save(s,n,b,4);}
/* Malformed watermark fails closed to new staging, never silently resets to baseline. */
static uint32_t high(const USMUpdateStore*s){uint32_t v=0;int r=marker(s,"high",&v,false);return r==1?v:r==0?s->baseline:UINT32_MAX;}
static bool water(const USMUpdateStore*s,uint32_t v){return v<=high(s)||writever(s,"high",v);}
static uint32_t active_version(const USMUpdateStore*s){uint8_t*b=NULL;USMUpdateView v={0};bool ok=load(s,"active",s->baseline,&b,NULL,&v);free(b);return ok?v.version:s->baseline;}
static const uint8_t base_marker[8]={'U','S','M','B','A','S','E','1'};
/* previous always means authenticated envelope older than failing version, or embedded base.
   Never restore arbitrary file data, never lower watermark. */
static bool restore_previous(const USMUpdateStore*s,uint32_t failed){
 uint8_t*b=NULL;size_t n=0;USMUpdateView v={0};bool ok=load(s,"previous",s->baseline,&b,&n,&v);
 if(ok&&v.version<failed)ok=save(s,"active",b,n);else ok=remove_file(s,"active");
 free(b);return ok;
}
/* Recovery markers are consumed only after associated file operations are durable.
   If a recovery was interrupted after restoring older active, active<failed => no second restore. */
static bool recover_rollback(const USMUpdateStore*s){
 uint32_t failed=0;int mark=marker(s,"rollback",&failed,false);if(mark==0)return true;
 uint32_t av=active_version(s);
 if(mark==1){if(!water(s,failed))return false;}
 else {failed=av;if(!water(s,failed))return false;}
 if(!remove_file(s,"pending"))return false;
 if(mark!=1){if(!remove_file(s,"active"))return false;}
 else if(av==failed&&av>s->baseline){if(!restore_previous(s,failed))return false;}
 /* If active is older, rollback already finished or candidate was never promoted.
    If active is newer, marker is stale; do not revert a newer verified version. */
 if(!remove_file(s,"attempt"))return false;
 return remove_file(s,"rollback");
}
static bool recover_attempt(const USMUpdateStore*s){
 uint32_t failed=0;int mark=marker(s,"attempt",&failed,true);if(mark==0)return true;
 uint32_t av=active_version(s);
 if(mark==1){if(!water(s,failed))return false;}
 else if(mark==2){/* Legacy marker: keep active, but burn any valid interrupted pending version. */
  uint8_t*p=NULL;USMUpdateView v={0};bool loaded=load(s,"pending",s->baseline,&p,NULL,&v);free(p);
  uint32_t seen=loaded&&v.version>av?v.version:av;if(!water(s,seen))return false;
 }else{/* corrupt attempt cannot establish promotion state: fallback base. */if(!water(s,av)||!remove_file(s,"active"))return false;}
 if(mark==1&&av==failed&&av>s->baseline){if(!restore_previous(s,failed))return false;}
 /* Legacy 1-byte marker keeps old behavior: discard only pending. */
 if(!remove_file(s,"pending"))return false;
 return remove_file(s,"attempt");
}
bool usm_update_store_open(USMUpdateStore*s,const char*root,uint32_t baseline,USMUpdateVerify verify,void*key){
 if(!s||!root||!verify||strlen(root)>=sizeof s->root)return false;
 memset(s,0,sizeof *s);strcpy(s->root,root);s->baseline=baseline;s->verify=verify;s->key=key;
 if(mkdir(root,0700)&&errno!=EEXIST)return false;
 struct stat st;if(lstat(root,&st)||!S_ISDIR(st.st_mode))return false;
 if(!recover_rollback(s)||!recover_attempt(s))return false;
 load(s,"active",baseline,&s->bytes,&s->bytes_length,&s->selected);
 uint32_t min=s->selected.version?s->selected.version:baseline,h=high(s);if(h>min)min=h;
 uint8_t*next=NULL;size_t n=0;USMUpdateView v;
 if(load(s,"pending",min,&next,&n,&v)){
  /* Marker precedes watermark. A crash between them still consumes this version on restart. */
  if(writever(s,"attempt",v.version)&&water(s,v.version)){free(s->bytes);s->bytes=next;s->bytes_length=n;s->selected=v;s->candidate=true;}
  else free(next);
 }else if(!remove_file(s,"pending")){free(s->bytes);s->bytes=NULL;s->bytes_length=0;memset(&s->selected,0,sizeof s->selected);return false;}
 return true;
}
bool usm_update_store_stage(USMUpdateStore*s,const uint8_t*p,size_t n){
 if(!s||s->candidate||exists(s,"rollback")!=0||exists(s,"attempt")!=0)return false;
 USMUpdateView v;uint32_t min=s->selected.version?s->selected.version:s->baseline,h=high(s);if(h>min)min=h;
 uint8_t*old=NULL;USMUpdateView prior;if(load(s,"pending",s->baseline,&old,NULL,&prior)){if(prior.version>min)min=prior.version;free(old);}
 if(!usm_update_parse(p,n,min,s->verify,s->key,&v))return false;
 return save(s,"pending",p,n);
}
int usm_update_store_check_stage(USMUpdateStore*s,const uint8_t*p,size_t n){
 if(!s||s->candidate||exists(s,"rollback")!=0||exists(s,"attempt")!=0)return 0;
 USMUpdateView v;if(!usm_update_parse(p,n,s->baseline,s->verify,s->key,&v))return 0;
 if(v.version<=s->selected.version)return 2;
 uint8_t*old=NULL;size_t oldn=0;USMUpdateView prior;if(load(s,"pending",s->baseline,&old,&oldn,&prior)){bool same=prior.version==v.version&&oldn==n&&!memcmp(old,p,n);free(old);if(same)return 1;}
 return usm_update_store_stage(s,p,n)?1:0;
}
bool usm_update_store_boot_good(USMUpdateStore*s){
 if(!s)return false;
 if(!s->candidate)return true;
 if(exists(s,"rollback")!=0)return false;
 uint32_t attempted=0;if(marker(s,"attempt",&attempted,false)!=1||attempted!=s->selected.version)return false;
 /* Pending on disk MUST still be byte-for-byte identical to bound authenticated candidate. */
 uint8_t*p=NULL;size_t n=0;USMUpdateView v;
 if(!load(s,"pending",s->baseline,&p,&n,&v))return false;
 bool same=n==s->bytes_length&&v.version==s->selected.version&&!memcmp(p,s->bytes,n);free(p);if(!same)return false;
 /* Save exact old authenticated active before rename; nonexistent/invalid => base sentinel. */
 uint8_t*old=NULL;size_t oldn=0;USMUpdateView prior={0};bool oldok=load(s,"active",s->baseline,&old,&oldn,&prior);
 if(oldok&&prior.version>=v.version){free(old);return false;}
 bool backup=oldok?save(s,"previous",old,oldn):save(s,"previous",base_marker,sizeof base_marker);free(old);if(!backup)return false;
 if(!mv(s,"pending","active"))return false;
 /* A crash with attempt still present and active==attempt forces prior restoration. */
 if(!remove_file(s,"attempt"))return false;
 s->candidate=false;return true;
}
bool usm_update_store_mark_rollback(USMUpdateStore*s){
 if(!s||!s->selected.version||s->selected.version<=s->baseline)return false;
 /* Only the marker is saved; live selection and all pointers remain untouched. */
 return water(s,s->selected.version)&&writever(s,"rollback",s->selected.version);
}
bool usm_update_store_reject_candidate(USMUpdateStore*s){
 if(!s||!s->candidate)return false;
 /* Before game start only, after candidate VM disposal; late failure must mark rollback instead. */
 uint8_t*previous=NULL;size_t n=0;USMUpdateView old={0};
 if(active_version(s)==s->selected.version)return false; /* promotion was attempted: use next-launch rollback */
 load(s,"active",s->baseline,&previous,&n,&old);
 if(!remove_file(s,"pending")||!remove_file(s,"attempt")){free(previous);return false;}
 bool bound=active_view==&s->selected;if(bound)active_view=NULL;
 free(s->bytes);s->bytes=previous;s->bytes_length=n;s->selected=old;s->candidate=false;
 if(bound)active_view=&s->selected;
 return true;
}
void usm_update_store_close(USMUpdateStore*s){if(!s)return;if(active_view==&s->selected)active_view=NULL;free(s->bytes);memset(s,0,sizeof *s);}
