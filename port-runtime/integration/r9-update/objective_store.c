#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include "objective_store.h"
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
static char root[1024];
static bool same(const struct stat*a,const struct stat*b){return a->st_dev==b->st_dev&&a->st_ino==b->st_ino;}
static bool dir_ok(const struct stat*s){return S_ISDIR(s->st_mode)&&s->st_uid==geteuid()&&(s->st_mode&0777)==0700;}
static bool file_ok(const struct stat*s){return S_ISREG(s->st_mode)&&s->st_uid==geteuid()&&s->st_nlink==1&&(s->st_mode&0777)==0600;}
static int root_open(void){struct stat a,b;if(!*root||lstat(root,&a)||!dir_ok(&a))return -1;int f=open(root,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);if(f<0||fstat(f,&b)||!dir_ok(&b)||!same(&a,&b)){if(f>=0)close(f);return -1;}return f;}
bool drp_install(const char*path){
 if(!path||path[0]!='/'||strlen(path)>=sizeof root||strcmp(strrchr(path,'/')+1,"USMObjectives"))return false;
 if(mkdir(path,0700)&&errno!=EEXIST)return false;
 strcpy(root,path);int f=root_open();if(f<0){*root=0;return false;}close(f);return true;
}
void drp_close(DRPersist*p){if(p&&p->dir>=0){close(p->dir);p->dir=-1;}}
static bool read_at(DRPersist*p,const DRRules*r,DRState*out){
 struct stat a,b;if(fstatat(p->dir,p->filename,&a,AT_SYMLINK_NOFOLLOW)){if(errno==ENOENT){*out=(DRState){0};return true;}return false;}
 if(!file_ok(&a)||(a.st_size!=16&&a.st_size!=DR_SAVE_BYTES))return false;
 int f=openat(p->dir,p->filename,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);if(f<0)return false;uint8_t bytes[DR_SAVE_BYTES];ssize_t n=read(f,bytes,sizeof bytes);
 bool ok=!fstat(f,&b)&&file_ok(&b)&&same(&a,&b)&&a.st_size==b.st_size&&n==a.st_size&&dr_restore(out,r,bytes,(size_t)n);close(f);
 return ok;
}
bool drp_open(DRPersist*p,const DRRules*r,const uint8_t digest[32],bool duo){
 if(!p||!r||!digest)return false;
 *p=(DRPersist){.dir=-1};p->dir=root_open();if(p->dir<0)return false;
 const char*hex="0123456789abcdef";for(unsigned i=0;i<32;i++){p->filename[i*2]=hex[digest[i]>>4];p->filename[i*2+1]=hex[digest[i]&15];}
 strcpy(p->filename+64,duo?".duo":".solo");if(!read_at(p,r,&p->old)){drp_close(p);return false;}return true;
}
bool drp_commit(DRPersist*p,const DRRules*r,DRState*s){
 if(!p||p->dir<0||!s||!r||s->active||!s->complete||p->old.session==UINT32_MAX||s->score<p->old.score||s->score>1000000||s->revision!=r->revision||s->objective!=r->objective)return false;
 uint32_t expected=p->old.score>1000000u-r->reward?1000000u:p->old.score+r->reward;if(s->score!=expected)return false;
 DRState current={0};if(!read_at(p,r,&current)||current.session!=p->old.session||current.score!=p->old.score)return false;
 DRState finish=*s;finish.session=p->old.session+1;uint8_t b[DR_SAVE_BYTES];if(!dr_save(&finish,b))return false;
 /* Exclusive app-private scratch inode. Atomic rename and directory fsync;
    rollback selects previous digest filename, preserving its old score. */
 char tmp[80];int fd=-1;
 for(unsigned i=0;i<100&&fd<0;i++){
  snprintf(tmp,sizeof tmp,".objective-%ld-%u",(long)getpid(),i);
  fd=openat(p->dir,tmp,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);
  if(fd<0&&errno!=EEXIST)return false;
 }
 if(fd<0)return false;
 size_t at=0;bool ok=true;while(at<sizeof b){ssize_t n=write(fd,b+at,sizeof b-at);if(n<0&&errno==EINTR)continue;if(n<=0){ok=false;break;}at+=(size_t)n;}
 if(ok)ok=fsync(fd)==0;if(close(fd))ok=false;if(ok)ok=renameat(p->dir,tmp,p->dir,p->filename)==0&&fsync(p->dir)==0;
 if(!ok){unlinkat(p->dir,tmp,0);return false;}
 p->old=finish;return true;
}
