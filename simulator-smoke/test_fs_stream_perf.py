"""Exercise actual resolver on a synthetic 805-file mixed-case asset tree."""
from pathlib import Path
import subprocess,tempfile,time
root=Path(__file__).resolve().parents[1]
s=(root/'upstream/src/android/util.c').read_text();n=(root/'ios-runtime-draft/util.c').read_text()
pre='''#define _DEFAULT_SOURCE\n#include <assert.h>\n#include <dirent.h>\n#include <stdio.h>\n#include <stdlib.h>\n#include <string.h>\n#include <strings.h>\n#include <sys/stat.h>\n#include <unistd.h>\n#include <pthread.h>\n#include <time.h>\nstatic unsigned scans; static DIR*count_open(const char*p){scans++;return opendir(p);}\n#define opendir count_open\n'''
main='''int main(int argc,char**argv){assert(argc==2);assert(chdir(argv[1])==0);char name[512],wanted[512];unsigned cold=0,hot=0;int insensitive=access("romfs:/data/chunk0000.bnk",F_OK)==0;struct timespec t,e;clock_gettime(CLOCK_MONOTONIC,&t);for(unsigned pass=0;pass<5;pass++){scans=0;for(int i=0;i<805;i++){snprintf(name,sizeof name,"romfs:/data/chunk%04d.bnk",i);snprintf(wanted,sizeof wanted,"romfs:/Data/Chunk%04d.BNK",i);resolve_romfs_case(name);if(insensitive){struct stat a,b;assert(!stat(name,&a)&&!stat(wanted,&b)&&a.st_dev==b.st_dev&&a.st_ino==b.st_ino);}else assert(!strcmp(name,wanted));}if(!pass)cold=scans;else hot+=scans;}clock_gettime(CLOCK_MONOTONIC,&e);printf("cold opendir=%u, 4 hot passes opendir=%u, elapsed=%.3f ms\\n",cold,hot,1000.0*(e.tv_sec-t.tv_sec)+1e-6*(e.tv_nsec-t.tv_nsec));strcpy(name,"romfs:/data/missing.bnk");resolve_romfs_case(name);assert(!strcmp(name,"romfs:/data/missing.bnk"));FILE*f=fopen("romfs:/Data/Missing.BNK","wb");assert(f);fclose(f);resolve_romfs_case(name);if(insensitive)assert(access(name,F_OK)==0);else assert(!strcmp(name,"romfs:/Data/Missing.BNK"));unlink(name);strcpy(name,"save:/don't-touch");resolve_romfs_case(name);assert(!strcmp(name,"save:/don't-touch"));}\n'''
with tempfile.TemporaryDirectory() as d:
 d=Path(d);data=d/'romfs:/Data';data.mkdir(parents=True)
 for i in range(805):(data/f'Chunk{i:04d}.BNK').touch()
 for label,t in [('baseline',s),('hashed',n)]:
  part=t[t.index('#define CASE_CACHE_SIZE'):t.index('char* gstrdup')];f=d/(label+'.c');f.write_text(pre+part+main);exe=d/label;subprocess.run(['cc','-O2','-pthread',str(f),'-o',str(exe)],check=True);print(label,flush=True);subprocess.run([str(exe),str(d)],check=True)
