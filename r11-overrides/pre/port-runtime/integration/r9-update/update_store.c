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
#include <sys/mman.h>
#if defined(__APPLE__)
#include <sys/mount.h>
#else
#include <sys/statvfs.h>
#endif
#include <dirent.h>
#include <errno.h>

/* Store is main-thread-owned. Rendering sees only immutable selected view until
   process termination. Explicit prestart rejection happens before any readers. */
static const USMUpdateView*active_view;
void usm_update_bind(const USMUpdateView*v){active_view=v;}
const USMUpdateView*usm_update_selected(void){return active_view;}
const uint8_t*usm_patch_module(size_t*length){if(length)*length=active_view?active_view->module.length:0;return active_view?active_view->module.text:NULL;}
const USMLayoutProfile*usm_patch_layout(void){return active_view&&active_view->layout_present?&active_view->layout:NULL;}
const USMControlPolicy*usm_patch_control_policy(void){return active_view&&active_view->control_present?&active_view->control:NULL;}
const USMTitleTheme*usm_patch_title_theme(void){return active_view&&active_view->title_theme_present?&active_view->title_theme:NULL;}
int32_t usm_patch_value(USMPatchSetting id,int32_t fallback){return active_view&&id>0&&id<=USM_PATCH_MAX&&(active_view->settings.mask&(1u<<id))?active_view->settings.value[id]:fallback;}
unsigned usm_patch_swing_steer_percent(void){
#if USM_SWING_STEER_PATCH_ENABLE
 unsigned v=active_view?active_view->swing_steer_percent:0;return v>=100&&v<=115?v:100;
#else
 return 100;
#endif
}
static bool path(const USMUpdateStore*s,const char*n,char*out){int l=snprintf(out,1100,"%s/%s",s->root,n);return l>0&&l<1100;}
/* 1 present (including invalid special file), 0 absent, -1 I/O error. */
static int exists(const USMUpdateStore*s,const char*n){char p[1100];struct stat st;if(!path(s,n,p))return -1;if(!lstat(p,&st))return 1;return errno==ENOENT?0:-1;}
static bool sync_root(const USMUpdateStore*s){int dir=open(s->root,O_RDONLY);if(dir<0)return false;int r=fsync(dir);int q=close(dir);return r==0&&q==0;}
static bool remove_file(const USMUpdateStore*s,const char*n){char p[1100];return path(s,n,p)&&(!unlink(p)||errno==ENOENT)&&sync_root(s);}
static bool mv(const USMUpdateStore*s,const char*a,const char*b){char p[1100],q[1100];return path(s,a,p)&&path(s,b,q)&&rename(p,q)==0&&sync_root(s);}
#define USM_STORE_DISK_RESERVE (64ull*1024ull*1024ull)
static bool disk_budget(const USMUpdateStore*s,uint64_t bytes){
 uint64_t blocks,unit;
#if defined(__APPLE__)
 struct statfs f;if(statfs(s->root,&f))return false;blocks=f.f_bavail;unit=f.f_bsize;
#else
 struct statvfs f;if(statvfs(s->root,&f))return false;blocks=f.f_bavail;unit=f.f_frsize?f.f_frsize:f.f_bsize;
#endif
 if(!unit)return false;
 uint64_t avail=blocks>UINT64_MAX/unit?UINT64_MAX:blocks*unit;
 return bytes<=UINT64_MAX-USM_STORE_DISK_RESERVE&&avail>=bytes+USM_STORE_DISK_RESERVE;
}
static bool owner_regular(const struct stat*s){return S_ISREG(s->st_mode)&&s->st_nlink==1&&s->st_uid==geteuid()&&((s->st_mode&0777)==0400||(s->st_mode&0777)==0600);}
static bool same_stat(const struct stat*a,const struct stat*b){
 if(a->st_dev!=b->st_dev||a->st_ino!=b->st_ino||a->st_size!=b->st_size||a->st_nlink!=b->st_nlink||a->st_mode!=b->st_mode||a->st_uid!=b->st_uid)return false;
#if defined(__APPLE__)
 return a->st_mtimespec.tv_sec==b->st_mtimespec.tv_sec&&a->st_mtimespec.tv_nsec==b->st_mtimespec.tv_nsec&&a->st_ctimespec.tv_sec==b->st_ctimespec.tv_sec&&a->st_ctimespec.tv_nsec==b->st_ctimespec.tv_nsec;
#else
 return a->st_mtim.tv_sec==b->st_mtim.tv_sec&&a->st_mtim.tv_nsec==b->st_mtim.tv_nsec&&a->st_ctim.tv_sec==b->st_ctim.tv_sec&&a->st_ctim.tv_nsec==b->st_ctim.tv_nsec;
#endif
}
static bool save(const USMUpdateStore*s,const char*n,const uint8_t*p,size_t z){
 if(z>=1024*1024&&!disk_budget(s,z))return false;
 char t[1100],d[1100];if(!path(s,"tmp-XXXXXX",t)||!path(s,n,d))return false;
 int f=mkstemp(t);if(f<0)return false;size_t i=0;
 while(i<z){size_t want=z-i;if(want>65536)want=65536;ssize_t k=write(f,p+i,want);if(k<=0){if(k<0&&errno==EINTR)continue;break;}i+=(size_t)k;}
 bool ok=i==z&&fchmod(f,0400)==0&&fsync(f)==0;if(close(f)!=0)ok=false;
 if(ok)ok=rename(t,d)==0&&sync_root(s);
 if(!ok)unlink(t);
 return ok;
}
/* Portable regular-file check, including Apple SDK variants without O_NOFOLLOW. */
static int open_regular(const char*p,struct stat*st){
 struct stat before,after;if(lstat(p,&before)||!owner_regular(&before))return -1;
 int flags=O_RDONLY|O_NONBLOCK;
#if defined(O_NOFOLLOW) && !defined(USM_FORCE_PORTABLE_OPEN)
 flags|=O_NOFOLLOW;
#endif
 int f=open(p,flags);if(f<0)return -1;
 if(fstat(f,st)||lstat(p,&after)||!owner_regular(st)||!owner_regular(&after)||!same_stat(&before,st)||!same_stat(&after,st)){close(f);return -1;}
 return f;
}
/* Only clean our own exact generated temporary names on startup; never follow links or
   remove unknown entries. This dedicated root is app-private, not a save directory. */
static void clean_incoming(const USMUpdateStore*s){
 DIR*d=opendir(s->root);if(!d)return;struct dirent*e;
 while((e=readdir(d))){const char*n=e->d_name;unsigned prefix=!strncmp(n,"incoming-",9)?9:!strncmp(n,"tmp-",4)?4:0;
  if(!prefix||strlen(n)!=prefix+6)continue;
  bool valid=true;for(unsigned i=prefix;i<prefix+6;i++){unsigned c=(unsigned char)n[i];if(!((c>='0'&&c<='9')||(c>='A'&&c<='Z')||(c>='a'&&c<='z'))){valid=false;break;}}
  if(!valid)continue;
  char p[1100];struct stat st,after;if(!path(s,n,p))continue;int f=open_regular(p,&st);if(f<0)continue;close(f);
  if(!lstat(p,&after)&&same_stat(&st,&after))(void)unlink(p);
 }
 closedir(d);(void)sync_root(s);
}
static bool fullread(int f,uint8_t*p,size_t z){size_t i=0;while(i<z){ssize_t k=read(f,p+i,z-i);if(k<=0){if(k<0&&errno==EINTR)continue;break;}i+=(size_t)k;}uint8_t extra;ssize_t tail;do{tail=read(f,&extra,1);}while(tail<0&&errno==EINTR);return i==z&&tail==0;}
static void unmap(uint8_t*p,size_t n){if(p&&n)munmap(p,n);}
/* Files are never truncated or written in-place by the store. A unique owner-only inode
   stays mapped after close/unlink/rename. Imported external fds are copied privately first. */
static bool load_path(const USMUpdateStore*s,const char*p,uint32_t min,uint8_t**b,size_t*length,USMUpdateView*v){
 struct stat st,after,byname;int f=open_regular(p,&st);if(f<0)return false;
 if(st.st_size<=0||(uint64_t)st.st_size>USM_UPDATE_MAX_BYTES){close(f);return false;}size_t z=(size_t)st.st_size;
 uint8_t*x=mmap(NULL,z,PROT_READ,MAP_PRIVATE,f,0);if(x==MAP_FAILED){close(f);return false;}
 bool ok=usm_update_parse(x,z,min,s->verify,s->key,v)&&!fstat(f,&after)&&!lstat(p,&byname)&&owner_regular(&after)&&same_stat(&st,&after)&&same_stat(&st,&byname);close(f);
 if(!ok){unmap(x,z);memset(v,0,sizeof *v);return false;}
 *b=x;*length=z;return true;
}
static bool load(const USMUpdateStore*s,const char*n,uint32_t min,uint8_t**b,size_t*length,USMUpdateView*v){char p[1100];return path(s,n,p)&&load_path(s,p,min,b,length,v);}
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
static uint32_t active_version(const USMUpdateStore*s){uint8_t*b=NULL;size_t n=0;USMUpdateView v={0};bool ok=load(s,"active",s->baseline,&b,&n,&v);unmap(b,n);return ok?v.version:s->baseline;}
static const uint8_t base_marker[8]={'U','S','M','B','A','S','E','1'};
/* previous always means authenticated envelope older than failing version, or embedded base.
   Never restore arbitrary file data, never lower watermark. */
static bool restore_previous(const USMUpdateStore*s,uint32_t failed){
 uint8_t*b=NULL;size_t n=0;USMUpdateView v={0};bool ok=load(s,"previous",s->baseline,&b,&n,&v);
 if(ok&&v.version<failed)ok=save(s,"active",b,n);else ok=remove_file(s,"active");
 unmap(b,n);return ok;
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
  uint8_t*p=NULL;size_t n=0;USMUpdateView v={0};bool loaded=load(s,"pending",s->baseline,&p,&n,&v);unmap(p,n);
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
 struct stat st;if(lstat(root,&st)||!S_ISDIR(st.st_mode)||st.st_uid!=geteuid()||(st.st_mode&0777)!=0700)return false;
 clean_incoming(s);
 if(!recover_rollback(s)||!recover_attempt(s))return false;
 load(s,"active",baseline,&s->bytes,&s->bytes_length,&s->selected);
 uint32_t min=s->selected.version?s->selected.version:baseline,h=high(s);if(h>min)min=h;
 uint8_t*next=NULL;size_t n=0;USMUpdateView v;
 if(load(s,"pending",min,&next,&n,&v)){
  /* Marker precedes watermark. A crash between them still consumes this version on restart. */
  if(writever(s,"attempt",v.version)&&water(s,v.version)){unmap(s->bytes,s->bytes_length);s->bytes=next;s->bytes_length=n;s->selected=v;s->candidate=true;}
  else unmap(next,n);
 }else if(!remove_file(s,"pending")){unmap(s->bytes,s->bytes_length);s->bytes=NULL;s->bytes_length=0;memset(&s->selected,0,sizeof s->selected);return false;}
 return true;
}
/* Stage snapshots untrusted input into a fresh sealed inode before verifying it.
   No caller-controlled source pathname is trusted or mapped. */
static int stage_temp(USMUpdateStore*s,const char*tmp,bool strict){
 uint8_t*b=NULL;size_t n=0;USMUpdateView v;
 if(!load_path(s,tmp,s->baseline,&b,&n,&v))return 0;
 int result=0;
 if(v.version<=s->selected.version)result=strict?0:2;
 else {
  uint32_t min=s->selected.version?s->selected.version:s->baseline,h=high(s);if(h>min)min=h;
  uint8_t*old=NULL;size_t oldn=0;USMUpdateView prior;
  if(load(s,"pending",s->baseline,&old,&oldn,&prior)){
   if(prior.version>min)min=prior.version;
   if(!strict&&prior.version==v.version&&oldn==n&&!memcmp(old,b,n))result=1;
   unmap(old,oldn);
  }
  if(!result&&v.version>min&&(!(v.shards.version||v.content.count||v.scripts.count)||(s->preflight&&s->preflight(&v,s->preflight_ctx)))){char dst[1100];if(path(s,"pending",dst)&&rename(tmp,dst)==0){
    if(sync_root(s))result=1;
    else { /* Do not leave an uncertain stage visible after failed durability check. */
     if(unlink(dst)&&errno!=ENOENT){(void)water(s,v.version);(void)writever(s,"attempt",v.version);}
     (void)sync_root(s);
    }
   }}
 }
 unmap(b,n);return result;
}
static bool stage_allowed(USMUpdateStore*s){return s&&!s->candidate&&exists(s,"rollback")==0&&exists(s,"attempt")==0;}
static int stage_snapshot(USMUpdateStore*s,const uint8_t*p,size_t n,int source_fd,uint64_t expected,bool strict){
 if(!stage_allowed(s))return 0;
 struct stat source_before,source_after;
 if(source_fd>=0){if(fstat(source_fd,&source_before)||!S_ISREG(source_before.st_mode)||source_before.st_size<=0||(uint64_t)source_before.st_size!=expected||expected>USM_UPDATE_MAX_BYTES)return 0;n=(size_t)expected;}
 else if(!p||!n||n>USM_UPDATE_MAX_BYTES||n>64u*1024u*1024u)return 0; /* Large packs must enter through fd staging. */
 if(!disk_budget(s,n))return 0;
 char tmp[1100];if(!path(s,"incoming-XXXXXX",tmp))return 0;int out=mkstemp(tmp);if(out<0)return 0;
 uint8_t buffer[65536];size_t pos=0;bool ok=true;
 while(pos<n){size_t chunk=n-pos;if(chunk>sizeof buffer)chunk=sizeof buffer;const uint8_t*src=p?p+pos:buffer;
  if(source_fd>=0){size_t got=0;while(got<chunk){ssize_t k=pread(source_fd,buffer+got,chunk-got,(off_t)(pos+got));if(k<=0){if(k<0&&errno==EINTR)continue;ok=false;break;}got+=(size_t)k;}if(!ok)break;}
  size_t done=0;while(done<chunk){ssize_t k=write(out,src+done,chunk-done);if(k<=0){if(k<0&&errno==EINTR)continue;ok=false;break;}done+=(size_t)k;}if(!ok)break;pos+=chunk;
 }
 if(source_fd>=0){uint8_t extra;ssize_t tail;do{tail=pread(source_fd,&extra,1,(off_t)n);}while(tail<0&&errno==EINTR);if(tail!=0||fstat(source_fd,&source_after)||!same_stat(&source_before,&source_after))ok=false;}
 if(pos!=n)ok=false;
 if(ok)ok=fchmod(out,0400)==0&&fsync(out)==0;
 if(close(out)!=0)ok=false;
 int result=ok?stage_temp(s,tmp,strict):0;
 unlink(tmp);return result;
}
void usm_update_store_set_preflight(USMUpdateStore*s,USMUpdatePreflight f,void*ctx){if(s){s->preflight=f;s->preflight_ctx=ctx;}}
bool usm_update_store_stage(USMUpdateStore*s,const uint8_t*p,size_t n){return stage_snapshot(s,p,n,-1,0,true)==1;}
int usm_update_store_check_stage(USMUpdateStore*s,const uint8_t*p,size_t n){return stage_snapshot(s,p,n,-1,0,false);}
int usm_update_store_check_stage_fd(USMUpdateStore*s,int fd,uint64_t expected_length){return fd<0?0:stage_snapshot(s,NULL,0,fd,expected_length,false);}
bool usm_update_store_boot_good(USMUpdateStore*s){
 if(!s)return false;
 if(!s->candidate)return true;
 if(exists(s,"rollback")!=0)return false;
 uint32_t attempted=0;if(marker(s,"attempt",&attempted,false)!=1||attempted!=s->selected.version)return false;
 /* Pending on disk MUST still be byte-for-byte identical to bound authenticated candidate. */
 uint8_t*p=NULL;size_t n=0;USMUpdateView v;
 if(!load(s,"pending",s->baseline,&p,&n,&v))return false;
 bool same=n==s->bytes_length&&v.version==s->selected.version&&!memcmp(p,s->bytes,n);unmap(p,n);if(!same)return false;
 /* Save exact old authenticated active before rename; nonexistent/invalid => base sentinel. */
 uint8_t*old=NULL;size_t oldn=0;USMUpdateView prior={0};bool oldok=load(s,"active",s->baseline,&old,&oldn,&prior);
 if(oldok&&prior.version>=v.version){unmap(old,oldn);return false;}
 bool backup=oldok?save(s,"previous",old,oldn):save(s,"previous",base_marker,sizeof base_marker);unmap(old,oldn);if(!backup)return false;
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
 if(!remove_file(s,"pending")||!remove_file(s,"attempt")){unmap(previous,n);return false;}
 bool bound=active_view==&s->selected;if(bound)active_view=NULL;
 unmap(s->bytes,s->bytes_length);s->bytes=previous;s->bytes_length=n;s->selected=old;s->candidate=false;
 if(bound)active_view=&s->selected;
 return true;
}
void usm_update_store_close(USMUpdateStore*s){if(!s)return;if(active_view==&s->selected)active_view=NULL;unmap(s->bytes,s->bytes_length);memset(s,0,sizeof *s);}

const USMUIDesign*usm_patch_ui_design(void){return active_view&&active_view->ui_design_present?&active_view->ui_design:NULL;}

const USMGraph*usm_patch_ui_graph(void){return active_view&&active_view->graph_present?&active_view->graph:NULL;}
