#include "uso2_relay.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static void make(USO2Frame*f,uint8_t slot,uint8_t kind,uint32_t seq,uint8_t room[16]){memset(f,0,sizeof *f);f->kind=kind;f->slot=slot;f->seq=seq;f->skin=slot;f->world=1;f->quat[3]=1;memcpy(f->room,room,16);snprintf(f->name,sizeof f->name,"Player %u",slot+1);}
int main(void){
 uint8_t key[32]={1},room[16]={2},wire[144];USO2Relay r;uint8_t zero[32]={0};assert(!uso2_relay_init(&r,room,zero));assert(uso2_relay_init(&r,room,key));
 USO2Endpoint a={4,{127,0,0,1},1234},b={4,{127,0,0,1},1235},c={4,{127,0,0,1},1236},out;
 USO2Frame f;make(&f,0,USO2_POSE,1,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&a,1,&out)==USO2_REJECT);
 make(&f,0,USO2_JOIN,1,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&a,2,&out)==USO2_ACCEPT_LOCAL);
 assert(uso2_relay_route(&r,wire,144,&a,3,&out)==USO2_REJECT);
 make(&f,1,USO2_JOIN,1,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&a,3,&out)==USO2_REJECT);
 assert(uso2_relay_route(&r,wire,144,&b,3,&out)==USO2_FORWARD&&out.port==1234);
 for(unsigned i=2;i<102;i++){make(&f,0,USO2_POSE,i,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&c,i+3,&out)==USO2_REJECT);assert(uso2_relay_route(&r,wire,144,&a,i+3,&out)==USO2_FORWARD&&out.port==1235);}
 make(&f,0,USO2_POSE,102,room);f.skin=3;assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&a,200,&out)==USO2_REJECT);
 make(&f,0,USO2_BYE,102,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&a,200,&out)==USO2_FORWARD);
 make(&f,0,USO2_POSE,103,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&c,201,&out)==USO2_REJECT);
 make(&f,0,USO2_JOIN,103,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&c,201,&out)==USO2_FORWARD);
 make(&f,1,USO2_POSE,2,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&b,2500,&out)==USO2_REJECT);
 make(&f,1,USO2_JOIN,2,room);assert(uso2_encode(&f,key,wire));assert(uso2_relay_route(&r,wire,144,&b,2501,&out)==USO2_ACCEPT_LOCAL);
 assert(uso2_relay_route(&r,wire,144,&b,2500,&out)==USO2_REJECT);
 puts("Native room routing: two pinned endpoints, 100 forward + spoof reject, duplicate/identity/expiry/BYE/rejoin/monotonic guards PASS (synthetic addresses)");
}
