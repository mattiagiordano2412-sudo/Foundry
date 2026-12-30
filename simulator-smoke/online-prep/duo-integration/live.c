/* Private two-process host test only. 66 canonical row-affines, same original resource. */
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdio.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <fcntl.h>
#include "playout.h"
#include "web_path.h"
static WebQueue web_remote;static WebPath web_source;
void live_web_source(const WebPath*w){web_source=w?*w:(WebPath){0};}
bool live_web_sample(unsigned seq,uint64_t now,const float*r,WebPath*w){
 if(seq!=stream.web_a||!stream.playing||!stream.n)return false;
 bool ok=web_select_playout(&web_remote,stream.web_a,stream.web_b,stream.web_alpha,stream.web_anim_a,stream.web_anim_b,now/1000000,r,w);
 if(!ok&&stream.web_anim_a==1){static unsigned logs;if(logs++<200){const WebSample*a=&web_remote.slots[seq%WEB_HISTORY];fprintf(stderr,"[WEBALIGN] a=%u b=%u alpha=%.3f anim=%u/%u exact=%u age=%llu dist=%.3f\n",seq,stream.web_b,stream.web_alpha,stream.web_anim_a,stream.web_anim_b,a->used&&a->seq==seq,(unsigned long long)(a->used&&now/1000000>=a->time?now/1000000-a->time:0),a->used&&a->seq==seq?(double)web_distance(a->w.p[0],r):-1.);}}
 return ok;
}
#ifdef __APPLE__
#include <CommonCrypto/CommonHMAC.h>
#else
#include <openssl/hmac.h>
#include <openssl/crypto.h>
#endif
#include "uso2_wire.h"
#include "palette_math.h"
typedef struct {
 uint32_t magic,slot,seq,index;
 uint64_t rig;
 uint8_t meta[USO2_SIZE];
 float root[16];
 uint8_t payload[924];
 uint8_t mac[32];
} Packet;
enum {DUO_PACKET_WIRE_SIZE=1188};
_Static_assert(sizeof(float)==4 && offsetof(Packet,meta)==24 && offsetof(Packet,root)==168 &&
 offsetof(Packet,payload)==232 && offsetof(Packet,mac)==1156 && offsetof(Packet,mac)+32==DUO_PACKET_WIRE_SIZE,
 "Canonical little-endian peer packet offsets");
#if __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error Unsupported peer packet byte order
#endif
#include "lan.h"
#include "duo_link.h"
#include "duo_config.h"
#include "duo_rule_session.h"
#include "objective_runtime.h"
static DuoLAN conn={.fd=-1};
static DuoLink invited={.fd=-1};static bool inviteMode;static uint8_t activeRoom[16];
static int slot;
static unsigned char key[32], priorRoom[16];
static bool priorRoomValid;
static char liveName[32];
static DRSession objectives;
static DRRules objective_rules;
static DRPersist objective_save={.dir=-1};
static uint8_t objective_digest[32];
static bool objective_opt_in,objective_store_failed,objective_saved;
static uint64_t objective_sent,objective_city_seen;
static float objective_pos[3];
bool live_objectives_enabled(void){return dr_obj_enabled();}

static bool setup(uint64_t now){
 DuoConfig c;extern bool duo_take_selected(DuoConfig*);
 if(duo_take_selected(&c)){
  extern int duo_role(void);slot=duo_role()-1;
  bool ok=slot==(int)c.role&&(!priorRoomValid||memcmp(priorRoom,c.invite.room,16))&&duo_link_begin(&invited,&c.invite,slot,0,now/1000000);
  if(ok){memcpy(liveName,c.name,32);memcpy(key,c.invite.key,32);memcpy(activeRoom,c.invite.room,16);memcpy(priorRoom,c.invite.room,16);priorRoomValid=true;inviteMode=true;}
  volatile unsigned char*p=(volatile unsigned char*)&c;for(size_t i=0;i<sizeof c;i++)p[i]=0;
  return ok;
 }
 const char *inputName=getenv("DUO_NAME");if(!inputName||strlen(inputName)>20)return false;
 memset(liveName,0,sizeof liveName);memcpy(liveName,inputName,strlen(inputName));if(!uso2_name_valid(liveName))return false;

 const char*code=getenv("DUO_INVITE");
 if(code&&*code){
  DuoInvite i;extern int duo_role(void);slot=duo_role()-1;
  if(slot<0||slot>1||!duo_invite_decode(code,&i)||priorRoomValid&&!memcmp(priorRoom,i.room,16))return false;
  if(!duo_link_begin(&invited,&i,slot,0,now/1000000))return false;
  memcpy(key,i.key,32);memcpy(activeRoom,i.room,16);memcpy(priorRoom,i.room,16);priorRoomValid=true;inviteMode=true;return true;
 }
 const char *k=getenv("DUO_KEY"),*p=getenv("DUO_PORT"),*ip=getenv("DUO_IP");
 if(!k||strlen(k)!=64||!p||atoi(p)<1025||atoi(p)>65531)return false;
 extern int duo_role(void);slot=duo_role()-1;if(slot<0||slot>1)return false;
 for(int i=0;i<32;i++)if(sscanf(k+2*i,"%2hhx",&key[i])!=1)return false;
 unsigned char room[16]={1};const char *roomtext=getenv("DUO_ROOM");
 if(!roomtext||strlen(roomtext)!=32)return false;
 for(int i=0;i<16;i++)if(sscanf(roomtext+2*i,"%2hhx",&room[i])!=1)return false;
 if(priorRoomValid&&!memcmp(priorRoom,room,16))return false;
 bool ok=duo_open(&conn,ip?ip:"127.0.0.1",atoi(p)+slot,atoi(p)+(getenv("DUO_PROXY")?2+slot:1-slot),slot,room,key);
 if(ok){memcpy(priorRoom,room,16);memcpy(activeRoom,room,16);priorRoomValid=true;}return ok;
}
static bool online_ready(uint64_t now){
 if(!inviteMode)return true;
 bool was=invited.pair.pinned;
 bool ok=duo_link_poll(&invited,now/1000000);
 if(ok&&!was)fprintf(stderr,"[INVITE] authenticated challenge completed, role=%d\n",slot);
 return ok;
}
static bool send_wire(const void*p,size_t n){return inviteMode?duo_link_write(&invited,p,n):duo_write_packet(&conn,p,n);}
static int receive_wire(void*p,size_t n,uint64_t now){return inviteMode?duo_link_read(&invited,p,n,now/1000000):duo_read_packet(&conn,p,n);}
static int signPacket(const Packet*b,unsigned char*out){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,key,32,b,offsetof(Packet,mac),out);return 1;
#else
 unsigned n=0;return HMAC(EVP_sha256(),key,32,(void*)b,offsetof(Packet,mac),out,&n)&&n==32;
#endif
}
static bool objective_mac(const uint8_t k[32],const void*p,size_t n,uint8_t out[32]){
#ifdef __APPLE__
 CCHmac(kCCHmacAlgSHA256,k,32,p,n,out);return true;
#else
 unsigned z=0;return HMAC(EVP_sha256(),k,32,p,n,out,&z)&&z==32;
#endif
}
static bool objective_ready(void){return !objective_opt_in||(!objective_store_failed&&objectives.status==DRS_READY);}
static void objective_publish(void){
 if(!objective_opt_in)return;unsigned status=OBJ_WAITING;uint32_t score=slot==0?objectives.state.score:objectives.remote_score;
 if(objective_store_failed)status=OBJ_STORAGE;
 else if(objectives.status==DRS_INCOMPATIBLE)status=OBJ_INCOMPATIBLE;
 else if(objectives.status==DRS_EXPIRED)status=OBJ_EXPIRED;
 else if(objectives.status==DRS_READY){
  bool done=slot==0?objectives.state.complete:objectives.remote_complete;
  status=done?OBJ_COMPLETE:(slot==0?!objectives.state.active:objectives.remote_expired)?OBJ_EXPIRED:OBJ_ACTIVE;
 }
 dr_obj_publish(status,score,&objective_rules,objective_city_seen?objective_pos:NULL);
}
static void objective_completed(void){
 if(slot==0&&objectives.state.complete&&!objective_saved&&!objective_store_failed){
  if(drp_commit(&objective_save,&objective_rules,&objectives.state))objective_saved=true;
  else{objective_store_failed=true;objectives.status=DRS_INCOMPATIBLE;objectives.state.active=false;objectives.state.complete=false;objectives.state.score=objective_save.old.score;}
 }
}
static void objective_tick(uint64_t now){
 if(!objective_opt_in)return;
 uint64_t ms=now/1000000;
 if(objectives.status==DRS_OFF){
  if(!inviteMode||!invited.pair.pinned){dr_obj_publish(OBJ_INCOMPATIBLE,0,NULL,NULL);return;}
  uint8_t binding[32];memcpy(binding,invited.pair.client,16);memcpy(binding+16,invited.pair.host,16);
  if(!drs_init(&objectives,&objective_rules,activeRoom,binding,objective_digest,key,slot,1,ms,objective_mac)){objective_store_failed=true;objective_publish();return;}
  if(slot==0){
   if(!drp_open(&objective_save,&objective_rules,objective_digest,true)){objective_store_failed=true;objectives.status=DRS_INCOMPATIBLE;}
   else objectives.state.score=objective_save.old.score;
  }
 }
 drs_tick(&objectives,ms);objective_completed();
 if(!objective_sent||now-objective_sent>=250000000ull){
  uint8_t p[DRS_PACKET];if(drs_send(&objectives,p,ms))send_wire(p,sizeof p);objective_sent=now;
 }
 objective_publish();
}
static int unequal(const uint8_t*a,const uint8_t*b,int n){unsigned d=0;while(n--)d|=*a++^*b++;return d!=0;}
static bool valid(const float *m,float bound){
 for(int i=0;i<16;i++)if(!isfinite(m[i])||fabsf(m[i])>(i>=12?bound:2))return false;
 return fabsf(m[3])+fabsf(m[7])+fabsf(m[11])+fabsf(m[15]-1)<.001f;
}
static bool ready,attempt;
static uint64_t activeRig;
static uint32_t seq,last,building,mask;
static uint64_t seen;
static float partial[66][16],partialRoot[16];
static unsigned rx,count,state=99;
static void live_receive(uint64_t now,uint64_t rig);
static uint64_t tx,lastPulse;
static uint32_t pulseSeq,heard;
static unsigned lastAnim;
void live_close(void){
 drs_reset(&objectives);drp_close(&objective_save);memset(&objective_rules,0,sizeof objective_rules);memset(objective_digest,0,sizeof objective_digest);
 objective_opt_in=objective_store_failed=objective_saved=false;objective_sent=objective_city_seen=0;dr_obj_reset();

 if(ready){if(inviteMode)duo_link_close(&invited);else duo_close(&conn);}
 memset(&web_remote,0,sizeof web_remote);memset(&web_source,0,sizeof web_source);
 inviteMode=false;memset(activeRoom,0,sizeof activeRoom);memset(liveName,0,sizeof liveName);
 ready=attempt=false;memset(&stream,0,sizeof stream);memset(key,0,sizeof key);tx=lastPulse=0;
 activeRig=0;seq=last=building=mask=pulseSeq=heard=lastAnim=0;seen=0;rx=count=0;state=99;
}
void live_pulse(uint64_t now){
 if(!ready||!activeRig||!online_ready(now))return;
 objective_tick(now);
 live_receive(now,activeRig);
 objective_completed();objective_publish();
 if(!objective_ready())return;
 playout_poll(&stream,now/1000000);
 if(!tx||now-tx<240000000||now-lastPulse<300000000)return;
 Packet p;memset(&p,0,sizeof p);p.magic=0x324f5355;p.slot=slot;p.seq=++pulseSeq;p.index=6;
 memcpy(p.meta,activeRoom,16);
 if(signPacket(&p,p.mac))send_wire(&p,DUO_PACKET_WIRE_SIZE);
 lastPulse=now;
}
bool livePose(unsigned mode,uint64_t rig,uint64_t now,const float r[16],const float w[66][16],float out[16],float bones[66][16],unsigned *sample){

 if(!attempt){attempt=true;objective_opt_in=dr_obj_rule(&objective_rules,objective_digest);ready=setup(now);}
 if(objective_opt_in&&!ready){dr_obj_publish(OBJ_INCOMPATIBLE,0,NULL,NULL);return false;}
 if(!ready||!valid(r,5000))return false;
 activeRig=rig;
 if(!online_ready(now))return false;
 if(objective_opt_in){objective_city_seen=now;memcpy(objective_pos,r+12,sizeof objective_pos);objective_tick(now);live_receive(now,rig);objective_completed();objective_publish();if(!objective_ready())return false;}
 if(now-tx>=33000000){
  Packet packet;memset(&packet,0,sizeof packet);packet.magic=0x324f5355;packet.slot=slot;packet.seq=++seq;packet.rig=rig;
  USO2Frame f={.kind=USO2_POSE,.world=USO2_CITY,.slot=slot,.anim=mode,.seq=seq,.tick=now/1000000};
  memcpy(f.room,activeRoom,16);memcpy(f.pos,r+12,12);f.quat[3]=1;
  memcpy(f.name,liveName,32);if(!uso2_encode(&f,key,packet.meta))return false;
  if(objective_opt_in&&slot==0)drs_pose(&objectives,0,seq,r+12,true,now/1000000);
  objective_completed();
  memcpy(packet.root,r,64);float rel[66][16];
  bool rigid=usm_palette_relative(r,w,66,rel)&&usm_palette_rigid_encode(rel,66,packet.payload,924);
  for(int n=0;n<(rigid?1:5);n++){
   if(!rigid){packet.index=n+1;memset(packet.payload,0,924);memcpy(packet.payload,w+14*n,n==4?640:896);}
   if(signPacket(&packet,packet.mac))send_wire(&packet,DUO_PACKET_WIRE_SIZE);
  }
  if(mode&&web_source.visible){
   packet.index=7;memset(packet.payload,0,sizeof packet.payload);
   if(web_path_encode(&web_source,r+12,packet.payload)&&signPacket(&packet,packet.mac)){
    if(send_wire(&packet,DUO_PACKET_WIRE_SIZE))fprintf(stderr,"[WEBTX] seq=%u first=%.3f %.3f %.3f last=%.3f %.3f %.3f\n",packet.seq,(double)web_source.p[0][0],(double)web_source.p[0][1],(double)web_source.p[0][2],(double)web_source.p[3][0],(double)web_source.p[3][1],(double)web_source.p[3][2]);
   }
  }
  tx=now;
 }
 live_receive(now,rig);
 if(++count%250==0)fprintf(stderr,"[PLAY] frames=%u mix=%u held=%u late=%u reorder=%u disconnect=%u delay=%.1f\n",count,stream.blends,stream.held,stream.late,stream.reorders,stream.disconnects,stream.delay);
 bool shown=present_pose(&stream,now/1000000,out,bones,sample);
 if(count%250==0)fprintf(stderr,"[SMOOTH] steps=%u holds=%u fast=%u back=%u trim=%u fallback=%u gap=%u stale=%u resume=%u\n",stream.clock_steps,stream.clock_holds,stream.clock_fast,stream.clock_back,stream.clock_trim,stream.matrix_fallback,stream.gap_skip,stream.stale,stream.resumes);
 return shown;
}

static void live_receive(uint64_t now,uint64_t rig){
 for(int i=0;i<64;i++){
  Packet b;unsigned char tag[32];
  int n=receive_wire(&b,DUO_PACKET_WIRE_SIZE,now);if(n<0)break;
  if(n>0&&!memcmp(&b,"DRP1",4)){if(objective_opt_in){drs_receive(&objectives,(const uint8_t*)&b,DRS_PACKET,now/1000000);objective_publish();}continue;}
  if(!objective_ready())continue;
  if(n==0||b.magic!=0x324f5355||b.slot!=1-slot||b.index>7||!signPacket(&b,tag)||unequal(tag,b.mac,32))continue;
  if(b.index==6){
   if(!memcmp(b.meta,activeRoom,16)&&uso2_newer(b.seq,heard,heard!=0)){
    heard=b.seq;stream.pulse=now/1000000;
    if(heard%10==1)fprintf(stderr,"[PULSE] alive %u\n",heard);
   }
   continue;
  }
  if(b.rig!=rig){static bool once;if(!once)fprintf(stderr,"[LIVE] rig mismatch\n");once=true;continue;}
  USO2Frame f;
  if(!uso2_decode(b.meta,sizeof b.meta,key,activeRoom,&f)||f.slot!=b.slot||f.seq!=b.seq||memcmp(f.pos,b.root+12,12)||!valid(b.root,5000))continue;
  if(b.index==7){
   bool zero=true;for(size_t k=WEB_DATA_BYTES;k<sizeof b.payload;k++)if(b.payload[k]){zero=false;break;}
   WebPath w;if(zero&&f.anim==1&&web_path_decode(b.payload,WEB_DATA_BYTES,b.root+12,&w)&&w.visible&&web_queue_add(&web_remote,b.seq,now/1000000,&w)){fprintf(stderr,"[WEBRX] seq=%u\n",b.seq);}
   continue;
  }
  int32_t step=(int32_t)(b.seq-last);
  if(seen&&step<=0&&(step<=-64||(seen&(1ull<<(-step)))))continue;
  if(b.index==0){
   float rel[66][16];if(!usm_palette_rigid_decode(b.payload,924,66,rel)||!usm_palette_world(b.root,rel,66,partial))continue;
  }else{
   if(b.seq!=building){if(!uso2_newer(b.seq,building,mask!=0))continue;building=b.seq;mask=0;memcpy(partialRoot,b.root,64);}
   if(memcmp(partialRoot,b.root,64))continue;
   memcpy(partial+(b.index-1)*14,b.payload,b.index==5?640:896);
   mask|=1u<<(b.index-1);if(mask!=31)continue;
  }
  bool ok=true;
  for(int j=0;j<66;j++){ok&=valid(partial[j],5000);for(int a=12;a<15;a++)ok&=fabsf(partial[j][a]-b.root[a])<16;}
  if(!ok)continue;
  if(!seen||step>0){seen=!seen||step>=64?1:(seen<<step)|1;last=b.seq;}
  else seen|=1ull<<(-step);
  if(!queue_pose_anim(&stream,now/1000000,f.tick,b.seq,f.anim,b.root,partial))continue;
  if(objective_opt_in&&slot==0&&objective_city_seen&&now>=objective_city_seen&&now-objective_city_seen<350000000ull){
   drs_pose(&objectives,1,b.seq,b.root+12,true,now/1000000);objective_completed();objective_publish();
  }
  if(lastAnim&&(int32_t)(b.seq-lastAnim)<=0)continue;lastAnim=b.seq;
  extern void duo_remote_name(const char*);duo_remote_name(f.name);
  if(state!=f.anim){fprintf(stderr,"[DUO] authenticated name=%s swing=%u seq=%u\n",f.name,f.anim,b.seq);state=f.anim;}
  mask=0;
  if(++rx<=3||rx%20==0)fprintf(stderr,"[LIVE] remote=%u seq=%u rx=%u mode=%s root=%.3f %.3f %.3f\n",b.slot,last,rx,b.index?"float":"rigid",b.root[12],b.root[13],b.root[14]);
 }
}
