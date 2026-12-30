#include "shard_url.h"
#include <string.h>
#include <stdio.h>
static bool token(char c){return(c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='-'||c=='_'||c=='.';}
static bool endpoint(const char*s,const char**last){
 if(!s||strncmp(s,"https://",8)||strlen(s)>2048)return false;
 const char*p=s+8,*slash=strchr(p,'/');if(!slash||slash==p)return false;
 const char*colon=memchr(p,':',(size_t)(slash-p));const char*end=colon?colon:slash;
 if(colon&&(slash-colon!=4||memcmp(colon,":443",4)))return false;
 if(end==p||end-p>253)return false;
 const char*b=p;
 for(const char*i=p;i<=end;i++){
  if(i==end||*i=='.'){if(i==b||i-b>63||*b=='-'||i[-1]=='-')return false;b=i+1;}
  else if(!token(*i)||*i=='_'||*i=='.')return false;
 }
 b=slash+1;*last=slash;
 for(const char*i=b;;i++){char c=*i;
  if(!c||c=='/'){size_t n=(size_t)(i-b);if(!n||(n==1&&b[0]=='.')||(n==2&&b[0]=='.'&&b[1]=='.'))return false;if(!c)break;b=i+1;*last=i;}
  else if(!token(c))return false;
 }
 return true;
}
bool usm_shard_endpoint_matches(const char*c,const char*r){const char*a,*b;return endpoint(c,&a)&&endpoint(r,&b)&&!strcmp(c,r);}
bool usm_shard_url(const char*manifest,const char*digest,char*dest,size_t cap){
 const char*last;if(!dest||!cap||!endpoint(manifest,&last)||!digest||strlen(digest)!=64)return false;
 for(unsigned i=0;i<64;i++){char c=digest[i];if(!((c>='0'&&c<='9')||(c>='a'&&c<='f')))return false;}
 int n=snprintf(dest,cap,"%.*s/blobs/%s.bin",(int)(last-manifest),manifest,digest);return n>0&&(size_t)n<cap;
}
