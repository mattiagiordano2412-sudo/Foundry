#include "shared_objective.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
/* Synthetic host-native oracle fixture; never original runtime evidence. */
typedef struct {USMObjObservation expected;bool observed;unsigned verified;} Oracle;
static bool verify(void *p,const USMObjObservation *event){
 Oracle *o=p;
 if(!o->observed)return false;
 const USMObjObservation *v=&o->expected;
 bool ok=event->event_id==v->event_id&&event->generation==v->generation&&event->action==v->action&&
 event->slot==v->slot&&event->type==v->type&&event->member_mask==v->member_mask&&
 event->checkpoint_count==v->checkpoint_count&&event->checkpoint==v->checkpoint;
 if(ok){o->observed=false;o->verified++;}
 return ok;
}
static USMObjObservation obs(const USMObjState *s,unsigned action,unsigned slot,unsigned checkpoint){
 return (USMObjObservation){.event_id=s->value.event_id,.generation=s->value.generation,.action=action,.slot=slot,.checkpoint=checkpoint};
}
static bool commit(USMObjState *s,Oracle *o,unsigned sender,USMObjObservation event){
 o->expected=event;o->observed=true;return usm_obj_host_observe(s,sender,&event);
}
int main(void){
 USMObjState host,guest,guest2,locked;Oracle o={0};
 assert(usm_obj_init(&host,0,verify,&o)&&usm_obj_init(&guest,1,NULL,NULL)&&usm_obj_init(&guest2,2,NULL,NULL)&&usm_obj_init(&locked,0,NULL,NULL));
 const USMObjObservation start={.event_id=UINT64_C(0x123456789),.action=USM_OBJ_BEGIN,.type=USM_OBJ_RACE,.member_mask=7,.checkpoint_count=2};
 assert(!usm_obj_host_observe(&locked,0,&start)&&!usm_obj_host_observe(&host,0,&start));
 assert(!commit(&host,&o,1,start));assert(commit(&host,&o,0,start));
 assert(!usm_obj_host_observe(&guest,0,&start));
 assert(host.value.generation==1&&host.value.host_seq==1);
 USMSharedObjective first=host.value;
 assert(!usm_obj_apply_snapshot(&guest,2,&first));assert(usm_obj_apply_snapshot(&guest,0,&first));assert(!usm_obj_apply_snapshot(&guest,0,&first));
 USMObjObservation p=obs(&host,USM_OBJ_PROGRESS,1,1);
 assert(!usm_obj_host_observe(&host,1,&p)&&host.value.progress[1]==0);
 assert(!commit(&host,&o,2,p));
 USMObjRequest request={p.event_id,p.generation,p.action,p.checkpoint};
 o.expected=p;o.observed=false;
 assert(!usm_obj_host_request(&host,1,&request));
 o.observed=true;assert(!usm_obj_host_request(&host,2,&request));
 assert(usm_obj_host_request(&host,1,&request));
 assert(!usm_obj_host_request(&host,1,&request));request.action=USM_OBJ_END;
 assert(!usm_obj_host_request(&host,1,&request));
 assert(!commit(&host,&o,1,p));assert(!commit(&host,&o,1,obs(&host,USM_OBJ_FINISH,1,2)));
 assert(commit(&host,&o,1,obs(&host,USM_OBJ_PROGRESS,1,2)));
 assert(commit(&host,&o,1,obs(&host,USM_OBJ_FINISH,1,2))&&host.value.finish_order[1]==1);
 assert(commit(&host,&o,2,obs(&host,USM_OBJ_PROGRESS,2,1)));
 assert(commit(&host,&o,2,obs(&host,USM_OBJ_PROGRESS,2,2)));
 assert(commit(&host,&o,2,obs(&host,USM_OBJ_FINISH,2,2))&&host.value.finish_order[2]==2);
 assert(!commit(&host,&o,0,obs(&host,USM_OBJ_END,0,0)));
 assert(commit(&host,&o,0,obs(&host,USM_OBJ_PROGRESS,0,1)));
 assert(commit(&host,&o,0,obs(&host,USM_OBJ_PROGRESS,0,2)));
 assert(commit(&host,&o,0,obs(&host,USM_OBJ_FINISH,0,2))&&host.value.finish_order[0]==3);
 assert(host.value.status==USM_OBJ_ACTIVE); // rank evidence alone never closes event
 assert(!commit(&host,&o,1,obs(&host,USM_OBJ_END,0,0)));
 assert(commit(&host,&o,0,obs(&host,USM_OBJ_END,0,0)));
 assert(usm_obj_apply_snapshot(&guest2,0,&host.value)); // late snapshot
 assert(usm_obj_apply_snapshot(&guest,0,&host.value)&&guest.value.status==USM_OBJ_COMPLETE);
 USMSharedObjective bogus=host.value;bogus.host_seq++;bogus.finish_order[0]=1;
 assert(!usm_obj_apply_snapshot(&guest,0,&bogus));
 assert(!usm_obj_apply_snapshot(&guest,0,&first));
 USMObjObservation crime=start;crime.type=USM_OBJ_CRIME;
 o.expected=crime;o.observed=true;assert(usm_obj_host_source(&host,&crime));assert(host.value.generation==2&&host.value.status==USM_OBJ_ACTIVE);
 assert(!commit(&host,&o,1,p)); // stale generation
 assert(commit(&host,&o,0,obs(&host,USM_OBJ_DISCONNECT,2,0)));
 assert(!commit(&host,&o,2,obs(&host,USM_OBJ_PROGRESS,2,1)));
 assert(commit(&host,&o,1,obs(&host,USM_OBJ_PROGRESS,1,1)));
 assert(commit(&host,&o,1,obs(&host,USM_OBJ_PROGRESS,1,2)));
 assert(!commit(&host,&o,1,obs(&host,USM_OBJ_FINISH,1,2)));
 assert(host.value.status==USM_OBJ_ACTIVE);
 assert(usm_obj_apply_snapshot(&guest,0,&host.value));bogus=host.value;bogus.host_seq++;bogus.disconnected_mask=0;
 assert(!usm_obj_apply_snapshot(&guest,0,&bogus));bogus=host.value;bogus.host_seq++;bogus.progress[1]=0;
 assert(!usm_obj_apply_snapshot(&guest,0,&bogus));
 assert(commit(&host,&o,0,obs(&host,USM_OBJ_END,0,0))&&host.value.status==USM_OBJ_COMPLETE);
 assert(commit(&host,&o,0,crime));assert(commit(&host,&o,0,obs(&host,USM_OBJ_EXPIRE,0,0))&&host.value.status==USM_OBJ_EXPIRED);
 printf("PASS synthetic 3-player shared objective oracle: %u authoritative commits; rejects forged, unverified, wrong-slot, stale/duplicate, regressing and out-of-order events; explicit race/crime finish and disconnect\n",o.verified);
}
