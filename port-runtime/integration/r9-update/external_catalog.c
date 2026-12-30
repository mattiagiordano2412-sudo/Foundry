#define _POSIX_C_SOURCE 200809L
#include "external_catalog.h"
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>
#include <dirent.h>
#include <stdio.h>
#define MAXPATH 240
static struct {char name[MAXPATH+1];uint64_t size;} items[USM_RELEASE_MAX_ASSETS];
static uint8_t pin[32];static uint32_t count;
static char reserved_paths[USM_RELEASE_RESERVED_BANKS*USM_RELEASE_RESERVED_PER_BANK][64];
static USMShardStore *active;
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static bool prefix(const char*p,const char*s){return !strncmp(p,s,strlen(s));}
static bool suffix(const char*p,const char*s){size_t a=strlen(p),b=strlen(s);return a>=b&&!strcmp(p+a-b,s);}
static bool valid(const char*p){
 if(!((prefix(p,"Data/packs/pc/")&&suffix(p,".PCPACK"))||(prefix(p,"Data/packs/")&&(suffix(p,".dat")||suffix(p,".PAK")))||(prefix(p,"Data/Sound/pc/")&&suffix(p,".WBK"))))return false;
 for(const char*s=p,*b=p;;s++){char c=*s;if(!c||c=='/'){if(s==b||*b=='.'||s[-1]=='.')return false;if(!c)break;b=s+1;}else if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'||c=='-'||c=='.'))return false;}
 return true;
}
static bool folded(const char*a,const char*b){while(*a&&*b){unsigned x=*a++,y=*b++;if(x>=65&&x<=90)x+=32;if(y>=65&&y<=90)y+=32;if(x!=y)return false;}return *a==*b;}
/* Fixed namespace. New slots do not alter original numeric IDs.
 * Bank order is a permanent REL02 compatibility contract. */
static const struct {const char*prefix,*suffix;} banks[]={
 {"Data/packs/pc/DEXUSR_MISSION_",".PCPACK"},
 {"Data/packs/pc/DEXUSR_MAP_",".PCPACK"},
 {"Data/packs/pc/DEXUSR_UI_",".PCPACK"},
 {"Data/packs/pc/DEXUSR_ASSET_",".PCPACK"},
 {"Data/packs/DEXUSR_ASSET_",".dat"},
 {"Data/packs/DEXUSR_ASSET_",".PAK"},
 {"Data/Sound/pc/DEXUSR_ASSET_",".WBK"}
};
_Static_assert(sizeof banks/sizeof *banks==USM_RELEASE_RESERVED_BANKS,"bank count");
bool usm_catalog_reserved_path(uint32_t id,char*out,size_t cap){
 if(!out||!cap||!usm_release_reserved(id))return false;
 uint32_t i=id-USM_RELEASE_RESERVED_FIRST;
 int n=snprintf(out,cap,"%s%04u%s",banks[i/USM_RELEASE_RESERVED_PER_BANK].prefix,(i%USM_RELEASE_RESERVED_PER_BANK)+1,banks[i/USM_RELEASE_RESERVED_PER_BANK].suffix);
 return n>0&&(size_t)n<cap;
}
static bool fold_prefix(const char*a,const char*b,size_t n){for(size_t i=0;i<n;i++){unsigned x=a[i],y=b[i];if(x>='A'&&x<='Z')x+=32;if(y>='A'&&y<='Z')y+=32;if(x!=y)return false;}return true;}
static uint32_t reserved_lookup(const char*p){
 size_t len=strlen(p);
 for(uint32_t i=0;i<USM_RELEASE_RESERVED_BANKS;i++){
  size_t pre=strlen(banks[i].prefix),suf=strlen(banks[i].suffix);
  if(len!=pre+4+suf||!fold_prefix(p,banks[i].prefix,pre)||!folded(p+pre+4,banks[i].suffix))continue;
  unsigned v=0;for(size_t j=0;j<4;j++){unsigned c=p[pre+j];if(c<'0'||c>'9'){v=0;break;}v=v*10+c-'0';}
  if(v&&v<=USM_RELEASE_RESERVED_PER_BANK)return USM_RELEASE_RESERVED_FIRST+i*USM_RELEASE_RESERVED_PER_BANK+v-1;
 }
 return 0;
}
bool usm_catalog_install(const uint8_t*p,size_t n){
 if(count||!p||n<44||memcmp(p,"USMCAT01",8))return false;
 uint32_t c=rd(p+40);if(!c||c>USM_RELEASE_MAX_ASSETS)return false;
 size_t a=44;
 for(uint32_t i=0;i<c;i++){if(n-a<12)return false;uint32_t z=rd(p+a);uint64_t len=rd(p+a+4)|(uint64_t)rd(p+a+8)<<32;a+=12;if(!z||z>MAXPATH||z>n-a||!len||len>USM_RELEASE_MAX_ASSET||memchr(p+a,0,z))return false;memcpy(items[i].name,p+a,z);items[i].name[z]=0;a+=z;items[i].size=len;
 if(!valid(items[i].name)||reserved_lookup(items[i].name)||(i&&strcmp(items[i-1].name,items[i].name)>=0))return false;
 for(uint32_t j=0;j<i;j++)if(folded(items[j].name,items[i].name))return false;}
 if(a!=n)return false;
 for(unsigned i=0;i<sizeof reserved_paths/sizeof *reserved_paths;i++)if(!usm_catalog_reserved_path(USM_RELEASE_RESERVED_FIRST+i,reserved_paths[i],sizeof reserved_paths[i]))return false;
 memcpy(pin,p+8,32);count=c;return true;
}
const uint8_t*usm_catalog_build_pin(void){return count?pin:NULL;}
bool usm_catalog_allowed(uint32_t id,void*unused){(void)unused;return count&&((id&&id<=count)||usm_release_reserved(id));}
const char*usm_catalog_path(uint32_t id){if(!usm_catalog_allowed(id,NULL))return NULL;return usm_release_reserved(id)?reserved_paths[id-USM_RELEASE_RESERVED_FIRST]:items[id-1].name;}
uint32_t usm_catalog_lookup(const char*p){if(!p||strncmp(p,"romfs:/",7))return 0;p+=7;while(*p=='/')p++;uint32_t reserved=reserved_lookup(p);if(count&&reserved)return reserved;for(uint32_t i=0;i<count;i++)if(folded(p,items[i].name))return i+1;return 0;}
static int safe_at(int base,const char*n,bool dir){
 struct stat before,after;if(fstatat(base,n,&before,AT_SYMLINK_NOFOLLOW))return -1;if(dir?!S_ISDIR(before.st_mode):!S_ISREG(before.st_mode))return -1;
 int flags=O_RDONLY|O_NONBLOCK|(dir?O_DIRECTORY:0);
#ifdef O_NOFOLLOW
 flags|=O_NOFOLLOW;
#endif
 int fd=openat(base,n,flags);if(fd<0)return -1;
 if(fstat(fd,&after)||before.st_dev!=after.st_dev||before.st_ino!=after.st_ino||(!dir&&after.st_nlink!=1)){close(fd);return -1;}return fd;
}
/* Directory alias audit: parent must contain exactly canonical spelling, final absent
 * must have no case alias, symlink, FIFO, or ordinary file. Symlinks never dereferenced. */
static bool dir_alias(int at,const char*leaf,bool want_absent){
 int scan=openat(at,".",O_RDONLY|O_DIRECTORY);if(scan<0)return false;DIR*d=fdopendir(scan);if(!d){close(scan);return false;}
 struct dirent*e;unsigned matches=0;bool exact=false;int err=0;
 for(;;){errno=0;e=readdir(d);if(!e){err=errno;break;}if(folded(e->d_name,leaf)){matches++;if(!strcmp(e->d_name,leaf))exact=true;}}
 closedir(d);return !err&&(want_absent?matches==0:matches==1&&exact);
}
static bool reserved_absent(int at,uint32_t id){
 char p[MAXPATH+1];if(!usm_catalog_reserved_path(id,p,sizeof p))return false;
 int fd=dup(at);if(fd<0)return false;char*b=p,*s;
 while((s=strchr(b,'/'))){*s=0;if(!dir_alias(fd,b,false)){close(fd);return false;}int next=safe_at(fd,b,true);close(fd);if(next<0)return false;fd=next;b=s+1;}
 bool absent=dir_alias(fd,b,true);struct stat st;
 if(!fstatat(fd,b,&st,AT_SYMLINK_NOFOLLOW)||errno!=ENOENT)absent=false;
 close(fd);return absent;
}
int usm_catalog_open_original(void*ctx,uint32_t id){
 if(!ctx||!usm_catalog_allowed(id,NULL))return -1;
 struct stat before,after;if(lstat((const char*)ctx,&before)||!S_ISDIR(before.st_mode))return -1;
 int at=open((const char*)ctx,O_RDONLY|O_DIRECTORY);if(at<0)return -1;
 if(fstat(at,&after)||before.st_dev!=after.st_dev||before.st_ino!=after.st_ino){close(at);return -1;}
 if(usm_release_reserved(id)){bool absent=reserved_absent(at,id);close(at);return absent?USM_SHARD_ORIGINAL_ABSENT:-1;}
 char p[MAXPATH+1];strcpy(p,items[id-1].name);char*b=p,*s;
 while((s=strchr(b,'/'))){*s=0;int next=safe_at(at,b,true);close(at);if(next<0)return -1;at=next;b=s+1;}
 int f=safe_at(at,b,false);close(at);struct stat st;if(f<0||fstat(f,&st)||(uint64_t)st.st_size!=items[id-1].size){if(f>=0)close(f);return -1;}return f;
}
bool usm_external_fetch_ex(const USMReleaseManifest*m,const char*root,USMExternalFetch fetch,USMExternalProgress progress,void*ctx){
 if(!m||!m->version||!fetch||!root)return false;
 USMShardStore*s=usm_shards_open_ingestion(root);if(!s)return false;bool ok=true;uint64_t verified=0;
 if(progress&&!progress(ctx,0,m->total_shards,0,m->blob_count))ok=false;
 for(uint32_t i=0;ok&&i<m->blob_count;i++){
  USMReleaseBlob b;char sha[65];int fd=-1;if(!usm_release_blob(m,i,&b)){ok=false;break;}
  if(!usm_shards_has_blob(s,m,i)){
   usm_shards_blob_hex(&b,sha);
   if(!fetch(ctx,sha,b.size,&fd)||fd<0||!usm_shards_import(s,m,i,fd))ok=false;
   if(fd>=0)close(fd);
  }
  if(!ok)break;
  verified+=b.size;
  if(progress&&!progress(ctx,verified,m->total_shards,i+1,m->blob_count))ok=false;
 }
 usm_shards_close_store(s);return ok&&verified==m->total_shards;
}
bool usm_external_fetch(const USMReleaseManifest*m,const char*root,USMExternalFetch fetch,void*ctx){return usm_external_fetch_ex(m,root,fetch,NULL,ctx);}
void usm_external_close(void){if(active)usm_shards_close_store(active);active=NULL;}
bool usm_external_prestart(const USMReleaseManifest*m,const char*game,const char*root){return usm_external_prestart_scripts(m,game,root,NULL);}
bool usm_external_prestart_scripts(const USMReleaseManifest*m,const char*game,const char*root,const USMScriptSet*scripts){
 if(active)return false;
 if(!m||!m->version)return true;
 active=usm_shards_open_store(root);if(!active)return false;
 if(!usm_shards_prepare_scripts(active,m,usm_catalog_open_original,(void*)game,scripts)){usm_external_close();return false;}return true;
}
bool usm_external_failed(void){return active&&usm_shards_failed(active);}
int usm_external_open(const char*p,int flags){uint32_t id=usm_catalog_lookup(p);return active&&id?usm_shards_open(active,id,flags):-2;}
int usm_external_probe(const char*p,int flags){uint32_t id=usm_catalog_lookup(p);return active&&id?usm_shards_probe(active,id,flags):-2;}

bool usm_external_ready(const USMReleaseManifest*m,const char*game,const char*root){return usm_external_ready_scripts(m,game,root,NULL);}
bool usm_external_ready_scripts(const USMReleaseManifest*m,const char*game,const char*root,const USMScriptSet*scripts){
 if(!m||!m->version)return true;
 USMShardStore*s=usm_shards_open_ingestion(root);if(!s)return false;
 /* Detached preflight, never clears live resources. */
 bool ok=usm_shards_ready(s,m,usm_catalog_open_original,(void*)game)&&usm_shards_prepare_scripts(s,m,usm_catalog_open_original,(void*)game,scripts);usm_shards_close_store(s);return ok;
}
