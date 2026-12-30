#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <openssl/evp.h>
#include <openssl/rsa.h>
#include "usm_update.h"
#include "update_store.h"
#include <stdlib.h>
#include <unistd.h>
static bool verify(const uint8_t*p,size_t n,const uint8_t*s,size_t z,void*k){
 EVP_MD_CTX*c=EVP_MD_CTX_new();int rc=EVP_DigestVerifyInit(c,NULL,EVP_sha256(),NULL,k)==1&&EVP_DigestVerify(c,s,z,p,n)==1;EVP_MD_CTX_free(c);return rc;
}
static void put(uint8_t*p,uint32_t x){for(unsigned i=0;i<4;i++)p[i]=x>>(8*i);}
static size_t pack(EVP_PKEY*k,uint8_t*p,uint32_t abi,uint32_t version,uint32_t id,const char*d,size_t n){
 memcpy(p,"USMDATA2",8);put(p+8,abi);put(p+12,version);put(p+16,1);put(p+20,id);put(p+24,n);memcpy(p+28,d,n);size_t sig=256;EVP_MD_CTX*c=EVP_MD_CTX_new();assert(EVP_DigestSignInit(c,NULL,EVP_sha256(),NULL,k)==1);assert(EVP_DigestSign(c,p+28+n,&sig,p,28+n)==1&&sig==256);EVP_MD_CTX_free(c);return 28+n+sig;
}
int main(int argc,char**argv){
 assert(argc==2);
 EVP_PKEY_CTX*c=EVP_PKEY_CTX_new_id(EVP_PKEY_RSA,NULL);assert(c);assert(EVP_PKEY_keygen_init(c)==1);assert(EVP_PKEY_CTX_set_rsa_keygen_bits(c,2048)==1);EVP_PKEY*k=NULL;assert(EVP_PKEY_keygen(c,&k)==1);EVP_PKEY_CTX_free(c);
 uint8_t p[1024];USMUpdateView v;char opacity[4]={100,0,0,0};size_t n=pack(k,p,9,10,4,opacity,4);
 assert(usm_update_parse(p,n,9,verify,k,&v)&&v.version==10&&v.settings.value[4]==100&&!v.module.length);
 assert(!usm_update_parse(p,n,10,verify,k,&v));
 for(size_t i=0;i<n;i++){p[i]^=1;assert(!usm_update_parse(p,n,9,verify,k,&v));p[i]^=1;}
 for(size_t i=0;i<n;i++)assert(!usm_update_parse(p,i,9,verify,k,&v));
 opacity[0]=101;n=pack(k,p,9,11,4,opacity,4);assert(!usm_update_parse(p,n,9,verify,k,&v)&&!v.version);
 opacity[0]=100;n=pack(k,p,10,11,4,opacity,4);assert(!usm_update_parse(p,n,9,verify,k,&v));
 const char*valid="return {abi=1,camera=function() return 0,0 end}";
 n=pack(k,p,9,11,9,valid,strlen(valid));assert(usm_update_parse(p,n,9,verify,k,&v)&&v.module.length==strlen(valid));
 n=pack(k,p,9,11,9,"\033Lua",4);assert(!usm_update_parse(p,n,9,verify,k,&v)&&!v.module.length);
 n=pack(k,p,9,11,9,"\xc0\x80",2);assert(!usm_update_parse(p,n,9,verify,k,&v));
 n=pack(k,p,9,11,9,"\0",1);assert(!usm_update_parse(p,n,9,verify,k,&v));
 n=pack(k,p,9,11,200,"unknown",7);assert(!usm_update_parse(p,n,9,verify,k,&v));
 /* Actual R11 policy records, not part of the old configuration releases. */
 char control[20]={'M','C','T','1',1,0,0,0,19,0,19,0,31,0,180,0,1,0,0,0};
 n=pack(k,p,9,11,18,control,sizeof control);assert(usm_update_parse(p,n,9,verify,k,&v)&&v.control_present&&v.control.hold_ms==180);
 control[8]=0;n=pack(k,p,9,11,18,control,sizeof control);assert(!usm_update_parse(p,n,9,verify,k,&v)&&!v.control_present);
 char title[16]={'T','T','H','1',1,0,0,0,6,0,0,0,100,0,80,0};
 n=pack(k,p,9,11,20,title,sizeof title);assert(usm_update_parse(p,n,9,verify,k,&v)&&v.title_theme_present&&v.title_theme.font_percent==100);
 title[12]=116;n=pack(k,p,9,11,20,title,sizeof title);assert(!usm_update_parse(p,n,9,verify,k,&v)&&!v.title_theme_present);
 puts("PASS R11 signed control and title-theme records, invalid mandatory controls and font range rejected");

 char dir[1024];assert(snprintf(dir,sizeof dir,"%s/store-XXXXXX",argv[1])<(int)sizeof dir);assert(mkdtemp(dir));USMUpdateStore store;
 assert(usm_update_store_open(&store,dir,9,verify,k));
 n=pack(k,p,9,10,4,opacity,4);
 assert(usm_update_store_check_stage(&store,p,n)==1);assert(usm_update_store_check_stage(&store,p,n)==1);
 usm_update_store_close(&store);
 assert(usm_update_store_open(&store,dir,9,verify,k)&&store.candidate&&store.selected.version==10);
 assert(usm_update_store_boot_good(&store));usm_update_store_close(&store);
 assert(usm_update_store_open(&store,dir,9,verify,k)&&!store.candidate&&store.selected.version==10);
 assert(usm_update_store_check_stage(&store,p,n)==2);
 n=pack(k,p,9,11,9,valid,strlen(valid));assert(usm_update_store_check_stage(&store,p,n)==1);usm_update_store_close(&store);
 assert(usm_update_store_open(&store,dir,9,verify,k)&&store.candidate&&store.selected.version==11);
 usm_update_store_close(&store); // simulate crash before title confirmation
 assert(usm_update_store_open(&store,dir,9,verify,k)&&!store.candidate&&store.selected.version==10);
 assert(usm_update_store_check_stage(&store,p,n)==0);usm_update_store_close(&store);
 const char*names[]={"high","active","previous","pending","attempt","rollback"};
 for(unsigned i=0;i<sizeof names/sizeof names[0];i++){char path[1100];snprintf(path,sizeof path,"%s/%s",dir,names[i]);unlink(path);}assert(rmdir(dir)==0);
 puts("PASS store staging, same-pending/current distinction, commit, aborted boot rollback, failed-version replay rejection");
 EVP_PKEY_free(k);puts("PASS real ephemeral RSA2048, v10 ABI9 opacity, high-water, all-byte mutation/truncation, incompatible ABI, typed text module and invalid binary/UTF8/ID");
}
