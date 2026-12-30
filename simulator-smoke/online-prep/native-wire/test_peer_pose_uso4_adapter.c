#include "peer_pose_bank_uso4.h"
#include <assert.h>
#include <stdio.h>
static USMPeerBank b;
static void matrix(float m[16],float x){memset(m,0,64);m[0]=m[5]=m[10]=m[15]=1.f;m[12]=x;}
static void make(USO4RigFrame*f,unsigned sender,uint64_t seq,const uint8_t room[16]){
 *f=(USO4RigFrame){.sender=sender,.target=0,.seq=seq,.rig=7};memcpy(f->room,room,16);
 f->pose=(USO2Frame){.kind=USO2_POSE,.slot=sender,.world=USO2_CITY,.seq=(uint32_t)seq,.tick=(uint32_t)(100+seq*50)};memcpy(f->pose.room,room,16);f->pose.quat[3]=1;
 f->pose.pos[0]=(float)(10+sender*20);strcpy(f->pose.name,sender==1?"Player One":"Player Two");matrix(f->root,f->pose.pos[0]);
 float rel[66][16];for(unsigned i=0;i<66;i++)matrix(rel[i],0);assert(usm_palette_rigid_encode((const float (*)[16])rel,66,f->payload,sizeof f->payload));
}
int main(void){
 uint8_t room[16]={1},key[32]={2},wire[USO4_RIG_SIZE];USO4Endpoint host={{127,0,0,1},12345},bad={{127,0,0,1},12346};
 USO4Peer peer;USO4RigReplay replay;assert(uso4_peer_init(&peer,0,room,key,host,100,10000));assert(uso4_rig_replay_init(&replay,room));
 assert(usm_peer_begin(&b,0,2));usm_peer_set_rig(&b,7);USO4RigFrame f;make(&f,1,1,room);assert(uso4_rig_encode(&f,key,wire));
 assert(usm_peer_accept_uso4_datagram(&b,&peer,&replay,wire,sizeof wire,&host,150)==USM_PEER_REJECT); /* Duo feature lock */
 assert(usm_peer_begin(&b,0,3));usm_peer_set_rig(&b,7);
 for(unsigned seq=1;seq<=2;seq++)for(unsigned sender=1;sender<=2;sender++){
  make(&f,sender,seq,room);assert(uso4_rig_encode(&f,key,wire));uint64_t t=150+seq*50;
  assert(usm_peer_accept_uso4_datagram(&b,&peer,&replay,wire,sizeof wire,&bad,t)==USM_PEER_REJECT);
  assert(usm_peer_accept_uso4_datagram(&b,&peer,&replay,wire,sizeof wire,&host,t)==USM_PEER_COMPLETE);
  assert(usm_peer_accept_uso4_datagram(&b,&peer,&replay,wire,sizeof wire,&host,t)==USM_PEER_REJECT);
 }
 float root[16],bones[66][16];unsigned sample;
 assert(usm_peer_present(&b,1,365,root,bones,&sample)&&root[12]==30.f);
 assert(usm_peer_present(&b,2,365,root,bones,&sample)&&root[12]==50.f);
 puts("Gated authenticated USO4 full-rig to original peer pose bank: 2 remotes rendered by source planner, Duo mode refuses, spoof/replay reject PASS (synthetic matrices, no guest execution)");
}
