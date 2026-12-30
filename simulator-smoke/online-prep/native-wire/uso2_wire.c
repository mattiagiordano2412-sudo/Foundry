#include "uso2_wire.h"
#include <math.h>
#include <string.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#endif
static void u16(uint8_t*p,uint16_t v){p[0]=(uint8_t)(v>>8);p[1]=(uint8_t)v;}
static void u32(uint8_t*p,uint32_t v){p[0]=(uint8_t)(v>>24);p[1]=(uint8_t)(v>>16);p[2]=(uint8_t)(v>>8);p[3]=(uint8_t)v;}
static uint16_t g16(const uint8_t*p){return (uint16_t)(((uint16_t)p[0]<<8)|p[1]);}
static uint32_t g32(const uint8_t*p){return ((uint32_t)p[0]<<24)|((uint32_t)p[1]<<16)|((uint32_t)p[2]<<8)|p[3];}
static void putf(uint8_t*p,float f){uint32_t b;memcpy(&b,&f,4);u32(p,b);}
static float getf(const uint8_t*p){uint32_t b=g32(p);float f;memcpy(&f,&b,4);return f;}
static bool auth(const uint8_t key[32],const uint8_t*b,uint8_t out[32]){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,key,32,b,128,out);return true;
#else
 unsigned n=0;return HMAC(EVP_sha256(),key,32,b,128,out,&n)!=NULL&&n==32;
#endif
}
static bool constant_eq(const uint8_t*a,const uint8_t*b,size_t n){unsigned d=0;for(size_t i=0;i<n;i++)d|=a[i]^b[i];return d==0;}
bool uso2_newer(uint32_t a,uint32_t b,bool seen){uint32_t d=a-b;return !seen||(d&&d<0x80000000u);}
bool uso2_name_valid(const char n[32]){
 if(!n)return false;
 unsigned len=0,letters=0;
 while(len<32&&n[len]){
  unsigned char c=(unsigned char)n[len];bool alnum=(c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9');
  if(!alnum&&c!=' '&&c!='_'&&c!='-')return false;
  letters+=alnum;len++;
 }
 if(!len||len>20||!letters||n[0]==' '||n[len-1]==' ')return false;
 for(unsigned i=len;i<32;i++)if(n[i])return false;
 return true;
}
static bool finite3(const float v[3]){return isfinite(v[0])&&isfinite(v[1])&&isfinite(v[2]);}
static bool zero3(const float v[3]){return !v[0]&&!v[1]&&!v[2];}
static bool bounded3(const float v[3]){return finite3(v)&&fabsf(v[0])<=100000&&fabsf(v[1])<=100000&&fabsf(v[2])<=100000;}
static bool web_valid(const float a[3],const float p[3],bool enabled){
 if(!bounded3(a))return false;
 if(!enabled)return zero3(a);
 double d=0;for(unsigned i=0;i<3;i++){double x=(double)a[i]-p[i];d+=x*x;}return d<=1000000.;
}
bool uso2_frame_valid(const USO2Frame*f){
 if(!f||f->kind<1||f->kind>3||f->slot>1||f->skin>3||f->world!=USO2_CITY||f->web_mask>3||f->anim>5||!uso2_name_valid(f->name)||!bounded3(f->pos))return false;
 double norm=0;for(unsigned i=0;i<4;i++){if(!isfinite(f->quat[i]))return false;norm+=(double)f->quat[i]*f->quat[i];}
 if(norm<.95||norm>1.05||!isfinite(f->phase)||f->phase<0||f->phase>1||
 !web_valid(f->left_web,f->pos,f->web_mask&1)||!web_valid(f->right_web,f->pos,f->web_mask&2))return false;
 if(f->kind!=USO2_POSE&&(!zero3(f->pos)||f->quat[0]||f->quat[1]||f->quat[2]||f->quat[3]!=1||f->phase||f->anim||f->web_mask))return false;
 return true;
}
bool uso2_encode(const USO2Frame*f,const uint8_t key[32],uint8_t out[USO2_SIZE]){
 if(!key||!out||!uso2_frame_valid(f))return false;
 uint8_t b[USO2_SIZE]={0},tag[32];memcpy(b,"USO2",4);b[4]=2;b[5]=f->kind;b[6]=f->slot;memcpy(b+8,f->room,16);u32(b+24,f->seq);u32(b+28,f->tick);u32(b+32,f->world);
 for(unsigned i=0;i<3;i++)putf(b+36+4*i,f->pos[i]);
 for(unsigned i=0;i<4;i++)putf(b+48+4*i,f->quat[i]);
 u16(b+64,f->anim);b[66]=f->skin;b[67]=f->web_mask;putf(b+68,f->phase);
 for(unsigned i=0;i<3;i++){putf(b+72+4*i,f->left_web[i]);putf(b+84+4*i,f->right_web[i]);}
 memcpy(b+96,f->name,32);if(!auth(key,b,tag))return false;memcpy(b+128,tag,16);memcpy(out,b,sizeof b);return true;
}
bool uso2_decode(const uint8_t*b,size_t size,const uint8_t key[32],const uint8_t room[16],USO2Frame*out){
 if(!b||size!=USO2_SIZE||!key||!room||!out||memcmp(b,"USO2",4)||b[4]!=2||b[7]||memcmp(b+8,room,16))return false;
 uint8_t tag[32];if(!auth(key,b,tag)||!constant_eq(b+128,tag,16))return false;
 USO2Frame f={0};f.kind=b[5];f.slot=b[6];memcpy(f.room,b+8,16);f.seq=g32(b+24);f.tick=g32(b+28);f.world=g32(b+32);
 for(unsigned i=0;i<3;i++)f.pos[i]=getf(b+36+4*i);
 for(unsigned i=0;i<4;i++)f.quat[i]=getf(b+48+4*i);
 f.anim=g16(b+64);f.skin=b[66];f.web_mask=b[67];f.phase=getf(b+68);
 for(unsigned i=0;i<3;i++){f.left_web[i]=getf(b+72+4*i);f.right_web[i]=getf(b+84+4*i);}
 memcpy(f.name,b+96,32);if(!uso2_frame_valid(&f))return false;*out=f;return true;
}
