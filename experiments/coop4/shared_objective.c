#include "shared_objective.h"
#include <string.h>
#include <limits.h>
static unsigned bit(unsigned slot){return 1u<<slot;}
static bool has(unsigned mask,unsigned slot){return (mask&bit(slot))!=0;}
static bool valid_slot(unsigned slot){return slot<USM_OBJ_SLOTS;}
static unsigned ranks(const USMSharedObjective *v){
 unsigned n=0;
 for(unsigned i=0;i<USM_OBJ_SLOTS;i++) if(v->finish_order[i])n++;
 return n;
}
static bool connected_finished(const USMSharedObjective *v){
 unsigned mask=v->member_mask&~v->disconnected_mask;
 if(!mask||!ranks(v))return false;
 for(unsigned i=0;i<USM_OBJ_SLOTS;i++)if(has(mask,i)&&!v->finish_order[i])return false;
 return true;
}
bool usm_obj_snapshot_valid(const USMSharedObjective *v){
 if(!v||!v->event_id||!v->generation||!v->host_seq||v->generation>v->host_seq||
    (v->type!=USM_OBJ_CRIME&&v->type!=USM_OBJ_RACE)||
    (v->status<USM_OBJ_ACTIVE||v->status>USM_OBJ_EXPIRED)||
    (v->member_mask&~USM_OBJ_ALL)||!has(v->member_mask,0)||!(v->member_mask&6u)||
    (v->disconnected_mask&~v->member_mask)||(v->disconnected_mask&1u)||!v->checkpoint_count)return false;
 unsigned seen=0,n=0;
 for(unsigned i=0;i<USM_OBJ_SLOTS;i++){
  unsigned rank=v->finish_order[i],progress=v->progress[i];
  if(progress>v->checkpoint_count||(!has(v->member_mask,i)&&(rank||progress)))return false;
  if(rank){
   if(v->type!=USM_OBJ_RACE||rank>USM_OBJ_SLOTS||has(seen,rank-1)||progress!=v->checkpoint_count)return false;
   seen|=bit(rank-1);n++;
  }
 }
 if(seen!=((1u<<n)-1u))return false;
 return v->type!=USM_OBJ_RACE||v->status!=USM_OBJ_COMPLETE||connected_finished(v);
}
bool usm_obj_init(USMObjState *s,uint8_t slot,USMObjVerify verify,void *context){
 if(!s||!valid_slot(slot))return false;
 memset(s,0,sizeof *s);s->local_slot=slot;s->verify=verify;s->context=context;s->initialized=true;return true;
}
bool usm_obj_host_observe(USMObjState *s,uint8_t sender,const USMObjObservation *o){
 if(!s||!s->initialized||s->local_slot!=0||!s->verify||!o||!valid_slot(sender)||
    !valid_slot(o->slot)||s->value.host_seq==UINT32_MAX)return false;
 USMSharedObjective v=s->value;
 if(o->action==USM_OBJ_BEGIN){
  if(sender||o->slot||o->generation||o->checkpoint||v.status==USM_OBJ_ACTIVE||
     v.generation==UINT32_MAX||!o->event_id)return false;
  memset(&v,0,sizeof v);v.event_id=o->event_id;v.generation=s->value.generation+1;
  v.type=o->type;v.member_mask=o->member_mask;v.checkpoint_count=o->checkpoint_count;v.status=USM_OBJ_ACTIVE;
 }else{
  unsigned slot=o->slot;
  if(o->event_id!=v.event_id||o->generation!=v.generation||v.status!=USM_OBJ_ACTIVE||
     !has(v.member_mask,slot)||o->type||o->member_mask||o->checkpoint_count||
     (sender&&sender!=slot))return false;
  switch(o->action){
   case USM_OBJ_PROGRESS:
    if(has(v.disconnected_mask,slot)||v.finish_order[slot]||o->checkpoint!=v.progress[slot]+1||
       o->checkpoint>v.checkpoint_count)return false;
    v.progress[slot]=o->checkpoint;break;
   case USM_OBJ_FINISH:
    if(v.type!=USM_OBJ_RACE||has(v.disconnected_mask,slot)||v.finish_order[slot]||
       o->checkpoint!=v.checkpoint_count||v.progress[slot]!=v.checkpoint_count)return false;
    v.finish_order[slot]=(uint8_t)(ranks(&v)+1);break;
   case USM_OBJ_END:
    if(sender||slot||o->checkpoint||(v.type==USM_OBJ_RACE&&!connected_finished(&v)))return false;
    v.status=USM_OBJ_COMPLETE;break;
   case USM_OBJ_EXPIRE:
    if(sender||slot||o->checkpoint)return false;
    v.status=USM_OBJ_EXPIRED;break;
   case USM_OBJ_DISCONNECT:
    if(sender||!slot||o->checkpoint||has(v.disconnected_mask,slot))return false;
    v.disconnected_mask|=(uint8_t)bit(slot);break;
   default:return false;
  }
 }
 v.host_seq=s->value.host_seq+1;
 if(!usm_obj_snapshot_valid(&v)||!s->verify(s->context,o))return false;
 s->value=v;return true;
}
bool usm_obj_host_source(USMObjState *s,const USMObjObservation *o){
 return usm_obj_host_observe(s,0,o);
}
bool usm_obj_host_request(USMObjState *s,uint8_t sender,const USMObjRequest *r){
 if(!r||!sender||!valid_slot(sender)||(r->action!=USM_OBJ_PROGRESS&&r->action!=USM_OBJ_FINISH))return false;
 USMObjObservation o={.event_id=r->event_id,.generation=r->generation,.action=r->action,.slot=sender,.checkpoint=r->checkpoint};
 return usm_obj_host_observe(s,sender,&o);
}
bool usm_obj_apply_snapshot(USMObjState *s,uint8_t sender,const USMSharedObjective *v){
 if(!s||!s->initialized||s->local_slot==0||sender!=0||!usm_obj_snapshot_valid(v))return false;
 const USMSharedObjective *old=&s->value;
 if(v->host_seq<=old->host_seq||v->generation<old->generation)return false;
 if(v->generation==old->generation){
  if(v->event_id!=old->event_id||v->type!=old->type||v->member_mask!=old->member_mask||
     v->checkpoint_count!=old->checkpoint_count||(old->disconnected_mask&~v->disconnected_mask)||
     old->status!=USM_OBJ_ACTIVE)return false;
  uint32_t minimum=(v->status!=old->status);
  for(unsigned i=0;i<USM_OBJ_SLOTS;i++){
   if(v->progress[i]<old->progress[i]||
      (old->finish_order[i]&&v->finish_order[i]!=old->finish_order[i])||
      (has(old->disconnected_mask,i)&&(v->progress[i]!=old->progress[i]||v->finish_order[i]!=old->finish_order[i])))return false;
   minimum+=(uint32_t)(v->progress[i]-old->progress[i]);
   minimum+=(v->finish_order[i]!=old->finish_order[i]);
   minimum+=(has(v->disconnected_mask,i)!=has(old->disconnected_mask,i));
  }
  /* One source mutation per sequence number. Gaps may collapse multiple
     reports, but cannot create extra progress or fake a changed sequence. */
  if(!minimum||minimum!=v->host_seq-old->host_seq)return false;
 }else if(v->generation-old->generation>v->host_seq-old->host_seq)return false;
 s->value=*v;return true;
}
