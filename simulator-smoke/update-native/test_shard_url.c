#include "shard_url.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 const char*h="https://updates.example.test/releases/game.usmpatch";
 const char*d="abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789";
 char b[2200];assert(usm_shard_url(h,d,b,sizeof b));assert(!strcmp(b,"https://updates.example.test/releases/blobs/abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789.bin"));
 const char*bad[]={"http://a.test/p","https://a.test:80/p","https://a.test:4430/p","https://user@a.test/p","https://a.test/p?secret=1","https://a.test/p#r","https://a.test/p/%2e%2e/q","https://a.test/p/../q","https://a.test//q","https://a.test/p/","https://a..test/p","https://a.test\\host/p","https://[::1]/p","https://a.test","https:///p"};
 for(unsigned i=0;i<sizeof bad/sizeof *bad;i++){assert(!usm_shard_url(bad[i],d,b,sizeof b));assert(!usm_shard_endpoint_matches(h,bad[i]));}
 assert(usm_shard_endpoint_matches(h,h));assert(!usm_shard_endpoint_matches(h,"https://updates.example.test/releases/different.usmpatch"));
 assert(!usm_shard_url(h,"../../inject",b,sizeof b));assert(!usm_shard_url(h,d,b,10));assert(usm_shard_url("https://a.test:443/p",d,b,sizeof b));
 puts("PASS URL endpoint and fixed digest route positive and negative fixtures");
}
