#include "uso4_wire.h"
#include <arpa/inet.h>
#include <assert.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include <errno.h>

typedef struct {int fd;USO4Endpoint endpoint;} Socket;
static Socket bind_local(void){
 int fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);
 struct sockaddr_in addr={0};addr.sin_family=AF_INET;addr.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
 assert(bind(fd,(struct sockaddr*)&addr,sizeof addr)==0);
 socklen_t len=sizeof addr;assert(getsockname(fd,(struct sockaddr*)&addr,&len)==0);
 Socket s={.fd=fd,.endpoint={.ip={127,0,0,1},.port=ntohs(addr.sin_port)}};return s;
}
static USO4Endpoint endpoint_of(struct sockaddr_in a){
 USO4Endpoint ep={.port=ntohs(a.sin_port)};memcpy(ep.ip,&a.sin_addr,4);return ep;
}
static bool same_endpoint(USO4Endpoint a,USO4Endpoint b){return a.port==b.port&&!memcmp(a.ip,b.ip,4);}
static void send_packet(Socket src,USO4Endpoint dst,const uint8_t*p,size_t n){
 struct sockaddr_in addr={0};addr.sin_family=AF_INET;addr.sin_port=htons(dst.port);memcpy(&addr.sin_addr,dst.ip,4);
 assert(sendto(src.fd,p,n,0,(struct sockaddr*)&addr,sizeof addr)==(ssize_t)n);
}
static ssize_t receive(Socket dst,uint8_t*p,size_t capacity,USO4Endpoint*src){
 struct pollfd read={.fd=dst.fd,.events=POLLIN};int r;
 do{r=poll(&read,1,1000);}while(r<0&&errno==EINTR);
 assert(r==1&&(read.revents&POLLIN));
 struct sockaddr_in addr={0};socklen_t n=sizeof addr;
 ssize_t size=recvfrom(dst.fd,p,capacity,0,(struct sockaddr*)&addr,&n);assert(size>=0&&addr.sin_family==AF_INET);*src=endpoint_of(addr);return size;
}
static void empty(Socket s){struct pollfd read={.fd=s.fd,.events=POLLIN};assert(poll(&read,1,0)==0);}
static int route_one(Socket host,USO4Router*r,uint64_t ms,USO4Delivery out[3]){
 uint8_t b[USO4_SIZE+1];USO4Endpoint actual;ssize_t n=receive(host,b,sizeof b,&actual);
 int count=uso4_route(r,b,(size_t)n,&actual,ms,out);
 for(int i=0;i<count;++i)send_packet(host,out[i].target,out[i].packet,USO4_SIZE);
 return count;
}
static USO4Frame frame(const uint8_t room[16],uint8_t from,uint8_t kind,uint64_t seq){
 USO4Frame f={.sender=from,.target=USO4_UPSTREAM,.kind=kind,.seq=seq};memcpy(f.room,room,16);return f;
}
static USO4Frame pose(const uint8_t room[16],uint8_t from,uint64_t seq){
 USO4Frame f=frame(room,from,USO4_POSE,seq);
 f.pose=(USO2Frame){.kind=USO2_POSE,.slot=from,.skin=from,.seq=(uint32_t)seq,.world=USO2_CITY,.tick=(uint32_t)seq,.pos={(float)seq,15,20},.quat={0,0,0,1},.anim=2,.phase=.25f,.web_mask=1,.left_web={(float)seq,30,40},.name="Player"};
 memcpy(f.pose.room,room,16);return f;
}
static int submit(Socket src,Socket host,USO4Router*r,USO4Frame*f,const uint8_t key[32],uint64_t now){
 uint8_t b[USO4_SIZE];USO4Delivery out[3];assert(uso4_encode(f,key,b));send_packet(src,host.endpoint,b,sizeof b);return route_one(host,r,now,out);
}
static USO4Frame take(Socket dst,USO4Peer*p,Socket host,uint64_t now,uint8_t origin,uint8_t kind,uint64_t seq,uint8_t saved[USO4_SIZE]){
 uint8_t b[USO4_SIZE+1];USO4Endpoint actual;ssize_t n=receive(dst,b,sizeof b,&actual);USO4Frame f;
 assert(n==USO4_SIZE&&same_endpoint(actual,host.endpoint)&&uso4_peer_receive(p,b,(size_t)n,&actual,now,&f));
 assert(f.sender==origin&&f.target==p->slot&&f.kind==kind&&f.seq==seq);
 if(saved)memcpy(saved,b,USO4_SIZE);
 return f;
}
int main(void){
 Socket host=bind_local(),players[3]={bind_local(),bind_local(),bind_local()},attacker=bind_local();
 USO4Endpoint addresses[3];for(unsigned i=0;i<3;i++)addresses[i]=players[i].endpoint;
 const uint8_t keys[3][32]={{11},{22},{33}},room[16]={44};
 USO4Router router;USO4Peer peers[3];USO4Delivery deliveries[3];uint8_t packet[USO4_SIZE],saved[USO4_SIZE];
 assert(uso4_router_init(&router,room,addresses,keys,0,6000));
 for(uint8_t i=0;i<3;i++)assert(uso4_peer_init(&peers[i],i,room,keys[i],host.endpoint,0,6000));
 uint64_t now=10;
 for(uint8_t i=0;i<3;i++){
  USO4Frame f=frame(room,i,USO4_JOIN,1);assert(submit(players[i],host,&router,&f,keys[i],now)==i);
  for(unsigned j=0;j<i;j++)take(players[j],&peers[j],host,now,i,USO4_JOIN,1,NULL);
 }
 for(uint64_t seq=2;seq<=101;seq++)for(uint8_t i=0;i<3;i++){
  USO4Frame f=pose(room,i,seq);assert(submit(players[i],host,&router,&f,keys[i],++now)==2);
  for(unsigned j=0;j<3;j++)if(j!=i){
   USO4Frame x=take(players[j],&peers[j],host,now,i,USO4_POSE,seq,NULL);
   assert(x.pose.slot==i&&x.pose.pos[0]==(float)seq&&x.pose.skin==i&&x.pose.web_mask==1&&x.pose.left_web[1]==30&&x.pose.anim==2);
  }
  empty(players[i]);
 }
 USO4Frame f=frame(room,0,USO4_SNAPSHOT,102);
 f.objective=(USO4Objective){.event_id=99,.generation=1,.host_seq=1,.type=USO4_RACE,.status=USO4_ACTIVE,.member_mask=7,.checkpoint_count=3};
 assert(submit(players[0],host,&router,&f,keys[0],++now)==2);
 for(unsigned i=1;i<3;i++){
  USO4Frame x=take(players[i],&peers[i],host,now,0,USO4_SNAPSHOT,102,i==1?saved:NULL);assert(x.objective.event_id==99&&x.objective.member_mask==7);
 }
 USO4Frame guest=frame(room,2,USO4_REQUEST,102);
 guest.request=(USO4Request){.event_id=99,.generation=1,.action=USO4_PROGRESS,.checkpoint=1};
 assert(submit(players[2],host,&router,&guest,keys[2],++now)==1);
 USO4Frame x=take(players[0],&peers[0],host,now,2,USO4_REQUEST,102,NULL);
 assert(x.request.checkpoint==1&&router.snapshot.objective.progress[2]==0);
 empty(players[1]);empty(players[2]);
 assert(submit(players[2],host,&router,&guest,keys[2],++now)==-1);
 USO4Frame fake=f;fake.sender=2;fake.seq=103;
 assert(!uso4_encode(&fake,keys[2],packet)); /* guest cannot sign commit through API */
 fake=f;fake.seq=103;
 assert(uso4_encode(&fake,keys[2],packet));send_packet(players[2],host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,++now,deliveries)==-1); /* fake host slot from pinned guest endpoint */
 assert(uso4_encode(&fake,keys[0],packet));send_packet(attacker,host.endpoint,packet,sizeof packet);
 assert(route_one(host,&router,++now,deliveries)==-1); /* captured valid host packet from different IP/port */
 f.seq=103;f.objective.host_seq=2;f.objective.progress[2]=1;
 assert(submit(players[0],host,&router,&f,keys[0],++now)==2);
 for(unsigned i=1;i<3;i++){x=take(players[i],&peers[i],host,now,0,USO4_SNAPSHOT,103,NULL);assert(x.objective.progress[2]==1);}
 f.seq=104;f.objective.progress[2]=2;assert(submit(players[0],host,&router,&f,keys[0],++now)==-1); /* conflicting same revision */
 f.objective.progress[2]=1;
 /* Receive next snapshot only on slot1; intentionally drop slot2's copy.
    Exact canonical retransmit at fresh transport seq restores slot2. */
 f.objective.progress[1]=1;f.objective.host_seq=3;
 assert(submit(players[0],host,&router,&f,keys[0],++now)==2);
 take(players[1],&peers[1],host,now,0,USO4_SNAPSHOT,104,NULL);
 {uint8_t dropped[USO4_SIZE+1];USO4Endpoint origin;assert(receive(players[2],dropped,sizeof dropped,&origin)==USO4_SIZE);}
 f.seq=105;assert(submit(players[0],host,&router,&f,keys[0],++now)==2);
 for(unsigned i=1;i<3;i++){x=take(players[i],&peers[i],host,now,0,USO4_SNAPSHOT,105,NULL);assert(x.objective.host_seq==3&&x.objective.progress[1]==1);}
 f.seq=106;f.objective.host_seq=4;f.objective.progress[1]=0;
 assert(submit(players[0],host,&router,&f,keys[0],++now)==-1); /* invalid regressive revision */
 f.objective.progress[1]=1;f.objective.member_mask=2;
 assert(!uso4_encode(&f,keys[0],packet));
 f.objective.member_mask=7;f.objective.disconnected_mask=1;
 assert(!uso4_encode(&f,keys[0],packet));f.objective.disconnected_mask=0;
 send_packet(host,players[1].endpoint,saved,sizeof saved);
 uint8_t b[USO4_SIZE+1];USO4Endpoint actual;ssize_t len=receive(players[1],b,sizeof b,&actual);
 assert(!uso4_peer_receive(&peers[1],b,(size_t)len,&actual,now,&x)); /* stale snapshot */
 send_packet(host,players[2].endpoint,saved,sizeof saved);len=receive(players[2],b,sizeof b,&actual);
 assert(!uso4_peer_receive(&peers[2],b,(size_t)len,&actual,now,&x)); /* wrong recipient */
 USO4Frame bye=frame(room,2,USO4_BYE,103);assert(submit(players[2],host,&router,&bye,keys[2],++now)==2);
 for(unsigned i=0;i<2;i++)take(players[i],&peers[i],host,now,2,USO4_BYE,103,NULL);
 f.seq=106;f.objective.host_seq=4;f.objective.progress[1]=2;
 assert(submit(players[0],host,&router,&f,keys[0],++now)==1);take(players[1],&peers[1],host,now,0,USO4_SNAPSHOT,106,NULL);empty(players[2]);
 USO4Frame hp=pose(room,0,107);assert(submit(players[0],host,&router,&hp,keys[0],++now)==1);take(players[1],&peers[1],host,now,0,USO4_POSE,107,NULL);
 USO4Frame join=frame(room,2,USO4_JOIN,104);assert(submit(players[2],host,&router,&join,keys[2],++now)==3);
 for(unsigned i=0;i<2;i++)take(players[i],&peers[i],host,now,2,USO4_JOIN,104,NULL);
 x=take(players[2],&peers[2],host,now,0,USO4_SNAPSHOT,106,NULL);assert(x.objective.progress[1]==2);
 guest.seq=105;guest.request.checkpoint=2;assert(submit(players[2],host,&router,&guest,keys[2],++now)==1);take(players[0],&peers[0],host,now,2,USO4_REQUEST,105,NULL);
 f.seq=108;f.objective.host_seq=9;f.objective.progress[2]=3;f.objective.finish_order[2]=1;f.objective.progress[1]=3;f.objective.finish_order[1]=2;
 assert(submit(players[0],host,&router,&f,keys[0],++now)==2);
 for(unsigned i=1;i<3;i++){x=take(players[i],&peers[i],host,now,0,USO4_SNAPSHOT,108,NULL);assert(x.objective.finish_order[2]==1&&x.objective.finish_order[1]==2);}
 f.objective.finish_order[1]=1;assert(!uso4_encode(&f,keys[0],packet)); /* duplicate rank */
 f.objective.type=USO4_CRIME;f.objective.finish_order[1]=f.objective.finish_order[2]=0;f.objective.progress[0]=f.objective.progress[1]=f.objective.progress[2]=0;f.objective.event_id=100;f.objective.generation=2;f.objective.host_seq=11;f.seq=109;
 assert(submit(players[0],host,&router,&f,keys[0],++now)==2);
 for(unsigned i=1;i<3;i++){x=take(players[i],&peers[i],host,now,0,USO4_SNAPSHOT,109,NULL);assert(x.objective.type==USO4_CRIME);}
 guest.seq=106;assert(submit(players[2],host,&router,&guest,keys[2],now+USO4_MEMBER_TTL_MS+1)==-1);
 assert(submit(players[2],host,&router,&guest,keys[2],6000)==-1);
 for(unsigned i=0;i<3;i++){empty(players[i]);close(players[i].fd);}close(host.fd);close(attacker.fd);
 puts("USO4: 300 real UDP poses / 600 authenticated deliveries; host-only requests/commits, replay/spoof, snapshot reconnect and race/crime payload PASS");
 return 0;
}
