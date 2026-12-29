#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1 /* O_NOFOLLOW and mkdtemp in the Apple SDK */
#else
#define _POSIX_C_SOURCE 200809L
#endif
#include "session_paths.h"
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>
#undef open
#undef close
#undef read
#undef write
#undef stat
#undef mkdir
#undef fopen
#undef malloc
#undef free
/* Immutable published strings until app restart, bounded to 64 sessions. */
static char roots[64][512];static unsigned roots_used;
static bool secure_dir(const char*p){struct stat st;if(lstat(p,&st)==0)return S_ISDIR(st.st_mode)&&!S_ISLNK(st.st_mode);if(errno!=ENOENT||mkdir(p,0700))return false;return lstat(p,&st)==0&&S_ISDIR(st.st_mode)&&!S_ISLNK(st.st_mode);}
static bool join(char*out,size_t n,const char*a,const char*b){int k=snprintf(out,n,"%s/%s",a,b);return k>=0&&(size_t)k<n;}
static bool copy_config(const char*from,const char*to,const char*name){char a[1024],b[1024];if(!join(a,sizeof a,from,name)||!join(b,sizeof b,to,name))return false;int f=open(a,O_RDONLY|O_NOFOLLOW);if(f<0)return errno==ENOENT;struct stat st;if(fstat(f,&st)||!S_ISREG(st.st_mode)||st.st_size<0||st.st_size>65536){close(f);return false;}int g=open(b,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);if(g<0){close(f);return false;}unsigned char buf[4096];bool ok=true;ssize_t n;while((n=read(f,buf,sizeof buf))!=0){if(n<0){if(errno==EINTR)continue;ok=false;break;}ssize_t at=0;while(at<n){ssize_t k=write(g,buf+at,(size_t)(n-at));if(k<0&&errno==EINTR)continue;if(k<=0){ok=false;break;}at+=k;}if(!ok)break;}if(close(f))ok=false;if(fsync(g))ok=false;if(close(g))ok=false;return ok;}
bool usm_free_prepare_path(const char*campaign){if(roots_used>=64||!campaign||campaign[0]!='/'||strlen(campaign)>=400||strstr(campaign,"/../")||strstr(campaign,"/./"))return false;char base[512],fresh[512],p[1024];snprintf(base,sizeof base,"%s",campaign);char*slash=strrchr(base,'/');if(!slash||slash==base||!slash[1])return false;*slash=0;if(!join(p,sizeof p,base,"USMFreeRoam")||!secure_dir(p)||!join(fresh,sizeof fresh,p,"session-XXXXXX")||!mkdtemp(fresh))return false;
 const char*dirs[]={"Activision","Activision/Ultimate Spider-Man","Activision/Ultimate Spider-Man/Save","shadercache"};for(unsigned i=0;i<sizeof dirs/sizeof *dirs;i++)if(!join(p,sizeof p,fresh,dirs[i])||!secure_dir(p))return false;
 /* Only platform preferences, never registry.txt, Save0/1/2 or profile files. */
 const char*cfg[]={"settings.ini","resolution.txt","hud_ar.txt","hud_fix.txt","language.txt","culling.txt","anim_half.txt","smoke.txt","texture_max.txt","prompt_style.txt","shader_precision.txt","gl_cache.txt","skip_movies.txt"};for(unsigned i=0;i<sizeof cfg/sizeof *cfg;i++)if(!copy_config(campaign,fresh,cfg[i]))return false;
 snprintf(roots[roots_used],sizeof roots[0],"%s",fresh);roots_used++;return true;}
const char*usm_free_prepared_path(void){return roots_used?roots[roots_used-1]:NULL;}
