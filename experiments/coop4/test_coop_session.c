/* Integration of the real session software over actual local UDP sockets.
 * Every native callback below is a synthetic fixture, not original gameplay. */
#include "coop_session.h"
#include "coop_render_bridge.h"
#include "palette_math.h"
#include <arpa/inet.h>
#include <assert.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
typedef struct {int fd;USO4Endpoint ep;} Socket;
typedef struct {bool ready,has_witness;uint64_t matching;uint8_t type;USMObjObservation witness;unsigned poses,rigs;USMCoopRenderBridge render;} Native;
static bool ready_cb(void*x){return ((Native*)x)->ready;}
static bool match_cb(void*x,uint64_t id,uint8_t type){Native*n=x;return n->ready&&n->matching==id&&n->type==type;}
static bool verify_cb(void*x,const USMObjObservation*o){
 Native*n=x;const USMObjObservation*w=&n->witness;
 bool yes=n->has_witness&&n->ready&&w->event_id==o->event_id&&w->generation==o->generation&&w->action==o->action&&w->slot==o->slot&&w->type==o->type&&w->member_mask==o->member_mask&&w->checkpoint_count==o->checkpoint_count&&w->checkpoint==o->checkpoint;
 if(yes)n->has_witness=false;
 return yes;
}
static void pose_cb(void*x,uint8_t slot,const USO2Frame*p){Native*n=x;assert(slot<3&&p->slot==slot);n->poses++;}
static uint64_t expected_cb(void*x,uint8_t slot){return usm_coop_render_expected(&((Native*)x)->render,slot);}
static void rig_cb(void*x,const USO4RigFrame*f,const float world[66][16],uint64_t now){
 Native*n=x;assert(world[0][12]==f->root[12]&&usm_coop_render_accept(&n->render,f,now));n->rigs++;
}
static Socket bind_local(void){
 int fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);
 struct sockaddr_in a={0};a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(INADDR_LOOPBACK);assert(!bind(fd,(struct sockaddr*)&a,sizeof a));
 socklen_t len=sizeof a;assert(!getsockname(fd,(struct sockaddr*)&a,&len));
 return (Socket){.fd=fd,.ep={.ip={127,0,0,1},.port=ntohs(a.sin_port)}};
}
static void send_bytes(Socket src,USO4Endpoint ep,const uint8_t*b,size_t size){
 struct sockaddr_in a={0};a.sin_family=AF_INET;a.sin_port=htons(ep.port);memcpy(&a.sin_addr,ep.ip,4);
 assert(sendto(src.fd,b,size,0,(struct sockaddr*)&a,sizeof a)==(ssize_t)size);
}
static USO4Endpoint receive_bytes(Socket dst,uint8_t*b,size_t size){
 struct pollfd p={.fd=dst.fd,.events=POLLIN};assert(poll(&p,1,1000)==1&&(p.revents&POLLIN));
 struct sockaddr_in a={0};socklen_t l=sizeof a;assert(recvfrom(dst.fd,b,size,0,(struct sockaddr*)&a,&l)==(ssize_t)size);
 USO4Endpoint ep={.port=ntohs(a.sin_port)};memcpy(ep.ip,&a.sin_addr,4);return ep;
}
static unsigned slot_of(Socket players[3],USO4Endpoint e){for(unsigned i=0;i<3;i++)if(e.port==players[i].ep.port&&!memcmp(e.ip,players[i].ep.ip,4))return i;assert(0);return 3;}
static int route(Socket host,Socket players[3],USO4Router*r,USMCoopSession s[3],unsigned sender,uint8_t*b,uint64_t now,int drop,bool expect_accept){
 send_bytes(players[sender],host.ep,b,USO4_SIZE);
 uint8_t buf[USO4_SIZE];USO4Endpoint src=receive_bytes(host,buf,USO4_SIZE);USO4Delivery out[3];
 int n=uso4_route(r,buf,sizeof buf,&src,now,out);
 if(n<0)return n;
 for(int i=0;i<n;i++){
  unsigned k=slot_of(players,out[i].target);
  if((int)k==drop)continue;
  send_bytes(host,out[i].target,out[i].packet,USO4_SIZE);src=receive_bytes(players[k],buf,USO4_SIZE);
  bool ok=usm_coop_receive(&s[k],buf,sizeof buf,&src,now);
  assert(ok==expect_accept);
 }
 return n;
}
int main(void){
 const uint8_t room[16]={31},keys[3][32]={{11},{22},{33}};
 Socket host=bind_local(),players[3]={bind_local(),bind_local(),bind_local()};
 USO4Endpoint endpoints[3]={players[0].ep,players[1].ep,players[2].ep};
 USO4Router router;assert(uso4_router_init(&router,room,endpoints,keys,1,5000));
 static Native native[3]={{.ready=true,.matching=100,.type=USM_OBJ_CRIME},{.ready=true,.matching=100,.type=USM_OBJ_CRIME},{.ready=true,.matching=999,.type=USM_OBJ_CRIME}};
 USMCoopSession s[3],locked={0};uint8_t b[USO4_SIZE];
 static Native unbound={0};USMCoopNativeHooks bad={.native_ready=ready_cb,.verify_source=verify_cb,.match_original_event=match_cb,.remote_pose_telemetry=pose_cb,.ctx=&unbound};
 assert(!usm_coop_bind(&locked,0,room,keys[0],host.ep,1,5000,&bad)&&usm_coop_status(&locked)==USM_COOP_LOCKED);
 assert(!usm_coop_join(&locked,b));
 for(uint8_t i=0;i<3;i++){
  USMCoopNativeHooks h={.native_ready=ready_cb,.verify_source=verify_cb,.match_original_event=match_cb,.remote_pose_telemetry=pose_cb,.ctx=&native[i],.expected_rig=expected_cb,.remote_rig=rig_cb};
  assert(usm_coop_render_bind(&native[i].render,i,7,true));
  assert(usm_coop_bind(&s[i],i,room,keys[i],host.ep,1,5000,&h));
 }
 for(unsigned i=0;i<3;i++){assert(usm_coop_join(&s[i],b));assert(route(host,players,&router,s,i,b,2+i,-1,true)==(int)i);}
 USO4RigReplay router_rig;assert(uso4_rig_replay_init(&router_rig,room));const uint64_t expected[3]={7,7,7};
 for(unsigned k=1;k<=2;k++)for(unsigned i=1;i<=2;i++){
  USO4RigFrame f={.rig=7};f.pose=(USO2Frame){.skin=0,.world=USO2_CITY,.tick=100+k*50,.pos={(float)(i*20),15,20},.quat={0,0,0,1},.name="Fixture"};
  f.root[0]=f.root[5]=f.root[10]=f.root[15]=1;memcpy(f.root+12,f.pose.pos,12);
  float rel[66][16]={0};for(unsigned j=0;j<66;j++){rel[j][0]=rel[j][5]=rel[j][10]=rel[j][15]=1;}
  assert(usm_palette_rigid_encode((const float (*)[16])rel,66,f.payload,sizeof f.payload));
  uint8_t rigbytes[USO4_RIG_SIZE];assert(usm_coop_send_rig(&s[i],&f,rigbytes));
  send_bytes(players[i],host.ep,rigbytes,sizeof rigbytes);USO4Endpoint origin=receive_bytes(host,rigbytes,sizeof rigbytes);
  USO4RigDelivery d[2];uint64_t t=5+k;assert(uso4_rig_route(&router,&router_rig,rigbytes,sizeof rigbytes,&origin,t,expected,d)==2);
  for(unsigned j=0;j<2;j++){unsigned dest=slot_of(players,d[j].target);send_bytes(host,d[j].target,d[j].packet,sizeof rigbytes);origin=receive_bytes(players[dest],rigbytes,sizeof rigbytes);assert(usm_coop_receive_rig(&s[dest],rigbytes,sizeof rigbytes,&origin,t));}
 }
 assert(native[0].rigs==4);
 assert(native[0].render.bank.remote[0].name_seen&&native[0].render.bank.remote[1].name_seen);
 assert(native[0].render.bank.remote[0].stream.n&&native[0].render.bank.remote[1].stream.n);
 USMObjObservation begin={.event_id=100,.action=USM_OBJ_BEGIN,.type=USM_OBJ_CRIME,.member_mask=7,.checkpoint_count=3};
 assert(!usm_coop_host_source(&s[0],&begin));
 native[0].witness=begin;native[0].has_witness=true;assert(usm_coop_host_source(&s[0],&begin));
 assert(usm_coop_snapshot(&s[0],10,b));assert(route(host,players,&router,s,0,b,10,2,true)==2);
 assert(usm_coop_status(&s[1])==USM_COOP_MATCHED_OBJECTIVE&&usm_coop_status(&s[2])==USM_COOP_WAITING_EVENT);
 assert(!usm_coop_guest_request(&s[2],USO4_PROGRESS,1,b));
 assert(!usm_coop_snapshot(&s[0],100,b));
 assert(usm_coop_snapshot(&s[0],260,b));assert(route(host,players,&router,s,0,b,260,-1,true)==2);
 assert(s[2].objective.value.host_seq==1&&usm_coop_status(&s[2])==USM_COOP_WAITING_EVENT);
 native[2].matching=100;assert(usm_coop_status(&s[2])==USM_COOP_MATCHED_OBJECTIVE);
 assert(usm_coop_guest_request(&s[1],USO4_PROGRESS,1,b));assert(route(host,players,&router,s,1,b,270,-1,false)==1);
 assert(s[0].objective.value.progress[1]==0);
 USMObjObservation witnessed={.event_id=100,.generation=1,.action=USM_OBJ_PROGRESS,.slot=1,.checkpoint=1};
 native[0].witness=witnessed;native[0].has_witness=true;
 assert(usm_coop_guest_request(&s[1],USO4_PROGRESS,1,b));assert(route(host,players,&router,s,1,b,271,-1,true)==1);
 assert(s[0].objective.value.progress[1]==1);
 assert(usm_coop_snapshot(&s[0],272,b));assert(route(host,players,&router,s,0,b,272,-1,true)==2);
 for(unsigned i=0;i<3;i++)assert(s[i].objective.value.progress[1]==1&&s[i].objective.value.host_seq==2);
 native[2].ready=false;assert(usm_coop_status(&s[2])==USM_COOP_LOCKED);assert(!usm_coop_guest_request(&s[2],USO4_PROGRESS,1,b));
 for(unsigned i=0;i<3;i++){usm_coop_unbind(&s[i]);assert(usm_coop_status(&s[i])==USM_COOP_LOCKED);close(players[i].fd);}close(host.fd);
 puts("COOP SESSION PASS 3 real UDP participants, lost host revision retransmit, original-event mismatch waits, unverified client rejected, host witness converges all, native lock, two authenticated rigid-pose streams reach original peer bank");
}
