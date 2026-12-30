#include "pose_packet.h"
#include "uso2_wire.h"
#include "../palette_math.h"
#include <string.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#endif
static void put(uint8_t*p,uint64_t v,unsigned n){for(unsigned j=0;j<n;j++){p[n-1-j]=v&255;v>>=8;}}
static uint64_t get(const uint8_t*p,unsigned n){uint64_t v=0;for(unsigned i=0;i<n;i++)v=(v<<8)|p[i];return v;}
static bool valid(const USMRigidRoom*r){
 static const uint32_t ids[]={0xeef8a4b7u,0x9ce9e726u,0x30cc68e3u,0xa33ea207u};
 if(!r||!r->session_nonce||!r->rig_fingerprint||r->slot>1||r->skin>3||!r->bones||r->bones>USM_RIGID_PACKET_MAX_BONES)return false;
 return r->mesh_id>=ids[r->skin]&&r->mesh_id-ids[r->skin]<=2;
}
static bool mac(const uint8_t key[32],const uint8_t*b,size_t n,uint8_t out[32]){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,key,32,b,n,out);return true;
#else
 unsigned z=0;return HMAC(EVP_sha256(),key,32,b,n,out,&z)!=NULL&&z==32;
#endif
}
static bool equal(const uint8_t*a,const uint8_t*b){unsigned v=0;for(unsigned j=0;j<16;j++)v|=a[j]^b[j];return v==0;}
static void header(const USMRigidRoom*r,uint32_t seq,uint8_t*o){
 memcpy(o,"USR1",4);o[4]=1;o[5]=r->slot;o[6]=r->skin;o[7]=0;memcpy(o+8,r->room,16);put(o+24,r->session_nonce,8);put(o+32,seq,4);put(o+36,r->mesh_id,4);put(o+40,r->rig_fingerprint,8);put(o+48,r->bones,2);
}
bool usm_rigid_packet_encode(const USMRigidRoom*r,uint32_t seq,const float (*bones)[16],const uint8_t key[32],uint8_t*out,size_t cap,size_t*written){
 if(!valid(r)||!bones||!key||!out||!written)return false;
 size_t body=14u*r->bones,n=USM_RIGID_PACKET_HEADER+body+USM_RIGID_PACKET_TAG;
 if(n>USM_RIGID_PACKET_MTU||cap<n)return false;
 uint8_t temp[USM_RIGID_PACKET_MTU],tag[32];header(r,seq,temp);
 if(!usm_palette_rigid_encode(bones,r->bones,temp+USM_RIGID_PACKET_HEADER,body)||!mac(key,temp,n-USM_RIGID_PACKET_TAG,tag))return false;
 memcpy(temp+n-USM_RIGID_PACKET_TAG,tag,USM_RIGID_PACKET_TAG);memcpy(out,temp,n);*written=n;return true;
}
bool usm_rigid_packet_decode(const USMRigidRoom*r,const uint8_t*b,size_t n,const uint8_t key[32],uint32_t last,bool seen,uint32_t*seq,float (*bones)[16]){
 if(!valid(r)||!b||!key||!seq||!bones)return false;
 size_t body=14u*r->bones,expected=USM_RIGID_PACKET_HEADER+body+USM_RIGID_PACKET_TAG;
 if(n!=expected||n>USM_RIGID_PACKET_MTU)return false;
 uint32_t frame=(uint32_t)get(b+32,4);uint8_t hdr[USM_RIGID_PACKET_HEADER],tag[32];header(r,frame,hdr);
 if(memcmp(b,hdr,sizeof hdr)||!uso2_newer(frame,last,seen)||!mac(key,b,n-USM_RIGID_PACKET_TAG,tag)||!equal(tag,b+n-USM_RIGID_PACKET_TAG))return false;
 if(!usm_palette_rigid_decode(b+USM_RIGID_PACKET_HEADER,body,r->bones,bones))return false;
 *seq=frame;return true;
}
