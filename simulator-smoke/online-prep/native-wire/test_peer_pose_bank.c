#include "peer_pose_bank.h"
#include <assert.h>
#include <stdio.h>
static USMPeerBank b; /* bounded static runtime storage, not a game stack */
static void matrix(float m[16],float x){memset(m,0,64);m[0]=m[5]=m[10]=m[15]=1.f;m[12]=x;}
static void frame(unsigned slot,unsigned seq,unsigned tick,float x,USO2Frame*f,float r[16],float w[66][16],uint8_t payload[924]){
 *f=(USO2Frame){.kind=USO2_POSE,.slot=slot,.world=USO2_CITY,.seq=seq,.tick=tick,.anim=1};f->room[0]=1;f->pos[0]=x;f->quat[3]=1;
 strcpy(f->name,slot==1?"Player One":"Player Two");matrix(r,x);for(unsigned i=0;i<66;i++)matrix(w[i],x);
 float rel[66][16];assert(usm_palette_relative(r,w,66,rel));assert(usm_palette_rigid_encode(rel,66,payload,924));
}
static void rope(unsigned slot,USO2Frame*f,float r[16],uint64_t time){
 WebPath w={.visible=true};for(unsigned i=0;i<4;i++){w.p[i][0]=r[12];w.p[i][1]=3.f*i;w.p[i][2]=slot==1?0.f:-1.f;}
 uint8_t bytes[924]={0};assert(web_path_encode(&w,r+12,bytes));assert(usm_peer_part(&b,slot,7,time,f,7,r,bytes)==USM_PEER_WEB);
}
int main(void){
 assert(usm_peer_begin(&b,0,3));usm_peer_set_rig(&b,7);assert(!usm_peer_at(&b,0)&&!usm_peer_at(&b,3)&&usm_peer_at(&b,1)!=usm_peer_at(&b,2));
 USO2Frame f[2];float r[2][16],w[2][66][16];uint8_t p[2][924];
 frame(1,1,100,10,&f[0],r[0],w[0],p[0]);frame(2,1,100,40,&f[1],r[1],w[1],p[1]);
 assert(usm_peer_part(&b,1,8,100,&f[0],0,r[0],p[0])==USM_PEER_REJECT);
 assert(usm_peer_part(&b,1,7,100,&f[1],0,r[1],p[1])==USM_PEER_REJECT);
 /* Same packet sequence for each sender is valid; independent identities. */
 assert(usm_peer_part(&b,1,7,100,&f[0],0,r[0],p[0])==USM_PEER_COMPLETE);rope(1,&f[0],r[0],100);
 assert(usm_peer_part(&b,2,7,100,&f[1],0,r[1],p[1])==USM_PEER_COMPLETE);rope(2,&f[1],r[1],100);
 assert(usm_peer_part(&b,1,7,101,&f[0],0,r[0],p[0])==USM_PEER_REJECT);
 /* Interleave independent five-part float palettes, same sequence, distinct root. */
 frame(1,2,150,10,&f[0],r[0],w[0],p[0]);frame(2,2,150,40,&f[1],r[1],w[1],p[1]);
 for(unsigned k=1;k<=5;k++)for(unsigned i=0;i<2;i++){
  uint8_t bytes[924]={0};memcpy(bytes,w[i]+14*(k-1),k==5?640:896);
  assert(usm_peer_part(&b,i+1,7,150,&f[i],k,r[i],bytes)==(k==5?USM_PEER_COMPLETE:USM_PEER_PARTIAL));
  if(k==1&&i==0){USO2Frame bad=f[i];bad.tick++;assert(usm_peer_part(&b,1,7,150,&bad,2,r[i],bytes)==USM_PEER_REJECT);}
 }
 rope(1,&f[0],r[0],150);rope(2,&f[1],r[1],150);
 float out[16],bones[66][16];unsigned sample;WebPath web;
 for(unsigned i=0;i<2;i++){
  assert(usm_peer_present(&b,i+1,260,out,bones,&sample));assert(fabsf(out[12]-(i?40:10))<.001f&&fabsf(bones[65][12]-out[12])<.001f);
  assert(usm_peer_web(&b,i+1,sample,260,out+12,&web));assert(web.p[0][0]==out[12]);
  assert(!strcmp(usm_peer_at(&b,i+1)->name,i?"Player Two":"Player One"));
 }
 assert(usm_peer_pulse(&b,1,10,270)&&usm_peer_pulse(&b,2,10,270));assert(!usm_peer_pulse(&b,1,10,271));
 usm_peer_drop(&b,1);assert(!usm_peer_present(&b,1,280,out,bones,&sample));assert(usm_peer_present(&b,2,280,out,bones,&sample));
 usm_peer_set_rig(&b,8);assert(!usm_peer_present(&b,2,281,out,bones,&sample));
 /* Every local slot maps to two independent remotes; baseline Duo rejects 2. */
 for(unsigned local=0;local<3;local++){assert(usm_peer_begin(&b,local,3));for(unsigned i=0;i<3;i++)assert((usm_peer_at(&b,i)!=NULL)==(i!=local));}
 assert(usm_peer_begin(&b,1,2));assert(usm_peer_at(&b,0)&&!usm_peer_at(&b,1)&&!usm_peer_at(&b,2));
 puts("Actual peer pose decoder/planner: two independent remote palettes, fragment/identity/replay/rope isolation, per-peer drop, rig reset, local slot mapping and baseline Duo gate PASS");
}
