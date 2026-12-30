/* Integration of actual USO4 transport + objective reducer. Synthetic observations
 * are intentionally not game adapters: no actual crime/race result is inferred. */
#include "uso4_wire.h"
#include "shared_objective.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

static const uint8_t room[16]={31},keys[3][32]={{11},{22},{33}};
static const USO4Endpoint router_ep={{127,0,0,1},11000},
 players[3]={{{127,0,0,1},11001},{{127,0,0,1},11002},{{127,0,0,1},11003}};
static USO4Router router; static USO4Peer peer[3];static USMObjState obj[3];
static uint64_t now=1,seq[3];
static USMObjObservation witnessed;static bool witness_ready;
static bool verify(void *unused,const USMObjObservation *event){
 (void)unused;bool ok=witness_ready&&event->action==witnessed.action&&event->event_id==witnessed.event_id&&event->generation==witnessed.generation&&event->slot==witnessed.slot&&event->checkpoint==witnessed.checkpoint&&event->type==witnessed.type&&event->member_mask==witnessed.member_mask&&event->checkpoint_count==witnessed.checkpoint_count;
 if(ok)witness_ready=false;
 return ok;
}
static USO4Frame frame(unsigned sender,unsigned kind){
 USO4Frame f={.sender=sender,.kind=kind,.target=USO4_UPSTREAM,.seq=++seq[sender]};
 memcpy(f.room,room,16);return f;
}
static int route(USO4Frame *f,USO4Delivery out[3]){
 uint8_t b[USO4_SIZE];assert(uso4_encode(f,keys[f->sender],b));return uso4_route(&router,b,sizeof b,&players[f->sender],now++,out);
}
static unsigned slot(USO4Endpoint ep){for(unsigned i=0;i<3;i++)if(ep.port==players[i].port&&!memcmp(ep.ip,players[i].ip,4))return i;assert(0);return 3;}
static bool receive(unsigned s,const USO4Delivery*d,USO4Frame*f){assert(s==slot(d->target));return uso4_peer_receive(peer+s,d->packet,USO4_SIZE,&router_ep,now,f);}
static USO4Objective wire_value(const USMSharedObjective *v){
 USO4Objective w={.event_id=v->event_id,.generation=v->generation,.host_seq=v->host_seq,.type=v->type,.status=v->status,.member_mask=v->member_mask,.checkpoint_count=v->checkpoint_count,.disconnected_mask=v->disconnected_mask};memcpy(w.progress,v->progress,sizeof w.progress);memcpy(w.finish_order,v->finish_order,sizeof w.finish_order);return w;
}
static USMSharedObjective model_value(const USO4Objective *w){
 USMSharedObjective v={.event_id=w->event_id,.generation=w->generation,.host_seq=w->host_seq,.type=w->type,.status=w->status,.member_mask=w->member_mask,.checkpoint_count=w->checkpoint_count,.disconnected_mask=w->disconnected_mask};memcpy(v.progress,w->progress,sizeof v.progress);memcpy(v.finish_order,w->finish_order,sizeof v.finish_order);return v;
}
static bool same(const USMSharedObjective *a,const USMSharedObjective *b){
 return a->event_id==b->event_id&&a->generation==b->generation&&a->host_seq==b->host_seq&&a->type==b->type&&a->status==b->status&&a->member_mask==b->member_mask&&a->checkpoint_count==b->checkpoint_count&&a->disconnected_mask==b->disconnected_mask&&!memcmp(a->finish_order,b->finish_order,sizeof a->finish_order)&&!memcmp(a->progress,b->progress,sizeof a->progress);
}
static void apply(unsigned s,const USO4Delivery*d){
 USO4Frame f;assert(receive(s,d,&f)&&f.sender==0&&f.kind==USO4_SNAPSHOT);
 USMSharedObjective v=model_value(&f.objective);assert(usm_obj_apply_snapshot(obj+s,f.sender,&v));assert(same(&obj[s].value,&obj[0].value));
}
static int publish(USO4Delivery out[3]){
 USO4Frame f=frame(0,USO4_SNAPSHOT);f.objective=wire_value(&obj[0].value);return route(&f,out);
}
static void publish_all(unsigned expected){
 USO4Delivery out[3];int n=publish(out);assert(n==(int)expected);for(int i=0;i<n;i++)apply(slot(out[i].target),out+i);
}
static USMObjObservation action(unsigned a,unsigned who,unsigned cp){
 return (USMObjObservation){.event_id=obj[0].value.event_id,.generation=obj[0].value.generation,.action=a,.slot=who,.checkpoint=cp};
}
static void commit_as(unsigned sender,USMObjObservation o){
 witnessed=o;witness_ready=true;
 if(sender==0){assert(usm_obj_host_source(obj,&o));}
 else{USMObjRequest r={.event_id=o.event_id,.generation=o.generation,.action=o.action,.checkpoint=o.checkpoint};assert(usm_obj_host_request(obj,sender,&r));}
 assert(!witness_ready);
}
static void refuse_as(unsigned sender,USMObjObservation o){
 USMSharedObjective before=obj[0].value;assert(!usm_obj_host_observe(obj,sender,&o));assert(same(&before,&obj[0].value));
}
static void begin(unsigned type,uint64_t id){
 USMObjObservation o={.event_id=id,.action=USM_OBJ_BEGIN,.type=type,.member_mask=7,.checkpoint_count=2};
 refuse_as(1,o);commit_as(0,o);
}
static void join(unsigned who){
 USO4Delivery out[3];USO4Frame f=frame(who,USO4_JOIN);int n=route(&f,out);assert(n>=0);
 for(int i=0;i<n;i++){
  unsigned s=slot(out[i].target);USO4Frame got;assert(receive(s,out+i,&got));
  if(got.kind==USO4_SNAPSHOT){USMSharedObjective v=model_value(&got.objective);assert(usm_obj_apply_snapshot(obj+s,got.sender,&v));assert(same(&obj[s].value,&obj[0].value));}
  else assert(got.kind==USO4_JOIN);
 }
}
static void guest_request(unsigned who,unsigned a,unsigned cp,bool host_observed){
 USO4Frame req=frame(who,USO4_REQUEST);req.request=(USO4Request){.event_id=obj[0].value.event_id,.generation=obj[0].value.generation,.action=a,.checkpoint=cp};USO4Delivery out[3];
 USMSharedObjective before=obj[0].value;assert(route(&req,out)==1&&slot(out[0].target)==0);
 USO4Frame got;assert(receive(0,out,&got)&&got.sender==who&&got.kind==USO4_REQUEST);
 USMObjObservation o={.event_id=got.request.event_id,.generation=got.request.generation,.slot=got.sender,.action=got.request.action,.checkpoint=got.request.checkpoint};
 assert(same(&before,&obj[0].value));
 if(host_observed)commit_as(who,o);else {USMObjRequest r={.event_id=o.event_id,.generation=o.generation,.action=o.action,.checkpoint=o.checkpoint};assert(!usm_obj_host_request(obj,who,&r));assert(same(&before,&obj[0].value));}
}
static void reject_bad_snapshot(USMSharedObjective candidate){
 USO4Frame f=frame(0,USO4_SNAPSHOT);f.objective=wire_value(&candidate);
 USO4Delivery out[3];uint8_t b[USO4_SIZE];uint32_t before=router.snapshot.objective.host_seq;
 if(uso4_encode(&f,keys[0],b))assert(uso4_route(&router,b,sizeof b,&players[0],now++,out)==-1);
 assert(router.snapshot.objective.host_seq==before);
}
int main(void){
 assert(uso4_router_init(&router,room,players,keys,1,10000));
 for(unsigned i=0;i<3;i++){assert(uso4_peer_init(peer+i,i,room,keys[i],router_ep,1,10000));assert(usm_obj_init(obj+i,i,i==0?verify:NULL,NULL));}
 join(0);join(1);
 begin(USM_OBJ_CRIME,1234);publish_all(1);
 guest_request(1,USM_OBJ_PROGRESS,1,false); /* authenticated request is not an observed result */
 guest_request(1,USM_OBJ_PROGRESS,1,true);publish_all(1);
 /* Even host-authenticated malformed snapshots must never poison the late-
    join cache or advance the sequence barrier. */
 USMSharedObjective invalid=obj[0].value;invalid.host_seq+=100;invalid.member_mask=2;
 reject_bad_snapshot(invalid);
 invalid=obj[0].value;invalid.host_seq+=100;invalid.disconnected_mask=1;reject_bad_snapshot(invalid);
 invalid=obj[0].value;invalid.host_seq+=100;invalid.generation=invalid.host_seq+1;reject_bad_snapshot(invalid);
 invalid=obj[0].value;invalid.host_seq++;invalid.progress[1]=0;reject_bad_snapshot(invalid);
 join(2); /* late admission receives latest complete snapshot, not inferred local state */
 assert(same(&obj[0].value,&obj[2].value));
 refuse_as(1,action(USM_OBJ_END,0,0));
 commit_as(0,action(USM_OBJ_PROGRESS,2,1));
 USO4Delivery delayed[3],newest[3];assert(publish(delayed)==2);
 commit_as(0,action(USM_OBJ_PROGRESS,2,2));assert(publish(newest)==2);
 for(unsigned i=0;i<2;i++)apply(slot(newest[i].target),newest+i); /* lost intermediate snapshot */
 for(unsigned i=0;i<2;i++){USO4Frame f;assert(!receive(slot(delayed[i].target),delayed+i,&f));} /* reordered/replayed */
 refuse_as(0,action(USM_OBJ_END,0,0));commit_as(0,action(USM_OBJ_END,0,0));publish_all(2);
 assert(obj[0].value.status==USM_OBJ_COMPLETE&&same(&obj[0].value,&obj[1].value)&&same(&obj[0].value,&obj[2].value));
 uint32_t previous_gen=obj[0].value.generation;begin(USM_OBJ_RACE,2345);publish_all(2);
 USMObjObservation stale=action(USM_OBJ_PROGRESS,1,1);stale.generation=previous_gen;refuse_as(0,stale);
 refuse_as(1,action(USM_OBJ_PROGRESS,2,1));refuse_as(2,action(USM_OBJ_PROGRESS,2,2));refuse_as(2,action(USM_OBJ_FINISH,2,2));
 for(unsigned slot_no=0;slot_no<3;slot_no++){commit_as(0,action(USM_OBJ_PROGRESS,slot_no,1));commit_as(0,action(USM_OBJ_PROGRESS,slot_no,2));}
 /* A remote guest's valid transport request still needs independent observation. */
 guest_request(2,USM_OBJ_FINISH,2,false);guest_request(2,USM_OBJ_FINISH,2,true);
 commit_as(0,action(USM_OBJ_FINISH,0,2));commit_as(0,action(USM_OBJ_FINISH,1,2));publish_all(2);
 assert(obj[0].value.finish_order[2]==1&&obj[0].value.finish_order[0]==2&&obj[0].value.finish_order[1]==3&&obj[0].value.status==USM_OBJ_ACTIVE);
 commit_as(0,action(USM_OBJ_END,0,0));publish_all(2);
 assert(obj[0].value.status==USM_OBJ_COMPLETE);
 begin(USM_OBJ_RACE,3456);publish_all(2);
 USO4Frame bye=frame(2,USO4_BYE);USO4Delivery out[3];assert(route(&bye,out)==2);
 for(int i=0;i<2;i++){USO4Frame f;assert(receive(slot(out[i].target),out+i,&f)&&f.kind==USO4_BYE);}
 commit_as(0,action(USM_OBJ_DISCONNECT,2,0));publish_all(1);
 refuse_as(0,action(USM_OBJ_PROGRESS,2,1));refuse_as(0,action(USM_OBJ_FINISH,2,2));
 join(2);assert(obj[2].value.disconnected_mask==4);refuse_as(2,action(USM_OBJ_PROGRESS,2,1));
 assert(same(&obj[0].value,&obj[1].value)&&same(&obj[0].value,&obj[2].value));
 puts("USO4 objective/transport integrated: actual authority boundary, three convergent peers, late snapshot, loss/reorder, rank order, disconnect, no invented result PASS");
}
