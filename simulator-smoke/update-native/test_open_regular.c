#define USM_FORCE_PORTABLE_OPEN 1
#include <update_store.c>
#include <assert.h>
int main(void){
 char d[]="/tmp/usm-open-XXXXXX";assert(mkdtemp(d));char p[1024],s[1024],f[1024];snprintf(p,sizeof p,"%s/a",d);snprintf(s,sizeof s,"%s/link",d);snprintf(f,sizeof f,"%s/fifo",d);int fd=open(p,O_WRONLY|O_CREAT|O_EXCL,0600);assert(fd>=0&&write(fd,"a",1)==1);close(fd);assert(symlink(p,s)==0&&mkfifo(f,0600)==0);struct stat st;fd=open_regular(p,&st);assert(fd>=0&&st.st_size==1);close(fd);assert(open_regular(s,&st)<0&&open_regular(f,&st)<0&&open_regular(d,&st)<0);unlink(s);unlink(f);unlink(p);rmdir(d);puts("Portable regular-open: regular allowed; symlink, FIFO, directory rejected");}
