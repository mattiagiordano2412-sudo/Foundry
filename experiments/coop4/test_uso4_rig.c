#include "uso4_rig.h"
#include "palette_math.h"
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
static USO4RigFrame rigframe(const uint8_t room[16],uint8_t from,uint64_t seq,uint64_t rig){
 USO4Frame p=pose(room,from,seq);
 USO4RigFrame f={.sender=from,.target=USO4_UPSTREAM,.seq=seq,.rig=rig,.pose=p.pose};memcpy(f.room,room,16);
 f.root[0]=f.root[5]=f.root[10]=f.root[15]=1;memcpy(f.root+12,p.pose.pos,12);
 float rel[USO4_RIG_BONES][16]={0};
 for(unsigned i=0;i<USO4_RIG_BONES;i++){rel[i][0]=rel[i][5]=rel[i][10]=rel[i][15]=1;rel[i][12]=(float)i/128.0f;}
 assert(usm_palette_rigid_encode((const float (*)[16])rel,USO4_RIG_BONES,f.payload,sizeof f.payload));return f;
}
static int rig_route(Socket host,USO4Router*r,USO4RigReplay*rr,uint64_t now,const uint64_t expected[3]){
 uint8_t b[USO4_RIG_SIZE+1];USO4Endpoint origin;ssize_t n=receive(host,b,sizeof b,&origin);USO4RigDelivery out[2];
 int count=uso4_rig_route(r,rr,b,(size_t)n,&origin,now,expected,out);
 for(int i=0;i<count;i++)send_packet(host,out[i].target,out[i].packet,sizeof out[i].packet);
 return count;
}
int main(void){
 Socket host=bind_local(),players[3]={bind_local(),bind_local(),bind_local()},attacker=bind_local();
 USO4Endpoint addresses[3];for(unsigned i=0;i<3;i++)addresses[i]=players[i].endpoint;
 const uint8_t keys[3][32]={{11},{22},{33}},room[16]={44};const uint64_t expected[3]={111,222,333};
 USO4Router r;USO4Peer peers[3];USO4RigReplay rr,replay[3];uint8_t packet[USO4_RIG_SIZE],saved[USO4_RIG_SIZE];
 assert(uso4_router_init(&r,room,addresses,keys,0,6000));assert(uso4_rig_replay_init(&rr,room));
 for(unsigned i=0;i<3;i++){assert(uso4_peer_init(&peers[i],i,room,keys[i],host.endpoint,0,6000));assert(uso4_rig_replay_init(&replay[i],room));}
 uint64_t now=10;
 USO4RigFrame f=rigframe(room,0,1,expected[0]);
 assert(uso4_rig_encode(&f,keys[0],packet));send_packet(players[0],host.endpoint,packet,sizeof packet);assert(rig_route(host,&r,&rr,now,expected)==-1);
 for(uint8_t i=0;i<3;i++){
  USO4Frame j=frame(room,i,USO4_JOIN,1);assert(submit(players[i],host,&r,&j,keys[i],now)==i);
  for(unsigned k=0;k<i;k++)take(players[k],&peers[k],host,now,i,USO4_JOIN,1,NULL);
 }
 for(uint64_t seq=2;seq<=21;seq++)for(uint8_t i=0;i<3;i++){
  f=rigframe(room,i,seq,expected[i]);assert(uso4_rig_encode(&f,keys[i],packet));send_packet(players[i],host.endpoint,packet,sizeof packet);
  assert(rig_route(host,&r,&rr,++now,expected)==2);
  for(unsigned j=0;j<3;j++)if(j!=i){
   USO4RigFrame x;uint8_t b[USO4_RIG_SIZE+1];USO4Endpoint origin;ssize_t n=receive(players[j],b,sizeof b,&origin);
   assert(uso4_rig_peer_receive(&peers[j],&replay[j],b,(size_t)n,&origin,now,expected[i],&x));
   float world[USO4_RIG_BONES][16];assert(x.sender==i&&x.pose.slot==i&&x.rig==expected[i]&&x.seq==seq&&uso4_rig_world(&x,world));
   for(unsigned k=0;k<USO4_RIG_BONES;k++)assert(world[k][12]==(float)seq+(float)k/128.0f&&world[k][13]==15&&world[k][14]==20);
   if(seq==21&&i==0&&j==1)memcpy(saved,b,sizeof saved);
  }
  empty(players[i]);
 }
 assert(uso4_rig_encode(&f,keys[2],packet));send_packet(players[2],host.endpoint,packet,sizeof packet);assert(rig_route(host,&r,&rr,now,expected)==-1);
 f=rigframe(room,2,22,expected[2]);assert(uso4_rig_encode(&f,keys[2],packet));
 send_packet(attacker,host.endpoint,packet,sizeof packet);assert(rig_route(host,&r,&rr,now,expected)==-1);
 packet[249]^=1;send_packet(players[2],host.endpoint,packet,sizeof packet);assert(rig_route(host,&r,&rr,now,expected)==-1);
 f.rig=1234;assert(uso4_rig_encode(&f,keys[2],packet));send_packet(players[2],host.endpoint,packet,sizeof packet);assert(rig_route(host,&r,&rr,now,expected)==-1);
 f.rig=expected[2];f.root[12]+=1;assert(!uso4_rig_encode(&f,keys[2],packet)); /* mismatched pose/root */
 USO4RigFrame x;uint8_t b[USO4_RIG_SIZE+1];USO4Endpoint origin;ssize_t n;
 send_packet(host,players[1].endpoint,saved,sizeof saved);n=receive(players[1],b,sizeof b,&origin);assert(!uso4_rig_peer_receive(&peers[1],&replay[1],b,(size_t)n,&origin,now,expected[0],&x));
 send_packet(host,players[2].endpoint,saved,sizeof saved);n=receive(players[2],b,sizeof b,&origin);assert(!uso4_rig_peer_receive(&peers[2],&replay[2],b,(size_t)n,&origin,now,expected[0],&x));
 f=rigframe(room,2,22,expected[2]);assert(uso4_rig_encode(&f,keys[2],packet));
 send_packet(players[2],host.endpoint,packet,sizeof packet);assert(rig_route(host,&r,&rr,now+USO4_MEMBER_TTL_MS+1,expected)==-1);
 for(unsigned i=0;i<3;i++){empty(players[i]);close(players[i].fd);}close(host.fd);close(attacker.fd);
 puts("USO4R: 60 actual loopback rig poses / 120 authenticated full 66-bone deliveries; reconstruction exact fixture, rig mismatch, root mismatch, replay, spoof, tamper, TTL PASS");
 return 0;
}
