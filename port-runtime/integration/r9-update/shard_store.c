#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include "shard_store.h"
#include "wbk_validate.h"
#include "external_catalog.h"
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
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
#define RESERVE (64ull*1024ull*1024ull)
typedef struct {uint32_t id;struct stat st;} Entry;
struct USMShardStore {int root,cache,resources,stage;char path[1024],stage_name[32];Entry*entry;uint32_t count,made;_Atomic bool ready,failed;_Atomic uint32_t reads;};
static bool owned_dir(const struct stat*s){return S_ISDIR(s->st_mode)&&s->st_uid==geteuid()&&(s->st_mode&0777)==0700;}
static bool owned_file(const struct stat*s){return S_ISREG(s->st_mode)&&s->st_uid==geteuid()&&s->st_nlink==1&&((s->st_mode&0777)==0400||(s->st_mode&0777)==0600);}
static bool same(const struct stat*a,const struct stat*b){
 if(a->st_dev!=b->st_dev||a->st_ino!=b->st_ino||a->st_size!=b->st_size||a->st_mode!=b->st_mode||a->st_uid!=b->st_uid||a->st_nlink!=b->st_nlink)return false;
#if defined(__APPLE__)
 return a->st_mtimespec.tv_sec==b->st_mtimespec.tv_sec&&a->st_mtimespec.tv_nsec==b->st_mtimespec.tv_nsec&&a->st_ctimespec.tv_sec==b->st_ctimespec.tv_sec&&a->st_ctimespec.tv_nsec==b->st_ctimespec.tv_nsec;
#else
 return a->st_mtim.tv_sec==b->st_mtim.tv_sec&&a->st_mtim.tv_nsec==b->st_mtim.tv_nsec&&a->st_ctim.tv_sec==b->st_ctim.tv_sec&&a->st_ctim.tv_nsec==b->st_ctim.tv_nsec;
#endif
}
static bool inode(const struct stat*a,const struct stat*b){return a->st_dev==b->st_dev&&a->st_ino==b->st_ino;}
static int safe_at(int parent,const char*n,bool directory,struct stat*out){
 struct stat before,after,byname;if(fstatat(parent,n,&before,AT_SYMLINK_NOFOLLOW)||(directory?!owned_dir(&before):!owned_file(&before)))return -1;
 int flags=O_RDONLY|O_NONBLOCK|(directory?O_DIRECTORY:0);
#ifdef O_NOFOLLOW
 flags|=O_NOFOLLOW;
#endif
 int fd=openat(parent,n,flags);if(fd<0)return -1;
 if(fstat(fd,&after)||fstatat(parent,n,&byname,AT_SYMLINK_NOFOLLOW)||(directory?!owned_dir(&after):!owned_file(&after))||!same(&before,&after)||!same(&before,&byname)){close(fd);return -1;}
 if(out)*out=after;
 return fd;
}
static bool stable_at(int parent,const char*n,int fd,const struct stat*before){struct stat after,byname;return !fstat(fd,&after)&&!fstatat(parent,n,&byname,AT_SYMLINK_NOFOLLOW)&&owned_file(&after)&&same(before,&after)&&same(before,&byname);}
static int subdir(int root,const char*n){if(mkdirat(root,n,0700)&&errno!=EEXIST)return -1;return safe_at(root,n,true,NULL);}
static bool budget(const char*path,uint64_t need){uint64_t blocks,unit;
#if defined(__APPLE__)
 struct statfs st;if(statfs(path,&st))return false;blocks=st.f_bavail;unit=st.f_bsize;
#else
 struct statvfs st;if(statvfs(path,&st))return false;blocks=st.f_bavail;unit=st.f_frsize?st.f_frsize:st.f_bsize;
#endif
 return unit&&need<=UINT64_MAX-RESERVE&&blocks>=(need+RESERVE)/unit+((need+RESERVE)%unit!=0);
}
void usm_shards_blob_hex(const USMReleaseBlob*b,char out[65]){static const char h[]="0123456789abcdef";if(!out)return;if(!b||!b->sha256){out[0]=0;return;}for(unsigned i=0;i<32;i++){out[i*2]=h[b->sha256[i]>>4];out[i*2+1]=h[b->sha256[i]&15];}out[64]=0;}
static void output_name(char b[16],uint32_t i){snprintf(b,16,"%04u.bin",i);}
static bool known_name(const char*n){if(strlen(n)!=8||strcmp(n+4,".bin"))return false;unsigned v=0;for(unsigned i=0;i<4;i++){if(n[i]<'0'||n[i]>'9')return false;v=v*10+(unsigned)(n[i]-'0');}return v<USM_RELEASE_MAX_ASSETS;}
static bool random_name(const char*n,const char*p){size_t z=strlen(p);if(strlen(n)!=z+6||strncmp(n,p,z))return false;for(unsigned i=0;i<6;i++){unsigned c=(unsigned char)n[z+i];if(!((c>='0'&&c<='9')||(c>='A'&&c<='Z')||(c>='a'&&c<='z')))return false;}return true;}
static bool unlink_owned(int d,const char*n,const struct stat*st){struct stat after;return !fstatat(d,n,&after,AT_SYMLINK_NOFOLLOW)&&owned_file(&after)&&inode(st,&after)&&unlinkat(d,n,0)==0;}
static void cleanup_incoming(int d){int scanfd=dup(d);if(scanfd<0)return;DIR*scan=fdopendir(scanfd);if(!scan){close(scanfd);return;}struct dirent*e;while((e=readdir(scan))){if(!random_name(e->d_name,"incoming-"))continue;struct stat st;int f=safe_at(d,e->d_name,false,&st);if(f>=0){close(f);(void)unlink_owned(d,e->d_name,&st);}}closedir(scan);(void)fsync(d);}
/* Remove exact generated prior staging directory only if every entry is known flat owner file. */
static void cleanup_one(int parent,const char*n){struct stat dirinfo;int d=safe_at(parent,n,true,&dirinfo);if(d<0)return;int scanfd=dup(d);if(scanfd<0){close(d);return;}DIR*scan=fdopendir(scanfd);if(!scan){close(scanfd);close(d);return;}
 struct dirent*e;bool ok=true;while((e=readdir(scan))){if(!strcmp(e->d_name,".")||!strcmp(e->d_name,".."))continue;struct stat st;if(!known_name(e->d_name)||fstatat(d,e->d_name,&st,AT_SYMLINK_NOFOLLOW)||!owned_file(&st)){ok=false;break;}}
 if(ok){rewinddir(scan);while((e=readdir(scan))){if(!strcmp(e->d_name,".")||!strcmp(e->d_name,".."))continue;struct stat st;int f=safe_at(d,e->d_name,false,&st);if(f<0){ok=false;break;}close(f);if(!unlink_owned(d,e->d_name,&st)){ok=false;break;}}}
 closedir(scan);close(d);if(ok){struct stat after;if(!fstatat(parent,n,&after,AT_SYMLINK_NOFOLLOW)&&owned_dir(&after)&&inode(&after,&dirinfo))(void)unlinkat(parent,n,AT_REMOVEDIR);}}
static void cleanup_stages(int d){int scanfd=dup(d);if(scanfd<0)return;DIR*scan=fdopendir(scanfd);if(!scan){close(scanfd);return;}struct dirent*e;while((e=readdir(scan)))if(random_name(e->d_name,"run-"))cleanup_one(d,e->d_name);closedir(scan);(void)fsync(d);}
static USMShardStore*open_mode(const char*root,bool cleanup){
 if(!root||strlen(root)>=1000)return NULL;
 const char*n=strrchr(root,'/');if(!n||strcmp(n+1,"ExternalShards"))return NULL;
 if(mkdir(root,0700)&&errno!=EEXIST)return NULL;
 struct stat a,b;if(lstat(root,&a)||!owned_dir(&a))return NULL;
 int fd=open(root,O_RDONLY|O_DIRECTORY);if(fd<0)return NULL;if(fstat(fd,&b)||!owned_dir(&b)||!inode(&a,&b)){close(fd);return NULL;}
 USMShardStore*s=calloc(1,sizeof *s);if(!s){close(fd);return NULL;}s->root=fd;s->cache=s->resources=s->stage=-1;strcpy(s->path,root);
 s->cache=subdir(fd,"Blobs");s->resources=subdir(fd,"Resources");if(s->cache<0||s->resources<0){usm_shards_close_store(s);return NULL;}
 if(cleanup){cleanup_incoming(s->cache);cleanup_stages(s->resources);}return s;
}
USMShardStore*usm_shards_open_store(const char*root){return open_mode(root,true);}
USMShardStore*usm_shards_open_ingestion(const char*root){return open_mode(root,false);}
static bool write_all(int fd,const uint8_t*p,size_t n){size_t at=0;while(at<n){ssize_t z=write(fd,p+at,n-at);if(z<0&&errno==EINTR)continue;if(z<=0)return false;at+=(size_t)z;}return true;}
/* Copy by pread; never mutate source offset or expose output until release ready. */
static bool stream(int src,uint64_t len,int out,SHA*aggregate,uint8_t prefix[4],uint64_t*total,uint8_t hash[32]){
 SHA sha=sha_start();uint8_t b[65536];uint64_t pos=0;
 while(pos<len){size_t want=(size_t)((len-pos)>sizeof b?sizeof b:len-pos);ssize_t z=pread(src,b,want,(off_t)pos);if(z<0&&errno==EINTR)continue;if(z<=0)return false;size_t n=(size_t)z;push(&sha,b,n);
  if(aggregate){if(*total<4){size_t q=4-(size_t)*total;if(q>n)q=n;memcpy(prefix+*total,b,q);}push(aggregate,b,n);*total+=n;}
  if(out>=0&&!write_all(out,b,n))return false;
  pos+=n;
 }
 uint8_t extra;ssize_t z;do{z=pread(src,&extra,1,(off_t)len);}while(z<0&&errno==EINTR);if(z!=0)return false;sha_finish(&sha,hash);return true;
}
static bool base_hash(int fd,const USMReleaseAsset*a,struct stat*st){uint8_t digest[32];struct stat after;int mode=fcntl(fd,F_GETFL);return mode>=0&&(mode&O_ACCMODE)==O_RDONLY&&!fstat(fd,st)&&S_ISREG(st->st_mode)&&st->st_size>0&&(uint64_t)st->st_size==a->base_size&&stream(fd,a->base_size,-1,NULL,NULL,NULL,digest)&&!memcmp(digest,a->base_sha256,32)&&!fstat(fd,&after)&&same(st,&after);}
static bool verify_blob(USMShardStore*s,const USMReleaseBlob*b){char hex[65];usm_shards_blob_hex(b,hex);struct stat st;int f=safe_at(s->cache,hex,false,&st);if(f<0)return false;uint8_t digest[32];bool ok=st.st_size==(off_t)b->size&&stream(f,b->size,-1,NULL,NULL,NULL,digest)&&!memcmp(digest,b->sha256,32)&&stable_at(s->cache,hex,f,&st);close(f);return ok;}
bool usm_shards_has_blob(USMShardStore*s,const USMReleaseManifest*m,uint32_t idx){USMReleaseBlob b;return s&&usm_release_blob(m,idx,&b)&&verify_blob(s,&b);}
bool usm_shards_import(USMShardStore*s,const USMReleaseManifest*m,uint32_t idx,int source){
 if(!s||source<0)return false;
 USMReleaseBlob b;if(!usm_release_blob(m,idx,&b)||!b.size||b.size>USM_RELEASE_MAX_SHARD)return false;
 char hex[65];usm_shards_blob_hex(&b,hex);struct stat old;bool replacing=false;
 if(!fstatat(s->cache,hex,&old,AT_SYMLINK_NOFOLLOW)){if(!owned_file(&old))return false;if(verify_blob(s,&b))return true;replacing=true;}
 else if(errno!=ENOENT)return false;
 if(!budget(s->path,b.size))return false;
 struct stat before,after;if(fstat(source,&before)||!S_ISREG(before.st_mode)||before.st_size!=(off_t)b.size)return false;
 char path[1100];int z=snprintf(path,sizeof path,"%s/Blobs/incoming-XXXXXX",s->path);if(z<0||(size_t)z>=sizeof path)return false;int out=mkstemp(path);if(out<0)return false;const char*n=strrchr(path,'/')+1;struct stat made,byname;
 if(fstat(out,&made)||fstatat(s->cache,n,&byname,AT_SYMLINK_NOFOLLOW)||!owned_file(&made)||!inode(&made,&byname)){close(out);return false;}
 uint8_t digest[32];bool ok=stream(source,b.size,out,NULL,NULL,NULL,digest)&&!memcmp(digest,b.sha256,32)&&!fstat(source,&after)&&same(&before,&after)&&fchmod(out,0400)==0&&fsync(out)==0;
 if(close(out))ok=false;
 if(ok){struct stat current;if(!fstatat(s->cache,hex,&current,AT_SYMLINK_NOFOLLOW)){
   if(verify_blob(s,&b))ok=true;
   else if(replacing&&owned_file(&current)&&same(&old,&current))ok=renameat(s->cache,n,s->cache,hex)==0&&fsync(s->cache)==0;
   else ok=false;
  }else if(errno==ENOENT)ok=renameat(s->cache,n,s->cache,hex)==0&&fsync(s->cache)==0;else ok=false;}
 (void)unlink_owned(s->cache,n,&made);return ok;
}
bool usm_shards_ready(USMShardStore*s,const USMReleaseManifest*m,USMReleaseOpenOriginal original,void*ctx){
 if(!s||!m||!original||!m->blob_count||m->blob_count>USM_RELEASE_MAX_BLOBS||!m->asset_count||m->asset_count>USM_RELEASE_MAX_ASSETS)return false;
 for(uint32_t i=0;i<m->blob_count;i++){USMReleaseBlob b;if(!usm_release_blob(m,i,&b)||!verify_blob(s,&b))return false;}
 const uint8_t*cur=NULL;for(uint32_t i=0;i<m->asset_count;i++){USMReleaseAsset a;if(!usm_release_next_asset(m,&cur,&a))return false;int f=original(ctx,a.id);if(a.kind==USM_RELEASE_ADD){if(f>=0)close(f);if(f!=USM_SHARD_ORIGINAL_ABSENT)return false;}else{if(f<0)return false;struct stat st;bool ok=base_hash(f,&a,&st);close(f);if(!ok)return false;}}return true;
}
static bool absent_asset(USMReleaseOpenOriginal original,void*ctx,uint32_t id){int f=original(ctx,id);if(f>=0)close(f);return f==USM_SHARD_ORIGINAL_ABSENT;}
static bool native_magic(const uint8_t*d,size_t n){if(n>=2&&(!memcmp(d,"MZ",2)||!memcmp(d,"#!",2)))return true;
 static const uint8_t magic[][4]={{0x7f,'E','L','F'},{0xcf,0xfa,0xed,0xfe},{0xce,0xfa,0xed,0xfe},{0xfe,0xed,0xfa,0xcf},{0xfe,0xed,0xfa,0xce},{0xca,0xfe,0xba,0xbe},{0xca,0xfe,0xba,0xbf},{0xbe,0xba,0xfe,0xca},{0xbf,0xba,0xfe,0xca}};
 if(n>=4)for(size_t i=0;i<sizeof magic/sizeof magic[0];i++)if(!memcmp(d,magic[i],4))return true;
 return false;
}
static void close_stage(USMShardStore*s){atomic_store(&s->ready,false);if(s->stage>=0){for(uint32_t i=0;i<s->made;i++){char n[16];output_name(n,i);(void)unlink_owned(s->stage,n,&s->entry[i].st);}close(s->stage);s->stage=-1;}if(*s->stage_name)cleanup_one(s->resources,s->stage_name);*s->stage_name=0;free(s->entry);s->entry=NULL;s->count=s->made=0;}
bool usm_shards_prepare(USMShardStore*s,const USMReleaseManifest*m,USMReleaseOpenOriginal original,void*ctx){return usm_shards_prepare_scripts(s,m,original,ctx,NULL);}
bool usm_shards_prepare_scripts(USMShardStore*s,const USMReleaseManifest*m,USMReleaseOpenOriginal original,void*ctx,const USMScriptSet*scripts){
 if(scripts&&scripts->count&&(!m||scripts->version!=m->version))return false;
 if(!s||!m||!original||s->stage>=0||!m->asset_count||m->asset_count>USM_RELEASE_MAX_ASSETS||!budget(s->path,m->total_output))return false;
 atomic_store(&s->failed,false);atomic_store(&s->reads,0);s->entry=calloc(m->asset_count,sizeof *s->entry);if(!s->entry)return false;
 char path[1100];int z=snprintf(path,sizeof path,"%s/Resources/run-XXXXXX",s->path);if(z<0||(size_t)z>=sizeof path||!mkdtemp(path))goto fail;
 const char*n=strrchr(path,'/')+1;if(strlen(n)>=sizeof s->stage_name)goto fail;strcpy(s->stage_name,n);s->stage=safe_at(s->resources,n,true,NULL);if(s->stage<0)goto fail;
 const uint8_t*cur=NULL;
 for(uint32_t i=0;i<m->asset_count;i++){
  USMReleaseAsset a;if(!usm_release_next_asset(m,&cur,&a))goto fail;int base=original(ctx,a.id);bool add=a.kind==USM_RELEASE_ADD;struct stat orig,after;
  if(add){if(base>=0)close(base);if(base!=USM_SHARD_ORIGINAL_ABSENT)goto fail;}else{if(base<0)goto fail;if(!base_hash(base,&a,&orig)){close(base);goto fail;}}
  char fname[16];output_name(fname,i);int out=openat(s->stage,fname,O_RDWR|O_CREAT|O_EXCL,0600);if(out<0){if(base>=0)close(base);goto fail;}
  Entry*e=&s->entry[i];e->id=a.id;if(fstat(out,&e->st)){close(out);if(base>=0)close(base);goto fail;}s->made=i+1;
  SHA sha=sha_start();uint8_t prefix[4]={0};uint64_t total=0;bool ok=true;
  for(uint32_t j=0;j<a.part_count;j++){
   uint32_t idx;USMReleaseBlob b;if(!usm_release_part(&a,j,&idx)||!usm_release_blob(m,idx,&b)){ok=false;break;}
   char hex[65];usm_shards_blob_hex(&b,hex);struct stat st;int f=safe_at(s->cache,hex,false,&st);if(f<0){ok=false;break;}uint8_t digest[32];
   ok=st.st_size==(off_t)b.size&&stream(f,b.size,out,&sha,prefix,&total,digest)&&!memcmp(digest,b.sha256,32)&&stable_at(s->cache,hex,f,&st);close(f);if(!ok)break;
  }
  uint8_t digest[32];sha_finish(&sha,digest);
  ok=ok&&total==a.output_size&&!memcmp(digest,a.output_sha256,32)&&!native_magic(prefix,(size_t)(total>4?4:total))&&usm_wbk_gate_path(usm_catalog_path(a.id),add?-1:base,out)&&usm_script_policy(usm_catalog_path(a.id),add?-1:base,out,a.base_sha256,scripts)&&(add?absent_asset(original,ctx,a.id):(!fstat(base,&after)&&same(&orig,&after)))&&fchmod(out,0400)==0&&fsync(out)==0&&fstat(out,&e->st)==0&&owned_file(&e->st)&&e->st.st_size==(off_t)a.output_size;
  if(base>=0)close(base);
  if(close(out))ok=false;
  if(!ok)goto fail;
 }
 if(cur!=m->end||fsync(s->stage)||fsync(s->resources))goto fail;
 cur=NULL;for(uint32_t i=0;i<m->asset_count;i++){USMReleaseAsset a;if(!usm_release_next_asset(m,&cur,&a)||(a.kind==USM_RELEASE_ADD&&!absent_asset(original,ctx,a.id)))goto fail;}
 s->count=m->asset_count;atomic_store_explicit(&s->ready,true,memory_order_release);return true;
 fail:close_stage(s);return false;
}
static int staged_open(USMShardStore*s,uint32_t id,int flags,bool actual){if(!s||!atomic_load_explicit(&s->ready,memory_order_acquire))return -2;
 uint32_t lo=0,hi=s->count;while(lo<hi){uint32_t mid=lo+(hi-lo)/2;if(s->entry[mid].id<id)lo=mid+1;else hi=mid;}if(lo>=s->count||s->entry[lo].id!=id)return -2;
 if((flags&O_ACCMODE)!=O_RDONLY||flags&(O_CREAT|O_TRUNC|O_APPEND|O_DIRECTORY)){errno=EROFS;return -1;}
 char n[16];output_name(n,lo);struct stat st;int fd=safe_at(s->stage,n,false,&st);if(fd<0||!same(&s->entry[lo].st,&st)||(st.st_mode&0222)){if(fd>=0)close(fd);atomic_store(&s->failed,true);errno=EIO;return -1;}if(actual)atomic_fetch_add(&s->reads,1);return fd;
}
int usm_shards_open(USMShardStore*s,uint32_t id,int flags){return staged_open(s,id,flags,true);}
int usm_shards_probe(USMShardStore*s,uint32_t id,int flags){return staged_open(s,id,flags,false);}
bool usm_shards_failed(const USMShardStore*s){return s&&atomic_load(&s->failed);}
uint32_t usm_shards_successful_reads(const USMShardStore*s){return s?atomic_load(&s->reads):0;}
void usm_shards_close_store(USMShardStore*s){if(!s)return;close_stage(s);if(s->resources>=0)close(s->resources);if(s->cache>=0)close(s->cache);if(s->root>=0)close(s->root);free(s);}
