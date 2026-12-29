#include "p114_ramkey.h"
typedef struct{uint32_t h[8];uint8_t b[64];unsigned used;uint64_t total;} SHA;
static const uint32_t K[64]={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2};
static uint32_t R(uint32_t x,unsigned n){return (x>>n)|(x<<(32-n));}
static void block(SHA*s){
 /* Circular SHA-256 message schedule, 16 words instead of 64. */
 uint32_t w[16];for(unsigned i=0;i<16;i++){const uint8_t*p=s->b+4*i;w[i]=((uint32_t)p[0]<<24)|((uint32_t)p[1]<<16)|((uint32_t)p[2]<<8)|p[3];}
 uint32_t a=s->h[0],b=s->h[1],c=s->h[2],d=s->h[3],e=s->h[4],f=s->h[5],g=s->h[6],h=s->h[7];
 for(unsigned i=0;i<64;i++){unsigned j=i&15u;if(i>=16){uint32_t x=w[(i-15)&15u],y=w[(i-2)&15u];w[j]+=(R(x,7)^R(x,18)^(x>>3))+w[(i-7)&15u]+(R(y,17)^R(y,19)^(y>>10));}uint32_t t1=h+(R(e,6)^R(e,11)^R(e,25))+((e&f)^((~e)&g))+K[i]+w[j];uint32_t t2=(R(a,2)^R(a,13)^R(a,22))+((a&b)^(a&c)^(b&c));h=g;g=f;f=e;e=d+t1;d=c;c=b;b=a;a=t1+t2;}
 s->h[0]+=a;s->h[1]+=b;s->h[2]+=c;s->h[3]+=d;s->h[4]+=e;s->h[5]+=f;s->h[6]+=g;s->h[7]+=h;p114_wipe(w,sizeof w);
}
static void begin(SHA*s){*s=(SHA){.h={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}};}
static void feed(SHA*s,const uint8_t*p,size_t n){s->total+=(uint64_t)n;while(n--){s->b[s->used++]=*p++;if(s->used==64){block(s);s->used=0;}}}
static void end(SHA*s,uint8_t out[32]){
 uint64_t bits=s->total*8;s->b[s->used++]=0x80;
 if(s->used>56){while(s->used<64)s->b[s->used++]=0;block(s);s->used=0;}
 while(s->used<56)s->b[s->used++]=0;
 for(unsigned i=0;i<8;i++)s->b[63-i]=(uint8_t)(bits>>(8*i));
 block(s);
 for(unsigned i=0;i<8;i++)for(unsigned j=0;j<4;j++)out[i*4+j]=(uint8_t)(s->h[i]>>(24-8*j));
 p114_wipe(s,sizeof *s);
}
bool p114_hmac_sha256(const uint8_t*k,size_t kn,const uint8_t*p,size_t n,uint8_t out[32]){
 if(!out)return false;
 if((!k&&kn)||(!p&&n)||(uint64_t)kn>UINT64_MAX/8||(uint64_t)n>UINT64_MAX/8-64){p114_wipe(out,32);return false;}
 SHA s;uint8_t pad[64]={0},inner[32];if(kn>64){begin(&s);feed(&s,k,kn);end(&s,pad);}else for(size_t i=0;i<kn;i++)pad[i]=k[i];
 for(unsigned i=0;i<64;i++)pad[i]^=0x36;
 begin(&s);feed(&s,pad,64);feed(&s,p,n);end(&s,inner);
 for(unsigned i=0;i<64;i++)pad[i]^=(0x36^0x5c);
 begin(&s);feed(&s,pad,64);feed(&s,inner,32);end(&s,out);p114_wipe(inner,32);p114_wipe(pad,64);return true;
}
