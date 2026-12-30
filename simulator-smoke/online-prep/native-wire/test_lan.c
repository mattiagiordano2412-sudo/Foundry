#include "lan.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <poll.h>
static bool get(DuoLAN*d,USO2Frame*f){
 struct pollfd p={d->fd,POLLIN,0};return poll(&p,1,500)==1&&duo_receive(d,f);
}
int main(void){
 uint8_t key[32]={1},room[16]={2};DuoLAN a,b;
 int p=21000+getpid()%16000;
 assert(!duo_open(&a,"255.255.255.255",p,p+1,0,room,key));
 assert(duo_open(&a,"127.0.0.1",p,p+1,0,room,key));
 assert(duo_open(&b,"127.0.0.1",p+1,p,1,room,key));
 USO2Frame f={.slot=0,.kind=USO2_POSE,.world=USO2_CITY,.room={2},.quat={0,0,0,1},.name="TEST"},got;
 for(int i=0;i<240;i++){
  f.seq=(uint32_t)(i-6);
  f.slot=i%2;DuoLAN*tx=f.slot?&b:&a,*rx=f.slot?&a:&b;
  assert(duo_send(tx,&f)&&get(rx,&got)&&f.seq==got.seq);
  assert(duo_send(tx,&f)&&!get(rx,&got));
 }
 f.slot=0;f.seq=250;assert(duo_send(&a,&f)&&get(&b,&got));
 f.seq=249;assert(duo_send(&a,&f)&&get(&b,&got));
 assert(duo_send(&a,&f)&&!get(&b,&got));
 duo_close(&a);duo_close(&b);
 puts("Direct UDP two peers, sequence rollover, reordering and duplicates passed");
}
