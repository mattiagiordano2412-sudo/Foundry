#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1 /* O_NOFOLLOW is a Darwin extension under POSIX mode. */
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
static const USMUpdateView*active_view;
void usm_update_bind(const USMUpdateView*v){active_view=v;}
const USMUpdateView*usm_update_selected(void){return active_view;}
static bool path(const USMUpdateStore*s,const char*n,char*out){int l=snprintf(out,1100,"%s/%s",s->root,n);return l>0&&l<1100;}
static bool present(const USMUpdateStore*s,const char*n){char p[1100];return path(s,n,p)&&access(p,F_OK)==0;}
static void drop(const USMUpdateStore*s,const char*n){char p[1100];if(path(s,n,p))unlink(p);}
static bool mv(const USMUpdateStore*s,const char*a,const char*b){char p[1100],q[1100];return path(s,a,p)&&path(s,b,q)&&rename(p,q)==0;}
static bool save(const USMUpdateStore*s,const char*n,const uint8_t*p,size_t z){char t[1100],d[1100];if(!path(s,"tmp-XXXXXX",t)||!path(s,n,d))return false;int f=mkstemp(t);if(f<0)return false;size_t i=0;while(i<z){ssize_t k=write(f,p+i,z-i);if(k<=0){if(k<0&&errno==EINTR)continue;break;}i+=(size_t)k;}bool ok=i==z&&fsync(f)==0; if(close(f)!=0)ok=false;if(ok)ok=rename(t,d)==0;if(!ok)unlink(t);return ok;}
/* Some iOS SDK configurations do not expose O_NOFOLLOW. In either case,
   reject symlinks before opening and confirm the same regular inode after
   opening; O_NONBLOCK prevents waiting on a raced special file. A signed
   bundle is verified independently before it can become active. */
static int open_regular(const char*p,struct stat*st){
 struct stat before,after;
 if(lstat(p,&before)||!S_ISREG(before.st_mode))return -1;
 int flags=O_RDONLY|O_NONBLOCK;
#if defined(O_NOFOLLOW) && !defined(USM_FORCE_PORTABLE_OPEN)
 flags|=O_NOFOLLOW;
#endif
 int f=open(p,flags);if(f<0)return -1;
 if(fstat(f,st)||lstat(p,&after)||!S_ISREG(st->st_mode)||!S_ISREG(after.st_mode)||
    before.st_dev!=st->st_dev||before.st_ino!=st->st_ino||after.st_dev!=st->st_dev||after.st_ino!=st->st_ino){close(f);return -1;}
 return f;
}
static bool load(const USMUpdateStore*s,const char*n,uint32_t min,uint8_t**b,USMUpdateView*v){char p[1100];if(!path(s,n,p))return false;struct stat st;int f=open_regular(p,&st);if(f<0)return false;if(st.st_size<=0||st.st_size>USM_UPDATE_MAX_BYTES){close(f);return false;}size_t z=(size_t)st.st_size,i=0;uint8_t*x=malloc(z);if(!x){close(f);return false;}while(i<z){ssize_t k=read(f,x+i,z-i);if(k<=0){if(k<0&&errno==EINTR)continue;break;}i+=(size_t)k;}close(f);if(i!=z||!usm_update_parse(x,z,min,s->verify,s->key,v)){free(x);return false;}*b=x;return true;}
bool usm_update_store_open(USMUpdateStore*s,const char*root,uint32_t baseline,USMUpdateVerify verify,void*key){if(!s||!root||!verify||strlen(root)>=sizeof s->root)return false;memset(s,0,sizeof *s);strcpy(s->root,root);s->baseline=baseline;s->verify=verify;s->key=key;if(mkdir(root,0700)&&errno!=EEXIST)return false;struct stat st;if(lstat(root,&st)||!S_ISDIR(st.st_mode))return false;
 /* An interrupted previous attempt leaves a marker; never retry that candidate automatically. */
 if(present(s,"attempt")){drop(s,"pending");drop(s,"attempt");}
 load(s,"active",baseline,&s->bytes,&s->selected);uint32_t min=s->selected.version?s->selected.version:baseline;uint8_t*next=NULL;USMUpdateView v;
 if(load(s,"pending",min,&next,&v)){static const uint8_t marker=1;if(save(s,"attempt",&marker,1)){free(s->bytes);s->bytes=next;s->selected=v;s->candidate=true;}else free(next);}else drop(s,"pending");return true;}
bool usm_update_store_stage(USMUpdateStore*s,const uint8_t*p,size_t n){if(!s||s->candidate)return false;USMUpdateView v;uint32_t min=s->selected.version?s->selected.version:s->baseline;if(!usm_update_parse(p,n,min,s->verify,s->key,&v))return false;return save(s,"pending",p,n);}
bool usm_update_store_boot_good(USMUpdateStore*s){if(!s)return false;if(!s->candidate)return true;if(!mv(s,"pending","active"))return false;drop(s,"attempt");s->candidate=false;return true;}
void usm_update_store_close(USMUpdateStore*s){if(!s)return;if(active_view==&s->selected)active_view=NULL;free(s->bytes);memset(s,0,sizeof *s);}
