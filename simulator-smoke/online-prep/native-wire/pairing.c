#include "pairing.h"
#include <string.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#endif
static bool nz(const void*v,size_t n){const uint8_t*p=v;unsigned a=0;while(n--)a|=*p++;return a!=0;}
static bool eq(const void*a,const void*b,size_t n){const uint8_t*x=a,*y=b;unsigned d=0;while(n--)d|=*x++^*y++;return d==0;}
static bool endpoint_eq(DuoEndpoint a,DuoEndpoint b){return a.ipv4==b.ipv4&&a.port==b.port;}
static bool lan_ip(uint32_t a){return (a>>24)==10||(a>>20)==0xac1||(a>>16)==0xc0a8||a==0x7f000001u;}
static uint32_t ip4(const uint8_t*x){return ((uint32_t)x[0]<<24)|((uint32_t)x[1]<<16)|((uint32_t)x[2]<<8)|x[3];}
bool duo_invite_valid(const DuoInvite*v){return v&&v->port>=1024&&lan_ip(ip4(v->ip))&&nz(v->room,16)&&nz(v->key,32);}
static const char abc[]="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
bool duo_invite_encode(const DuoInvite*v,char out[DUO_INVITE_TEXT]){
 if(!duo_invite_valid(v)||!out)return false;
 uint8_t b[54];memcpy(b,v->ip,4);b[4]=v->port>>8;b[5]=v->port&255;memcpy(b+6,v->room,16);memcpy(b+22,v->key,32);
 memcpy(out,"USMD1-",6);unsigned j=6;for(unsigned i=0;i<54;i+=3){uint32_t x=((uint32_t)b[i]<<16)|((uint32_t)b[i+1]<<8)|b[i+2];for(int k=18;k>=0;k-=6)out[j++]=abc[(x>>k)&63];}out[j]=0;return true;
}
bool duo_invite_decode(const char*s,DuoInvite*out){
 if(!s||!out||strnlen(s,DUO_INVITE_TEXT)!=78||memcmp(s,"USMD1-",6))return false;
 uint8_t b[54];unsigned j=0;for(unsigned i=6;i<78;i+=4){uint32_t x=0;for(unsigned k=0;k<4;k++){const char*p=strchr(abc,s[i+k]);if(!p||p-abc>=64)return false;x=(x<<6)|(p-abc);}b[j++]=x>>16;b[j++]=x>>8;b[j++]=x;}
 DuoInvite v={0};memcpy(v.ip,b,4);v.port=((uint16_t)b[4]<<8)|b[5];memcpy(v.room,b+6,16);memcpy(v.key,b+22,32);if(!duo_invite_valid(&v))return false;*out=v;return true;
}
static bool mac(const uint8_t key[32],const uint8_t data[56],uint8_t out[32]){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,key,32,data,56,out);return true;
#else
 unsigned n=0;return HMAC(EVP_sha256(),key,32,data,56,out,&n)!=NULL&&n==32;
#endif
}
void duo_pair_clear(DuoPair*p){if(!p)return;volatile uint8_t*q=(volatile uint8_t*)p;for(size_t i=0;i<sizeof *p;i++)q[i]=0;}
bool duo_pair_begin(DuoPair*p,const DuoInvite*i,unsigned role,DuoEndpoint e,const uint8_t nonce[16],uint64_t now){
 if(!p||!duo_invite_valid(i)||role>1||!nonce||!nz(nonce,16)||now>UINT64_MAX-30000)return false;
 if(role==1&&(!lan_ip(e.ipv4)||e.ipv4!=ip4(i->ip)||e.port!=i->port))return false;
 duo_pair_clear(p);p->invite=*i;p->role=role;p->deadline=now+30000;
 if(role==1){p->expected=e;memcpy(p->client,nonce,16);p->phase=DUO_PAIR_HELLO;}
 return true;
}
static bool pack(const DuoPair*p,unsigned type,uint8_t out[88]){
 if(!p||!out)return false;
 uint8_t b[88]={0};
 memcpy(b,"DUP1",4);b[4]=1;b[5]=(uint8_t)type;memcpy(b+8,p->invite.room,16);memcpy(b+24,p->client,16);
 if(type!=DUO_PAIR_HELLO)memcpy(b+40,p->host,16);
 if(!mac(p->invite.key,b,b+56))return false;
 memcpy(out,b,88);return true;
}
bool duo_pair_hello(const DuoPair*p,uint8_t out[88]){
 return p&&p->role==1&&p->phase==DUO_PAIR_HELLO&&!p->pinned&&pack(p,DUO_PAIR_HELLO,out);
}
bool duo_pair_retry(const DuoPair*p,uint8_t out[88]){
 if(!p||p->role!=1||p->pinned)return false;
 return p->phase==DUO_PAIR_HELLO?duo_pair_hello(p,out):p->phase==DUO_PAIR_PROOF&&pack(p,DUO_PAIR_PROOF,out);
}
bool duo_pair_receive(DuoPair*p,DuoEndpoint e,const uint8_t*b,size_t n,const uint8_t fresh[16],uint64_t now,uint8_t out[88]){
 if(!p||!b||!out||n!=88||now>p->deadline||!lan_ip(e.ipv4)||e.port<1024||memcmp(b,"DUP1",4)||b[4]!=1||b[6]||b[7]||!eq(b+8,p->invite.room,16)||!nz(b+24,16))return false;
 uint8_t tag[32];if(!mac(p->invite.key,b,tag)||!eq(tag,b+56,32))return false;
 unsigned type=b[5];
 if(p->role==0){
  if(type==DUO_PAIR_HELLO&&!nz(b+40,16)&&!p->pinned){
   if(p->phase==DUO_PAIR_CHALLENGE&&endpoint_eq(e,p->expected)&&eq(b+24,p->client,16))return pack(p,DUO_PAIR_CHALLENGE,out);
   if(p->phase||!fresh||!nz(fresh,16))return false;
   p->expected=e;memcpy(p->client,b+24,16);memcpy(p->host,fresh,16);p->phase=DUO_PAIR_CHALLENGE;return pack(p,DUO_PAIR_CHALLENGE,out);
  }
  if(type==DUO_PAIR_PROOF&&(p->phase==DUO_PAIR_CHALLENGE||p->phase==DUO_PAIR_ACK)&&endpoint_eq(e,p->expected)&&eq(b+24,p->client,16)&&eq(b+40,p->host,16)){
   p->pinned=true;p->phase=DUO_PAIR_ACK;return pack(p,DUO_PAIR_ACK,out);
  }
 }else if(p->role==1&&endpoint_eq(e,p->expected)&&eq(b+24,p->client,16)){
  if(type==DUO_PAIR_CHALLENGE&&(p->phase==DUO_PAIR_HELLO||p->phase==DUO_PAIR_PROOF)&&nz(b+40,16)){
   if(p->phase==DUO_PAIR_PROOF&&!eq(b+40,p->host,16))return false;
   memcpy(p->host,b+40,16);p->phase=DUO_PAIR_PROOF;return pack(p,DUO_PAIR_PROOF,out);
  }
  if(type==DUO_PAIR_ACK&&p->phase==DUO_PAIR_PROOF&&eq(b+40,p->host,16)){p->pinned=true;p->phase=DUO_PAIR_ACK;return false;}
 }
 return false;
}
