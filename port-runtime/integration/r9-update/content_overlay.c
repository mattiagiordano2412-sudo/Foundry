#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include "content_overlay.h"
#include "wbk_validate.h"
#include "movie_media.h"
#include <string.h>
#include <strings.h>
#include <stdint.h>
#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <dirent.h>
#include <stdatomic.h>
#if defined(__APPLE__)
#include <sys/mount.h>
#else
#include <sys/statvfs.h>
#endif
/* Small portable SHA-256, streaming base files; signed envelope verification remains platform-owned. */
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
static bool base_hash(int fd,uint8_t out[32]){SHA s=sha_start();uint8_t b[16384];ssize_t n;while((n=read(fd,b,sizeof b))!=0){if(n<0){if(errno==EINTR)continue;return false;}if(s.n+(uint64_t)n>USM_CONTENT_BASE_MAX)return false;push(&s,b,n);}sha_finish(&s,out);return true;}
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static bool prefix(const uint8_t*p,size_t n,const char*s){size_t z=strlen(s);return n>=z&&!memcmp(p,s,z);}
static bool suffix(const uint8_t*p,size_t n,const char*s){size_t z=strlen(s);return n>=z&&!memcmp(p+n-z,s,z);}
static bool path_ok(const uint8_t*p,size_t n){
 if(!n||n>USM_CONTENT_PATH_MAX||!prefix(p,n,"Data/"))return false;
 /* Exact game assets only. Preserve casing; no saves, executable mods, generic script or movie paths. */
 bool kind=(prefix(p,n,"Data/packs/pc/")&&suffix(p,n,".PCPACK"))||
 (prefix(p,n,"Data/packs/")&&(suffix(p,n,".dat")||suffix(p,n,".PAK")))||
 (prefix(p,n,"Data/Sound/pc/")&&suffix(p,n,".WBK"));
 if(usm_movie_kind(p,n))return true;
 if(!kind)return false;
 size_t begin=0;
 for(size_t i=0;i<=n;i++){if(i==n||p[i]=='/'){if(i==begin||p[begin]=='.'||p[i-1]=='.')return false;begin=i+1;continue;}
  unsigned c=p[i];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'||c=='-'||c=='.'))return false;
 }
 return true;
}
static bool fold_equal(const uint8_t*a,size_t n,const uint8_t*b,size_t m){if(n!=m)return false;for(size_t i=0;i<n;i++){unsigned x=a[i],y=b[i];if(x>=65&&x<=90)x+=32;if(y>=65&&y<=90)y+=32;if(x!=y)return false;}return true;}
static int pathcmp(const uint8_t*a,size_t n,const uint8_t*b,size_t m){size_t z=n<m?n:m;int d=memcmp(a,b,z);return d?d:(n>m)-(n<m);}
/* New resources cannot claim arbitrary base paths: exact reserved uppercase leaf and known parent only. */
static bool namespace_leaf(const uint8_t*p,size_t n,const char*parent,const char*category,const char*ext){
 size_t a=strlen(parent),b=strlen(category),c=strlen(ext);
 if(n<=a+b+c||n>a+b+c+64||!prefix(p,n,parent)||!prefix(p+a,n-a,category)||!suffix(p,n,ext))return false;
 for(size_t i=a+b;i<n-c;i++){unsigned x=p[i];if(!((x>='A'&&x<='Z')||(x>='0'&&x<='9')||x=='_'))return false;}return true;
}
static bool new_namespace(const uint8_t*p,size_t n){
 const char*categories[]={"DEXUSR_MISSION_","DEXUSR_MAP_","DEXUSR_UI_","DEXUSR_ASSET_"};
 for(unsigned i=0;i<4;i++)if(namespace_leaf(p,n,"Data/packs/pc/",categories[i],".PCPACK"))return true;
 return namespace_leaf(p,n,"Data/packs/","DEXUSR_UI_",".dat")||
 namespace_leaf(p,n,"Data/packs/","DEXUSR_ASSET_",".dat")||
 namespace_leaf(p,n,"Data/packs/","DEXUSR_ASSET_",".PAK")||
 namespace_leaf(p,n,"Data/Sound/pc/","DEXUSR_ASSET_",".WBK")||
 namespace_leaf(p,n,"Data/Sound/pc/STREAMS/","DEXUSR_ASSET_",".WBK");
}
static bool all_zero(const uint8_t*p,size_t n){uint8_t v=0;for(size_t i=0;i<n;i++)v|=p[i];return v==0;}
static bool executable(const uint8_t*d,size_t n){
 if(n>=2&&(!memcmp(d,"MZ",2)||!memcmp(d,"#!",2)))return true;
 static const uint8_t magic[][4]={{0x7f,'E','L','F'},{0xcf,0xfa,0xed,0xfe},{0xce,0xfa,0xed,0xfe},{0xfe,0xed,0xfa,0xcf},{0xfe,0xed,0xfa,0xce},{0xca,0xfe,0xba,0xbe},{0xca,0xfe,0xba,0xbf},{0xbe,0xba,0xfe,0xca},{0xbf,0xba,0xfe,0xca}};
 if(n>=4)for(size_t i=0;i<sizeof magic/sizeof magic[0];i++)if(!memcmp(d,magic[i],4))return true;
 return false;
}
static bool delta_ok(const uint8_t*p,size_t n,uint32_t ops,uint32_t output){
 if(!ops||ops>USM_CONTENT_OP_MAX)return false;
 size_t at=0;uint64_t total=0;
 for(unsigned i=0;i<ops;i++){
  if(n-at<12)return false;
  uint32_t kind=rd(p+at),len=rd(p+at+4),off=rd(p+at+8);at+=12;
  if(!len||total+len>output)return false;
  total+=len;
  if(kind==1){if((uint64_t)off+len>USM_CONTENT_BASE_MAX)return false;}
  else if(kind==2){if(off||len>n-at)return false;at+=len;}
  else return false;
 }
 return at==n&&total==output;
}
bool usm_content_parse(const uint8_t*p,size_t n,USMContentView*out){
 if(!out)return false;
 memset(out,0,sizeof *out);if(!p||n<8)return false;
 bool v3=!memcmp(p,"CTN3",4),v2=v3||!memcmp(p,"CTN2",4);if(!v2&&memcmp(p,"CTN1",4))return false;
 uint32_t count=rd(p+4);if(!count||count>USM_CONTENT_MAX)return false;
 USMContentView v={.count=count};size_t at=8;uint64_t total=0,totalops=0;
 for(unsigned i=0;i<count;i++){
  size_t h=v2?84:40;if(n-at<h)return false;
  uint32_t q=rd(p+at),z=rd(p+at+4),stored=z,kind=0,ops=0;
  const uint8_t*d=p+at+8,*o=NULL;
  if(v2){stored=rd(p+at+8);kind=rd(p+at+12);ops=rd(p+at+16);d=p+at+20;o=p+at+52;}
  at+=h;
  if(q>n-at||stored>n-at-q||!path_ok(p+at,q))return false;
  unsigned movie=usm_movie_kind(p+at,q);if(movie&&(!v3||kind>1||z>USM_MOVIE_MAX_BYTES))return false;
  if(kind!=3&&(!z||!stored))return false;
  total+=z;totalops+=ops;if(total>USM_CONTENT_OUTPUT_MAX||totalops>USM_CONTENT_TOTAL_OP_MAX)return false;
  if(i&&pathcmp(v.item[i-1].path,v.item[i-1].path_length,p+at,q)>=0)return false;
  for(unsigned j=0;j<i;j++)if(fold_equal(v.item[j].path,v.item[j].path_length,p+at,q))return false;
  const uint8_t*data=p+at+q;
  if(kind==0){if(ops||stored!=z||executable(data,z))return false;}
  else if(kind==1){if(!v2||!delta_ok(data,stored,ops,z))return false;}
  else if(kind==2){if(suffix(p+at,q,".WBK")||!v3||!new_namespace(p+at,q)||!all_zero(d,32)||ops||stored!=z||executable(data,z))return false;}
  else if(kind==3){if(!v3||!new_namespace(p+at,q)||!all_zero(d,32)||!all_zero(o,32)||ops||stored||z)return false;}
  else return false;
  v.item[i]=(USMContentItem){.path=p+at,.base_digest=d,.data=data,.output_digest=o,.path_length=q,.length=z,.encoded_length=stored,.kind=kind,.ops=ops};at+=q+stored;
 }
 if(at!=n)return false;
 *out=v;return true;
}
static _Atomic bool failed;static _Atomic uint32_t successful_reads;
static int dir=-1;static char dirpath[1024];static USMContentView selected;static struct stat files[USM_CONTENT_MAX];static uint32_t made;static char staged_names[USM_CONTENT_MAX][16];static _Atomic unsigned movie_leases;
bool usm_content_failed(void){return atomic_load(&failed);}
uint32_t usm_content_successful_reads(void){return atomic_load(&successful_reads);}
bool usm_content_has_payload(const USMContentView*v){if(v)for(unsigned i=0;i<v->count&&i<USM_CONTENT_MAX;i++)if(v->item[i].kind!=3)return true;return false;}
static int safe_at(int parent,const char*name,int kind){struct stat before,after,got;if(fstatat(parent,name,&before,AT_SYMLINK_NOFOLLOW)|| (kind==O_DIRECTORY?!S_ISDIR(before.st_mode):!S_ISREG(before.st_mode)))return -1;
 int flags=O_RDONLY|O_NONBLOCK|kind;
#ifdef O_NOFOLLOW
 flags|=O_NOFOLLOW;
#endif
 int fd=openat(parent,name,flags);if(fd<0)return -1;
 if(fstat(fd,&got)||fstatat(parent,name,&after,AT_SYMLINK_NOFOLLOW)||got.st_dev!=before.st_dev||got.st_ino!=before.st_ino||got.st_dev!=after.st_dev||got.st_ino!=after.st_ino||(kind==O_DIRECTORY?!S_ISDIR(got.st_mode):(!S_ISREG(got.st_mode)||!S_ISREG(after.st_mode)))){close(fd);return -1;}return fd;
}
static int base_open(int root,const USMContentItem*i){char path[USM_CONTENT_PATH_MAX+1];memcpy(path,i->path,i->path_length);path[i->path_length]=0;int at=dup(root);if(at<0)return -1;char*part=path,*slash;while((slash=strchr(part,'/'))){*slash=0;int next=safe_at(at,part,O_DIRECTORY);close(at);if(next<0)return -1;at=next;part=slash+1;}int f=safe_at(at,part,0);close(at);return f;}
/* Prove absence of even a casing alias in the existing original parent. Never create game paths. */
static bool base_absent(int root,const USMContentItem*i){
 char path[USM_CONTENT_PATH_MAX+1];memcpy(path,i->path,i->path_length);path[i->path_length]=0;int at=dup(root);if(at<0)return false;char*part=path,*slash;
 while((slash=strchr(part,'/'))){*slash=0;int next=safe_at(at,part,O_DIRECTORY);close(at);if(next<0)return false;at=next;part=slash+1;}
 struct stat st;if(fstatat(at,part,&st,AT_SYMLINK_NOFOLLOW)==0||errno!=ENOENT){close(at);return false;}
 DIR*scan=fdopendir(at);if(!scan){close(at);return false;}bool absent=true;struct dirent*e;
 while(true){errno=0;e=readdir(scan);if(!e){if(errno)absent=false;break;}if(!strcasecmp(part,e->d_name)){absent=false;break;}}
 closedir(scan);return absent;
}
static void name(char b[16],unsigned i){snprintf(b,16,"%02u.bin",i);}
static void movie_name(char b[16],unsigned i,const USMContentItem*x){if(usm_movie_kind(x->path,x->path_length)==2)snprintf(b,16,"%02u.mp4",i);else name(b,i);}
static bool owned_regular(const struct stat*s){return S_ISREG(s->st_mode)&&s->st_uid==geteuid()&&s->st_nlink==1&&((s->st_mode&0777)==0400||(s->st_mode&0777)==0600);}
static bool stage_name(const char*p){if(strlen(p)!=14||memcmp(p,"content-",8))return false;for(int i=8;i<14;i++){unsigned c=(unsigned char)p[i];if(!((c>=48&&c<=57)||(c>=65&&c<=90)||(c>=97&&c<=122)))return false;}return true;}
static int bin_index(const char*p){if(strlen(p)!=6||p[0]<'0'||p[0]>'9'||p[1]<'0'||p[1]>'9'||(strcmp(p+2,".bin")&&strcmp(p+2,".mp4")))return -1;int i=(p[0]-'0')*10+p[1]-'0';return i<(int)USM_CONTENT_MAX?i:-1;}
static bool inode_eq(const struct stat*a,const struct stat*b){return a->st_dev==b->st_dev&&a->st_ino==b->st_ino;}
static bool times_equal(const struct stat*a,const struct stat*b){
#if defined(__APPLE__)
 return a->st_mtimespec.tv_sec==b->st_mtimespec.tv_sec&&a->st_mtimespec.tv_nsec==b->st_mtimespec.tv_nsec&&a->st_ctimespec.tv_sec==b->st_ctimespec.tv_sec&&a->st_ctimespec.tv_nsec==b->st_ctimespec.tv_nsec;
#else
 return a->st_mtim.tv_sec==b->st_mtim.tv_sec&&a->st_mtim.tv_nsec==b->st_mtim.tv_nsec&&a->st_ctim.tv_sec==b->st_ctim.tv_sec&&a->st_ctim.tv_nsec==b->st_ctim.tv_nsec;
#endif
}
static bool owned_dir(const struct stat*s){return S_ISDIR(s->st_mode)&&s->st_uid==geteuid()&&(s->st_mode&0777)==0700;}
static bool unlink_owned(int fd,const char*b,const struct stat*expected){struct stat current;if(fstatat(fd,b,&current,AT_SYMLINK_NOFOLLOW)||!owned_regular(&current)||!inode_eq(expected,&current))return false;return unlinkat(fd,b,0)==0;}
/* Skip entire directory if its ownership, permissions or any entry is unknown. */
static void cleanup_one(int parent,const char*p){
 int fd=safe_at(parent,p,O_DIRECTORY);if(fd<0)return;struct stat d;if(fstat(fd,&d)||!owned_dir(&d)){close(fd);return;}
 int fdscan=dup(fd);if(fdscan<0){close(fd);return;}DIR*scan=fdopendir(fdscan);if(!scan){close(fdscan);close(fd);return;}
 struct stat known[USM_CONTENT_MAX];char names[USM_CONTENT_MAX][16]={0};uint32_t mask=0;bool valid=true;struct dirent*e;
 while(true){errno=0;e=readdir(scan);if(!e){if(errno)valid=false;break;}if(!strcmp(e->d_name,".")||!strcmp(e->d_name,".."))continue;int i=bin_index(e->d_name);if(i<0||(mask&(UINT32_C(1)<<i))||fstatat(fd,e->d_name,&known[i],AT_SYMLINK_NOFOLLOW)||!owned_regular(&known[i])){valid=false;break;}snprintf(names[i],sizeof names[i],"%s",e->d_name);mask|=UINT32_C(1)<<i;}
 closedir(scan);
 if(valid){for(unsigned i=0;i<USM_CONTENT_MAX;i++)if(mask&(UINT32_C(1)<<i)){if(!unlink_owned(fd,names[i],&known[i]))valid=false;}}
 if(valid){struct stat still;if(!fstatat(parent,p,&still,AT_SYMLINK_NOFOLLOW)&&owned_dir(&still)&&inode_eq(&d,&still))unlinkat(parent,p,AT_REMOVEDIR);}
 close(fd);
}
bool usm_content_cleanup(const char*root){
 if(dir>=0||!root)return false;
 const char*last=strrchr(root,'/');if(!last||strcmp(last+1,"ResourceStage"))return false;
 if(mkdir(root,0700)&&errno!=EEXIST)return false;
 struct stat before,after;if(lstat(root,&before)||!owned_dir(&before))return false;
 int fd=open(root,O_RDONLY|O_DIRECTORY);if(fd<0)return false;if(fstat(fd,&after)||!owned_dir(&after)||!inode_eq(&before,&after)){close(fd);return false;}
 int fdscan=dup(fd);if(fdscan<0){close(fd);return false;}DIR*scan=fdopendir(fdscan);if(!scan){close(fdscan);close(fd);return false;}struct dirent*e;
 while((e=readdir(scan)))if(stage_name(e->d_name))cleanup_one(fd,e->d_name);
 closedir(scan);close(fd);return true;
}
void usm_content_close(void){if(atomic_load(&movie_leases))return;if(dir>=0){for(unsigned i=0;i<USM_CONTENT_MAX;i++)if(made&(UINT32_C(1)<<i)){unlink_owned(dir,staged_names[i],&files[i]);}close(dir);dir=-1;if(*dirpath)rmdir(dirpath);}*dirpath=0;made=0;memset(&selected,0,sizeof selected);}
static bool disk_budget(const char*root,uint64_t need){
 uint64_t blocks,unit;
#if defined(__APPLE__)
 struct statfs st;if(statfs(root,&st))return false;blocks=st.f_bavail;unit=st.f_bsize;
#else
 struct statvfs st;if(statvfs(root,&st))return false;blocks=st.f_bavail;unit=st.f_frsize?st.f_frsize:st.f_bsize;
#endif
 if(!unit)return false;
 need+=USM_CONTENT_DISK_RESERVE;
 return blocks>=need/unit+(need%unit!=0);
}
typedef struct {SHA sha;uint8_t first[4];uint32_t total;} Out;
static bool emit(int fd,Out*s,const uint8_t*p,size_t n){
 if(s->total<4){size_t z=4-s->total;if(z>n)z=n;memcpy(s->first+s->total,p,z);}
 push(&s->sha,p,n);s->total+=(uint32_t)n;size_t at=0;
 while(at<n){ssize_t z=write(fd,p+at,n-at);if(z<0&&errno==EINTR)continue;if(z<=0)return false;at+=(size_t)z;}return true;
}
static bool materialize(int fd,int base,off_t base_size,const USMContentItem*x){
 Out out={.sha=sha_start()};
 if(x->kind==0||x->kind==2){if(!emit(fd,&out,x->data,x->length))return false;}
 else{
  if(!delta_ok(x->data,x->encoded_length,x->ops,x->length))return false;
  uint8_t buffer[65536];size_t at=0;
  for(unsigned i=0;i<x->ops;i++){
   uint32_t kind=rd(x->data+at),len=rd(x->data+at+4),off=rd(x->data+at+8);at+=12;
   if(kind==2){if(!emit(fd,&out,x->data+at,len))return false;at+=len;continue;}
   if(base_size<0||(uint64_t)off+len>(uint64_t)base_size)return false;
   size_t remaining=len;uint64_t pos=off;
   while(remaining){size_t want=remaining<sizeof buffer?remaining:sizeof buffer;ssize_t got=pread(base,buffer,want,(off_t)pos);if(got<0&&errno==EINTR)continue;if(got<=0||!emit(fd,&out,buffer,(size_t)got))return false;pos+=(size_t)got;remaining-=(size_t)got;}
  }
 }
 if(out.total!=x->length||executable(out.first,out.total<4?out.total:4))return false;
 uint8_t digest[32];sha_finish(&out.sha,digest);
 return (!x->output_digest||!memcmp(digest,x->output_digest,32))&&fsync(fd)==0;
}
bool usm_content_preflight_scripts(const USMContentView*v,const char*game,const char*root,const USMScriptSet*scripts){
 if(!v||!v->count)return true;
 if(!game||!root||v->count>USM_CONTENT_MAX)return false;
 const char*last=strrchr(root,'/');if(!last||strcmp(last+1,"ResourceStage"))return false;
 struct stat root_before,base_before,st;
 if(lstat(root,&root_before)||!owned_dir(&root_before)||lstat(game,&base_before)||!S_ISDIR(base_before.st_mode))return false;
 int flags=O_RDONLY|O_DIRECTORY;
#ifdef O_NOFOLLOW
 flags|=O_NOFOLLOW;
#endif
 int rootfd=open(root,flags),base=open(game,flags);
 char scratch[1024]={0};int stage=-1;bool ok=false;
 if(rootfd<0||base<0||fstat(rootfd,&st)||!inode_eq(&root_before,&st)||!owned_dir(&st)||fstat(base,&st)||!inode_eq(&base_before,&st)||!S_ISDIR(st.st_mode))goto done;
 uint64_t need=0,base_total=0;for(unsigned i=0;i<v->count;i++){need+=v->item[i].length;if(need>USM_CONTENT_OUTPUT_MAX)goto done;}
 if(need&&!disk_budget(root,need))goto done;
 int n=snprintf(scratch,sizeof scratch,"%s/content-XXXXXX",root);if(n<0||(size_t)n>=sizeof scratch||!mkdtemp(scratch)){*scratch=0;goto done;}
 const char*leaf=strrchr(scratch,'/')+1;
 stage=safe_at(rootfd,leaf,O_DIRECTORY);if(stage<0||fstat(stage,&st)||!owned_dir(&st))goto done;
 for(unsigned i=0;i<v->count;i++){
  const USMContentItem*x=&v->item[i];
  bool added=x->kind==2;int fd=-1,out=-1;struct stat orig,after,made;
  if(x->kind>=2){if(!base_absent(base,x))goto done;if(x->kind==3)continue;}
  else{
   uint8_t digest[32];fd=base_open(base,x);
   if(fd<0)goto done;
   if(fstat(fd,&orig)||orig.st_size<0||(uint64_t)orig.st_size>USM_CONTENT_BASE_MAX){close(fd);goto done;}
   base_total+=(uint64_t)orig.st_size;
   if(base_total>USM_CONTENT_BASE_MAX||!base_hash(fd,digest)||memcmp(digest,x->base_digest,32)||fstat(fd,&after)||after.st_size!=orig.st_size||!times_equal(&after,&orig)){close(fd);goto done;}
  }
  char path[USM_CONTENT_PATH_MAX+1],filename[16];memcpy(path,x->path,x->path_length);path[x->path_length]=0;movie_name(filename,i,x);
  int oflags=O_RDWR|O_CREAT|O_EXCL;
#ifdef O_NOFOLLOW
  oflags|=O_NOFOLLOW;
#endif
  out=openat(stage,filename,oflags,0600);
  if(out<0){if(fd>=0)close(fd);goto done;}
  if(fstat(out,&made)){close(out);if(fd>=0)close(fd);goto done;}
  unsigned movie=usm_movie_kind(x->path,x->path_length);
  bool valid=materialize(out,fd,added?0:orig.st_size,x)&&usm_wbk_gate_path(path,fd,out)&&usm_script_policy(path,fd,out,x->base_digest,scripts)&&
   (!movie||usm_movie_media_pair(fd,out,movie))&&
   (added?base_absent(base,x):(fstat(fd,&after)==0&&times_equal(&after,&orig)&&after.st_size==orig.st_size))&&fstat(out,&after)==0&&after.st_size==(off_t)x->length;
  if(close(out))valid=false;
  if(fd>=0)close(fd);
  if(!unlink_owned(stage,filename,&made)||!valid)goto done;
 }
 ok=true;
done:
 if(stage>=0)close(stage);
 if(*scratch&&rootfd>=0)cleanup_one(rootfd,strrchr(scratch,'/')+1);
 if(rootfd>=0)close(rootfd);
 if(base>=0)close(base);
 return ok;
}
bool usm_content_prepare(const USMContentView*v,const char*game,const char*root){return usm_content_prepare_scripts(v,game,root,NULL);}
bool usm_content_prepare_scripts(const USMContentView*v,const char*game,const char*root,const USMScriptSet*scripts){
 if(dir>=0)return false;
 atomic_store(&failed,false);atomic_store(&successful_reads,0);
 bool stage_ready=usm_content_cleanup(root);
 if(!v||!v->count)return true;
 if(!stage_ready||!game||v->count>USM_CONTENT_MAX)return false;
 uint64_t total=0;for(unsigned i=0;i<v->count;i++){total+=v->item[i].length;if(total>USM_CONTENT_OUTPUT_MAX)return false;}
 if(total&&!disk_budget(root,total))return false;
 struct stat bst;if(lstat(game,&bst)||!S_ISDIR(bst.st_mode))return false;
 int base=open(game,O_RDONLY|O_DIRECTORY);if(base<0)return false;struct stat st;if(fstat(base,&st)||!inode_eq(&bst,&st)||!S_ISDIR(st.st_mode)){close(base);return false;}
 int bases[USM_CONTENT_MAX];struct stat original[USM_CONTENT_MAX];for(unsigned i=0;i<USM_CONTENT_MAX;i++)bases[i]=-1;uint64_t base_total=0;
 for(unsigned i=0;i<v->count;i++){
  if(v->item[i].kind>=2){if(!base_absent(base,&v->item[i]))goto fail;continue;}
  int f=base_open(base,&v->item[i]);bases[i]=f;uint8_t digest[32];struct stat after;
  if(f<0||fstat(f,&original[i])||original[i].st_size<0||(uint64_t)original[i].st_size>USM_CONTENT_BASE_MAX)goto fail;
  base_total+=(uint64_t)original[i].st_size;if(base_total>USM_CONTENT_BASE_MAX||!base_hash(f,digest)||memcmp(digest,v->item[i].base_digest,32)||fstat(f,&after)||after.st_size!=original[i].st_size||!times_equal(&after,&original[i]))goto fail;
 }
 int l=snprintf(dirpath,sizeof dirpath,"%s/content-XXXXXX",root);if(l<0||(size_t)l>=sizeof dirpath||!mkdtemp(dirpath)){*dirpath=0;goto fail;}
 dir=open(dirpath,O_RDONLY|O_DIRECTORY);if(dir<0){rmdir(dirpath);*dirpath=0;goto fail;}
 for(unsigned i=0;i<v->count;i++){
  if(v->item[i].kind==3){if(!base_absent(base,&v->item[i]))goto fail;continue;}
  char*b=staged_names[i];movie_name(b,i,&v->item[i]);int f=openat(dir,b,O_RDWR|O_CREAT|O_EXCL,0600);if(f<0)goto fail;
  if(fstat(f,&files[i])){close(f);goto fail;}made|=UINT32_C(1)<<i;
  struct stat after;bool added=v->item[i].kind==2;
  char policy_path[USM_CONTENT_PATH_MAX+1];memcpy(policy_path,v->item[i].path,v->item[i].path_length);policy_path[v->item[i].path_length]=0;
  unsigned movie=usm_movie_kind(v->item[i].path,v->item[i].path_length);
  bool ok=materialize(f,bases[i],added?0:original[i].st_size,&v->item[i])&&
   usm_wbk_gate_path(policy_path,bases[i],f)&&
   usm_script_policy(policy_path,bases[i],f,v->item[i].base_digest,scripts)&&
   (!movie||usm_movie_media_pair(bases[i],f,movie))&&
   (added?base_absent(base,&v->item[i]):(fstat(bases[i],&after)==0&&times_equal(&after,&original[i])&&after.st_size==original[i].st_size))&&fchmod(f,0400)==0&&fstat(f,&files[i])==0&&files[i].st_size==(off_t)v->item[i].length;
  if(close(f))ok=false;
  if(!ok)goto fail;
 }
 close(base);base=-1;for(unsigned i=0;i<v->count;i++)if(bases[i]>=0)close(bases[i]);
 selected=*v;atexit(usm_content_close);return true;
 fail:if(base>=0)close(base);for(unsigned i=0;i<v->count;i++)if(bases[i]>=0)close(bases[i]);usm_content_close();return false;
}
static int claimed_index(const char*p){
 if(!p||strncmp(p,"romfs:/",7)||dir<0)return -1;
 const uint8_t*q=(const uint8_t*)p+7;while(*q=='/')q++;size_t z=strlen((const char*)q);
 for(unsigned i=0;i<selected.count;i++){USMContentItem*x=&selected.item[i];if(z!=x->path_length)continue;
  if(fold_equal(x->path,x->path_length,q,z))return (int)i;
 }return -1;
}
bool usm_content_claimed(const char*p){return claimed_index(p)>=0;}
static int content_open(const char*p,int flags,bool actual){
 int i=claimed_index(p);if(i<0)return -2;USMContentItem*x=&selected.item[i];
 if((flags&O_ACCMODE)!=O_RDONLY||flags&(O_CREAT|O_TRUNC|O_APPEND|O_DIRECTORY)){errno=EROFS;return -1;}
 if(x->kind==3){errno=ENOENT;return -1;}
 int f=safe_at(dir,staged_names[i],0);struct stat st;if(f<0||fstat(f,&st)||st.st_dev!=files[i].st_dev||st.st_ino!=files[i].st_ino||st.st_size!=(off_t)x->length||st.st_nlink!=1||(st.st_mode&0222)||!times_equal(&st,&files[i])){if(f>=0)close(f);atomic_store(&failed,true);errno=EIO;return -1;}if(actual)atomic_fetch_add(&successful_reads,1);return f;
}
int usm_content_open(const char*p,int flags){return content_open(p,flags,true);}
int usm_content_probe(const char*p,int flags){return content_open(p,flags,false);}

bool usm_content_movie_claimed(const char*p,unsigned kind){int i=claimed_index(p);return i>=0&&usm_movie_kind(selected.item[i].path,selected.item[i].path_length)==kind;}
void usm_content_movie_fault(void){atomic_store(&failed,true);}
bool usm_content_movie_check(const USMMovieLease*l){
 if(!l||l->fd<0)return false;
 struct stat a,b;
 bool ok=!fstat(l->fd,&a)&&!lstat(l->path,&b)&&owned_regular(&a)&&owned_regular(&b)&&!(a.st_mode&0222)&&!(b.st_mode&0222)&&inode_eq(&a,&l->pinned)&&inode_eq(&b,&l->pinned)&&a.st_size==l->pinned.st_size&&b.st_size==l->pinned.st_size&&times_equal(&a,&l->pinned)&&times_equal(&b,&l->pinned);
 if(!ok)usm_content_movie_fault();
 return ok;
}
int usm_content_movie_acquire(const char*p,USMMovieLease*l){
 if(!l)return -1;
 memset(l,0,sizeof *l);l->fd=-1;
 int i=claimed_index(p);if(i<0)return -2;if(!usm_content_movie_claimed(p,2))return -1;
 int f=content_open(p,O_RDONLY,false);if(f<0)return -1;
 l->fd=f;l->pinned=files[i];int n=snprintf(l->path,sizeof l->path,"%s/%s",dirpath,staged_names[i]);
 if(n<0||(size_t)n>=sizeof l->path||!usm_content_movie_check(l)){close(f);l->fd=-1;usm_content_movie_fault();return -1;}
 atomic_fetch_add(&movie_leases,1);atomic_fetch_add(&successful_reads,1);return 0;
}
void usm_content_movie_release(USMMovieLease*l){if(l&&l->fd>=0){(void)usm_content_movie_check(l);close(l->fd);l->fd=-1;*l->path=0;atomic_fetch_sub(&movie_leases,1);}}
