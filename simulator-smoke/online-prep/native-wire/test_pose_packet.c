#include "pose_packet.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 USMRigidRoom r={{1},123,0x02be1f98c4441089ull,0xeef8a4b7u,66,1,0};
 uint8_t key[32]={3},wire[1200];float b[66][16],out[66][16];size_t n=0;uint32_t seq=0;
 for(unsigned i=0;i<66;i++){float m[16]={1,0,0,0,0,1,0,0,0,0,1,0,(float)i/64,0,0,1};memcpy(b[i],m,sizeof m);}
 assert(usm_rigid_packet_encode(&r,0xffffffffu,b,key,wire,sizeof wire,&n));assert(n==990);
 assert(usm_rigid_packet_decode(&r,wire,n,key,0,false,&seq,out)&&seq==0xffffffffu&&!memcmp(b,out,sizeof b));
 uint32_t saved=seq;
 for(size_t i=0;i<n;i++){wire[i]^=1;assert(!usm_rigid_packet_decode(&r,wire,n,key,0,false,&seq,out)&&seq==saved&&!memcmp(b,out,sizeof b));wire[i]^=1;}
 assert(!usm_rigid_packet_decode(&r,wire,n,key,0xffffffffu,true,&seq,out));
 assert(usm_rigid_packet_encode(&r,0,b,key,wire,sizeof wire,&n)&&usm_rigid_packet_decode(&r,wire,n,key,0xffffffffu,true,&seq,out)&&seq==0);
 r.rig_fingerprint++;assert(!usm_rigid_packet_decode(&r,wire,n,key,0,false,&seq,out));
 printf("66-bone authenticated packet %zuB incl 924B pose; all bytes tamper reject, exact rig, seq wrap, no partial output. Synthetic fixture.\n",n);
}
