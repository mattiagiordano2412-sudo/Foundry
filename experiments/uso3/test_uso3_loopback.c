#include "uso3_wire.h"
#include <arpa/inet.h>
#include <assert.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include <errno.h>

typedef struct {int fd;USO3Endpoint endpoint;} Socket;
static Socket bind_local(void){
 int fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);
 struct sockaddr_in addr={0};addr.sin_family=AF_INET;addr.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
 assert(bind(fd,(struct sockaddr*)&addr,sizeof addr)==0);
 socklen_t len=sizeof addr;assert(getsockname(fd,(struct sockaddr*)&addr,&len)==0);
 Socket s={.fd=fd,.endpoint={.ip={127,0,0,1},.port=ntohs(addr.sin_port)}};return s;
}
static USO3Endpoint endpoint_of(struct sockaddr_in a){
 USO3Endpoint ep={.port=ntohs(a.sin_port)};memcpy(ep.ip,&a.sin_addr,4);return ep;
}
static bool same_endpoint(USO3Endpoint a,USO3Endpoint b){return a.port==b.port&&!memcmp(a.ip,b.ip,4);}
static void send_packet(Socket src,USO3Endpoint dst,const uint8_t*p,size_t n){
 struct sockaddr_in addr={0};addr.sin_family=AF_INET;addr.sin_port=htons(dst.port);memcpy(&addr.sin_addr,dst.ip,4);
 assert(sendto(src.fd,p,n,0,(struct sockaddr*)&addr,sizeof addr)==(ssize_t)n);
}
static ssize_t receive(Socket dst,uint8_t*p,size_t capacity,USO3Endpoint*src){
 struct pollfd read={.fd=dst.fd,.events=POLLIN};int r;
 do{r=poll(&read,1,1000);}while(r<0&&errno==EINTR);
 assert(r==1&&(read.revents&POLLIN));
 struct sockaddr_in addr={0};socklen_t n=sizeof addr;
 ssize_t size=recvfrom(dst.fd,p,capacity,0,(struct sockaddr*)&addr,&n);assert(size>=0&&addr.sin_family==AF_INET);*src=endpoint_of(addr);return size;
}
static void empty(Socket s){struct pollfd read={.fd=s.fd,.events=POLLIN};assert(poll(&read,1,0)==0);}
static int route_one(Socket host,USO3Router*r,uint64_t ms,USO3Delivery out[2]){
 uint8_t b[USO3_SIZE+1];USO3Endpoint actual;ssize_t n=receive(host,b,sizeof b,&actual);
 int count=uso3_route(r,b,(size_t)n,&actual,ms,out);
 for(int i=0;i<count;++i)send_packet(host,out[i].target,out[i].packet,USO3_SIZE);
 return count;
}
static void make(uint8_t b[USO3_SIZE],const uint8_t room[16],uint8_t from,uint8_t kind,uint8_t to,uint64_t seq,uint32_t sample,const uint8_t key[32]){
 USO3Frame f={.sender=from,.target=to,.kind=kind,.seq=seq,.sample=sample};memcpy(f.room,room,16);assert(uso3_encode(&f,key,b));
}
static void check_delivery(Socket dst,USO3Peer*p,Socket host,uint64_t now,uint8_t origin,uint8_t kind,uint64_t sequence,uint32_t marker,uint8_t saved[USO3_SIZE]){
 uint8_t b[USO3_SIZE+1];USO3Endpoint actual;ssize_t n=receive(dst,b,sizeof b,&actual);USO3Frame f;
 assert(n==USO3_SIZE&&same_endpoint(actual,host.endpoint)&&uso3_peer_receive(p,b,(size_t)n,&actual,now,&f));
 assert(f.sender==origin&&f.target==p->slot&&f.kind==kind&&f.seq==sequence&&f.sample==marker);
 if(saved)memcpy(saved,b,USO3_SIZE);
}
int main(void){
 /* Four ordinary loopback sockets: THREE participant endpoints and one host router
    endpoint. No renderer, game files, production ports or external network. */
 Socket host=bind_local(),players[3]={bind_local(),bind_local(),bind_local()},attacker=bind_local();
 USO3Endpoint addresses[3];for(unsigned i=0;i<3;i++)addresses[i]=players[i].endpoint;
 const uint8_t keys[3][32]={{11},{22},{33}},room[16]={44},wrong_room[16]={55};
 USO3Router router;USO3Peer peers[3];USO3Delivery deliveries[2];uint8_t packet[USO3_SIZE],forward[USO3_SIZE],first[USO3_SIZE];
 const uint8_t duplicate_keys[3][32]={{11},{11},{33}};
 assert(!uso3_router_init(&router,room,addresses,duplicate_keys,0,6000));
 USO3Endpoint duplicate_addresses[3]={addresses[0],addresses[0],addresses[2]};
 assert(!uso3_router_init(&router,room,duplicate_addresses,keys,0,6000));
 assert(uso3_router_init(&router,room,addresses,keys,0,6000));
 for(uint8_t i=0;i<3;i++)assert(uso3_peer_init(&peers[i],i,room,keys[i],host.endpoint,0,6000));
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,1,1,keys[0]);send_packet(players[0],host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,1,deliveries)==-1);
 /* Independently join all 3 participants. Host forwards each JOIN only to live other participants. */
 for(uint8_t i=0;i<3;i++){
  make(packet,room,i,USO3_JOIN,USO3_UPSTREAM,1,0,keys[i]);send_packet(players[i],host.endpoint,packet,sizeof packet);
  assert(route_one(host,&router,2+i,deliveries)==i);
  for(unsigned j=0;j<i;j++)check_delivery(players[j],&peers[j],host,2+i,i,USO3_JOIN,1,0,NULL);
  for(unsigned j=0;j<3;j++)empty(players[j]);
 }
 /* All three send 100 authenticated synthetic samples each; every sample is fanned out twice. */
 uint64_t now=10;
 for(uint64_t seq=2;seq<=101;seq++)for(uint8_t i=0;i<3;i++){
  uint32_t marker=(uint32_t)(1000*i+seq);
  make(packet,room,i,USO3_SAMPLE,USO3_UPSTREAM,seq,marker,keys[i]);
  send_packet(players[i],host.endpoint,packet,sizeof packet);
  assert(route_one(host,&router,now,deliveries)==2);
  for(unsigned j=0;j<3;j++)if(j!=i)check_delivery(players[j],&peers[j],host,now,i,USO3_SAMPLE,seq,marker,(seq==101&&i==0&&j==1)?forward:NULL);
  empty(players[i]);now++;
 }
 memcpy(first,packet,sizeof first);
 send_packet(players[2],host.endpoint,first,sizeof first);assert(route_one(host,&router,now,deliveries)==-1);
 /* Captured valid packet from a different UDP source; fake origin with wrong key; tamper; wrong room. */
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,102,7,keys[0]);
 send_packet(attacker,host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,102,7,keys[1]);
 send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,102,7,keys[0]);packet[34]^=1;
 send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,wrong_room,0,USO3_SAMPLE,USO3_UPSTREAM,102,7,keys[0]);
 send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,room,0,USO3_SAMPLE,1,102,7,keys[0]); /* Wrong direction */
 send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,102,7,keys[0]);
 send_packet(players[0],host.endpoint,packet,sizeof packet-1);assert(route_one(host,&router,now,deliveries)==-1);
 uint8_t oversized[USO3_SIZE+1];memcpy(oversized,packet,sizeof packet);oversized[USO3_SIZE]=0;
 send_packet(players[0],host.endpoint,oversized,sizeof oversized);assert(route_one(host,&router,now,deliveries)==-1);
 uint8_t v2[144]={0};memcpy(v2,"USO2",4);v2[4]=2;assert(uso3_route(&router,v2,sizeof v2,&addresses[0],now,deliveries)==-1);
 /* A forwarded copy is recipient-specific; replay and host-source spoofing fail.
    Feed the copies through real UDP capture before receiver authentication. */
 uint8_t b[USO3_SIZE+1];USO3Endpoint actual;USO3Frame decoded;ssize_t n;
 send_packet(host,players[1].endpoint,forward,sizeof forward);n=receive(players[1],b,sizeof b,&actual);
 assert(!uso3_peer_receive(&peers[1],b,(size_t)n,&actual,now,&decoded));
 send_packet(host,players[2].endpoint,forward,sizeof forward);n=receive(players[2],b,sizeof b,&actual);
 assert(!uso3_peer_receive(&peers[2],b,(size_t)n,&actual,now,&decoded));
 make(packet,room,0,USO3_SAMPLE,1,102,13,keys[1]);
 send_packet(attacker,players[1].endpoint,packet,sizeof packet);n=receive(players[1],b,sizeof b,&actual);
 assert(!uso3_peer_receive(&peers[1],b,(size_t)n,&actual,now,&decoded));
 /* Spoof attempts did not consume legitimate sequence 102. */
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,102,7,keys[0]);send_packet(players[0],host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,now,deliveries)==2);
 check_delivery(players[1],&peers[1],host,now,0,USO3_SAMPLE,102,7,NULL);check_delivery(players[2],&peers[2],host,now,0,USO3_SAMPLE,102,7,NULL);
 now++;
 make(packet,room,2,USO3_BYE,USO3_UPSTREAM,102,0,keys[2]);send_packet(players[2],host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,now,deliveries)==2);
 check_delivery(players[0],&peers[0],host,now,2,USO3_BYE,102,0,NULL);check_delivery(players[1],&peers[1],host,now,2,USO3_BYE,102,0,NULL);
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,103,7,keys[0]);send_packet(players[0],host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,now,deliveries)==1);check_delivery(players[1],&peers[1],host,now,0,USO3_SAMPLE,103,7,NULL);empty(players[2]);
 /* Expiry requires JOIN, and its high-water remains pinned; one expired member cannot displace another. */
 now+=USO3_MEMBER_TTL_MS+1;
 make(packet,room,0,USO3_SAMPLE,USO3_UPSTREAM,104,7,keys[0]);send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,room,0,USO3_JOIN,USO3_UPSTREAM,103,0,keys[0]);send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==-1);
 make(packet,room,0,USO3_JOIN,USO3_UPSTREAM,104,0,keys[0]);send_packet(players[0],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==0);
 make(packet,room,2,USO3_JOIN,USO3_UPSTREAM,103,0,keys[2]);send_packet(players[2],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now-1,deliveries)==-1);
 send_packet(players[2],host.endpoint,packet,sizeof packet);assert(route_one(host,&router,now,deliveries)==1);
 check_delivery(players[0],&peers[0],host,now,2,USO3_JOIN,103,0,NULL);
 /* Hard room deadline cannot be extended by new authenticated join. */
 make(packet,room,1,USO3_JOIN,USO3_UPSTREAM,102,0,keys[1]);send_packet(players[1],host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,6000,deliveries)==-1);
 make(packet,room,0,USO3_SAMPLE,1,105,1,keys[1]);send_packet(host,players[1].endpoint,packet,sizeof packet);n=receive(players[1],b,sizeof b,&actual);
 assert(!uso3_peer_receive(&peers[1],b,(size_t)n,&actual,6000,&decoded));
 for(unsigned i=0;i<3;++i){empty(players[i]);close(players[i].fd);}
 close(host.fd);close(attacker.fd);
 puts("USO3 proof: three UDP participant endpoints, 300 samples / 600 authenticated deliveries; separate slot keys, host source checks, replay, tamper, room expiry, BYE and rejoin PASS");
}
