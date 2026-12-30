#include "uso2_wire.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <unistd.h>
int main(int argc,char**argv){
 uint8_t key[32],room[16],wire[144],readback[144];for(unsigned i=0;i<32;i++)key[i]=(uint8_t)i;memset(room,0x31,sizeof room);
 USO2Frame f={0},d={0};f.kind=2;f.slot=1;f.skin=2;f.world=1;f.seq=0xffffffffu;f.tick=42;memcpy(f.room,room,16);strcpy(f.name,"Player 2");f.pos[1]=7.5f;f.quat[3]=1;f.web_mask=1;f.left_web[1]=8;f.left_web[2]=20;
 assert(uso2_encode(&f,key,wire)&&uso2_decode(wire,sizeof wire,key,room,&d));assert(d.slot==1&&d.skin==2&&d.seq==f.seq&&d.pos[1]==7.5f&&d.left_web[2]==20&&!strcmp(d.name,"Player 2"));
 if(argc==2){FILE*fp=fopen(argv[1],"wb");assert(fp&&fwrite(wire,1,sizeof wire,fp)==sizeof wire);fclose(fp);}
 for(unsigned i=0;i<sizeof wire;i++){wire[i]^=1;assert(!uso2_decode(wire,sizeof wire,key,room,&d));wire[i]^=1;}
 assert(!uso2_decode(wire,143,key,room,&d));assert(uso2_newer(0,0xffffffffu,true)&&!uso2_newer(1,1,true)&&!uso2_newer(0xffffffffu,0,true));
 f.pos[0]=NAN;assert(!uso2_encode(&f,key,wire));f.pos[0]=0;f.left_web[2]=2000;assert(!uso2_encode(&f,key,wire));f.left_web[2]=20;strcpy(f.name,"../bad");assert(!uso2_encode(&f,key,wire));memset(f.name,0,sizeof f.name);strcpy(f.name,"Player 2");
 // Real local UDP pair, no external traffic.
 int a=socket(AF_INET,SOCK_DGRAM,0),b=socket(AF_INET,SOCK_DGRAM,0);assert(a>=0&&b>=0);struct sockaddr_in ad={0};ad.sin_family=AF_INET;ad.sin_addr.s_addr=htonl(INADDR_LOOPBACK);assert(!bind(b,(struct sockaddr*)&ad,sizeof ad));socklen_t n=sizeof ad;assert(!getsockname(b,(struct sockaddr*)&ad,&n));
 for(unsigned i=0;i<200;i++){f.seq=i;assert(uso2_encode(&f,key,wire));assert(sendto(a,wire,sizeof wire,0,(struct sockaddr*)&ad,n)==sizeof wire);assert(recv(b,readback,sizeof readback,0)==sizeof readback);assert(uso2_decode(readback,sizeof readback,key,room,&d)&&d.seq==i);}
 close(a);close(b);puts("native HMAC wire: exact 144B, 144 tamper rejects, malformed/range/replay guards, 200 actual UDP loopback datagrams PASS");
}
