#include "coop_session.h"
#include <string.h>
#define SNAPSHOT_PERIOD_MS UINT64_C(250)
static bool ready(const USMCoopSession*s){
 return s&&s->active&&s->hooks.native_ready&&s->hooks.native_ready(s->hooks.ctx);
}
static USO4Objective as_wire(const USMSharedObjective*v){
 USO4Objective w={.event_id=v->event_id,.generation=v->generation,.host_seq=v->host_seq,.type=v->type,.status=v->status,.member_mask=v->member_mask,.checkpoint_count=v->checkpoint_count,.disconnected_mask=v->disconnected_mask};
 memcpy(w.progress,v->progress,sizeof w.progress);memcpy(w.finish_order,v->finish_order,sizeof w.finish_order);return w;
}
static USMSharedObjective as_model(const USO4Objective*w){
 USMSharedObjective v={.event_id=w->event_id,.generation=w->generation,.host_seq=w->host_seq,.type=w->type,.status=w->status,.member_mask=w->member_mask,.checkpoint_count=w->checkpoint_count,.disconnected_mask=w->disconnected_mask};
 memcpy(v.progress,w->progress,sizeof v.progress);memcpy(v.finish_order,w->finish_order,sizeof v.finish_order);return v;
}
static bool same(const USMSharedObjective*a,const USMSharedObjective*b){
 return a->event_id==b->event_id&&a->generation==b->generation&&a->host_seq==b->host_seq&&a->type==b->type&&a->status==b->status&&a->member_mask==b->member_mask&&a->checkpoint_count==b->checkpoint_count&&a->disconnected_mask==b->disconnected_mask&&!memcmp(a->progress,b->progress,sizeof a->progress)&&!memcmp(a->finish_order,b->finish_order,sizeof a->finish_order);
}
bool usm_coop_bind(USMCoopSession*s,uint8_t slot,const uint8_t room[16],const uint8_t key[32],USO4Endpoint router,uint64_t now,uint64_t room_ms,const USMCoopNativeHooks*h){
 if(!s)return false;
 memset(s,0,sizeof *s);
 if(!h||!h->native_ready||!h->match_original_event||(slot==0&&!h->verify_source)||!h->native_ready(h->ctx))return false;
 if(!uso4_peer_init(&s->peer,slot,room,key,router,now,room_ms)||!uso4_rig_replay_init(&s->rig_replay,room)||!usm_obj_init(&s->objective,slot,h->verify_source,h->ctx)){usm_coop_unbind(s);return false;}
 s->hooks=*h;s->rig_tx_seq=1;s->active=true;return true;
}
void usm_coop_unbind(USMCoopSession*s){
 if(!s)return;
 volatile unsigned char*p=(volatile unsigned char*)s;for(size_t i=0;i<sizeof *s;i++)p[i]=0;
}
USMCoopStatus usm_coop_status(const USMCoopSession*s){
 if(!ready(s))return USM_COOP_LOCKED;
 const USMSharedObjective*v=&s->objective.value;
 if(!usm_obj_snapshot_valid(v)||!(v->member_mask&(1u<<s->peer.slot))||(v->disconnected_mask&(1u<<s->peer.slot))||
     !s->hooks.match_original_event(s->hooks.ctx,v->event_id,v->type))return USM_COOP_WAITING_EVENT;
 return USM_COOP_MATCHED_OBJECTIVE; /* Not proof of NPC/entity replication or persistent completion. */
}
static bool begin_frame(USMCoopSession*s,USO4Frame*f,uint8_t kind){
 if(!ready(s)||!f||s->tx_seq==UINT64_MAX)return false;
 *f=(USO4Frame){.kind=kind,.sender=s->peer.slot,.target=USO4_UPSTREAM,.seq=s->tx_seq+1};
 memcpy(f->room,s->peer.room,16);return true;
}
static bool finish_frame(USMCoopSession*s,USO4Frame*f,uint8_t*out){
 if(!out||!uso4_encode(f,s->peer.key,out))return false;
 s->tx_seq=f->seq;return true;
}
bool usm_coop_join(USMCoopSession*s,uint8_t out[USO4_SIZE]){
 USO4Frame f;return begin_frame(s,&f,USO4_JOIN)&&finish_frame(s,&f,out);
}
bool usm_coop_host_source(USMCoopSession*s,const USMObjObservation*o){
 if(!ready(s)||s->peer.slot!=USO4_HOST||!o)return false;
 if(!usm_obj_host_source(&s->objective,o))return false;
 s->dirty=true;return true;
}
bool usm_coop_receive(USMCoopSession*s,const uint8_t*b,size_t n,const USO4Endpoint*src,uint64_t now){
 if(!ready(s))return false;
 USO4Frame f;if(!uso4_peer_receive(&s->peer,b,n,src,now,&f))return false;
 switch(f.kind){
 case USO4_JOIN:case USO4_BYE:return true; /* Disconnect commit must come from verified host/session evidence. */
 case USO4_POSE:
  if(s->hooks.remote_pose_telemetry)s->hooks.remote_pose_telemetry(s->hooks.ctx,f.sender,&f.pose);
  return true;
 case USO4_REQUEST:{
  if(s->peer.slot!=0)return false;
  USMObjRequest r={.event_id=f.request.event_id,.generation=f.request.generation,.action=f.request.action,.checkpoint=f.request.checkpoint};
  if(!usm_obj_host_request(&s->objective,f.sender,&r))return false;
  s->dirty=true;return true;
 }
 case USO4_SNAPSHOT:{
  if(s->peer.slot==0||f.sender!=0)return false;
  USMSharedObjective v=as_model(&f.objective);
  if(same(&s->objective.value,&v))return true; /* retransmission, not another commit */
  return usm_obj_apply_snapshot(&s->objective,0,&v);
 }
 default:return false;
 }
}
bool usm_coop_snapshot(USMCoopSession*s,uint64_t now,uint8_t out[USO4_SIZE]){
 if(!ready(s)||s->peer.slot||!usm_obj_snapshot_valid(&s->objective.value)||now<s->peer.last_clock||now>=s->peer.deadline||
    (s->has_sent&&now<s->last_snapshot_ms)||
    (s->has_sent&&!s->dirty&&now-s->last_snapshot_ms<SNAPSHOT_PERIOD_MS))return false;
 USO4Frame f;if(!begin_frame(s,&f,USO4_SNAPSHOT))return false;
 f.objective=as_wire(&s->objective.value);
 if(!finish_frame(s,&f,out))return false;
 s->dirty=false;s->has_sent=true;s->last_snapshot_ms=now;return true;
}
bool usm_coop_guest_request(USMCoopSession*s,uint8_t action,uint16_t checkpoint,uint8_t out[USO4_SIZE]){
 if(!ready(s)||s->peer.slot==0||usm_coop_status(s)!=USM_COOP_MATCHED_OBJECTIVE)return false;
 const USMSharedObjective*v=&s->objective.value;
 if(v->status!=USM_OBJ_ACTIVE||v->finish_order[s->peer.slot]||checkpoint>v->checkpoint_count)return false;
 if(action==USO4_PROGRESS){if(checkpoint!=v->progress[s->peer.slot]+1)return false;}
 else if(action==USO4_FINISH){if(v->type!=USM_OBJ_RACE||checkpoint!=v->checkpoint_count||v->progress[s->peer.slot]!=checkpoint)return false;}
 else return false;
 USO4Frame f;if(!begin_frame(s,&f,USO4_REQUEST))return false;
 f.request=(USO4Request){.event_id=v->event_id,.generation=v->generation,.action=action,.checkpoint=checkpoint};
 return finish_frame(s,&f,out);
}
bool usm_coop_send_pose(USMCoopSession*s,const USO2Frame*pose,uint8_t out[USO4_SIZE]){
 USO4Frame f;if(!pose||!begin_frame(s,&f,USO4_POSE))return false;
 f.pose=*pose;f.pose.kind=USO2_POSE;f.pose.slot=s->peer.slot;f.pose.seq=(uint32_t)f.seq;
 memcpy(f.pose.room,s->peer.room,16);return finish_frame(s,&f,out);
}

bool usm_coop_receive_rig(USMCoopSession*s,const uint8_t*b,size_t n,const USO4Endpoint*src,uint64_t now){
 if(!ready(s)||!b||n!=USO4_RIG_SIZE||b[6]>=USO4_SLOTS||b[6]==s->peer.slot||!s->hooks.expected_rig||!s->hooks.remote_rig)return false;
 const uint64_t expected=s->hooks.expected_rig(s->hooks.ctx,b[6]);
 USO4RigFrame f;
 if(!expected||!uso4_rig_peer_receive(&s->peer,&s->rig_replay,b,n,src,now,expected,&f))return false;
 float world[USO4_RIG_BONES][16];
 if(!uso4_rig_world(&f,world))return false;
 s->hooks.remote_rig(s->hooks.ctx,&f,(const float (*)[16])world,now);
 return true;
}
bool usm_coop_send_rig(USMCoopSession*s,const USO4RigFrame*rig,uint8_t out[USO4_RIG_SIZE]){
 if(!ready(s)||!rig||!out||!s->hooks.expected_rig||!s->rig_tx_seq||s->rig_tx_seq==UINT64_MAX)return false;
 uint64_t expected=s->hooks.expected_rig(s->hooks.ctx,s->peer.slot);
 if(!expected||rig->rig!=expected)return false;
 USO4RigFrame f=*rig;f.sender=s->peer.slot;f.target=USO4_UPSTREAM;f.seq=s->rig_tx_seq;
 f.pose.kind=USO2_POSE;f.pose.slot=f.sender;f.pose.seq=(uint32_t)f.seq;
 memcpy(f.room,s->peer.room,16);memcpy(f.pose.room,s->peer.room,16);
 if(!uso4_rig_encode(&f,s->peer.key,out))return false;
 s->rig_tx_seq++;return true;
}
