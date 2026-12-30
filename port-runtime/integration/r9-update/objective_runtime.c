#include "objective_runtime.h"
#include "update_store.h"
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonDigest.h>
#else
#include <openssl/sha.h>
#endif
static _Atomic unsigned ui_status,ui_score;
static _Atomic int ui_dx,ui_dz,ui_dist;
static DRState solo;static DRRules solo_rules;static DRPersist persist={.dir=-1};
static bool solo_started;static uint32_t seq;
bool dr_obj_rule(DRRules*r,uint8_t digest[32]){
 const USMUpdateView*v=usm_update_selected();if(!v||!v->duo_rules.present||!v->duo_rules.canonical||!r||!digest)return false;
 *r=v->duo_rules.rules;
#ifdef __APPLE__
 return CC_SHA256(v->duo_rules.canonical,DR_RULE_BYTES,digest)!=NULL;
#else
 return SHA256(v->duo_rules.canonical,DR_RULE_BYTES,digest)!=NULL;
#endif
}
bool dr_obj_enabled(void){const USMUpdateView*v=usm_update_selected();return v&&v->duo_rules.present;}
void dr_obj_publish(unsigned status,uint32_t score,const DRRules*r,const float pos[3]){
 if(r&&pos&&isfinite(pos[0])&&isfinite(pos[1])&&isfinite(pos[2])&&fabsf(pos[0])<=5000&&fabsf(pos[1])<=5000&&fabsf(pos[2])<=5000){
  float dx=(float)r->center[0]/100-pos[0],dy=(float)r->center[1]/100-pos[1],dz=(float)r->center[2]/100-pos[2];
  atomic_store(&ui_dx,(int)lroundf(dx));atomic_store(&ui_dz,(int)lroundf(dz));atomic_store(&ui_dist,(int)lroundf(sqrtf(dx*dx+dy*dy+dz*dz)));
 }
 atomic_store(&ui_score,score);atomic_store(&ui_status,status);
}
void dr_obj_reset(void){drp_close(&persist);memset(&solo,0,sizeof solo);solo_started=false;seq=0;atomic_store(&ui_status,OBJ_HIDDEN);atomic_store(&ui_score,0);atomic_store(&ui_dx,0);atomic_store(&ui_dz,0);atomic_store(&ui_dist,0);}
void dr_obj_solo_pose(const float pos[3],uint64_t ns){
 if(!pos||!ns)return;uint64_t now=ns/1000000;uint8_t digest[32];
 if(!solo_started){
  if(!dr_obj_rule(&solo_rules,digest))return;
  solo_started=true;
  if(!drp_open(&persist,&solo_rules,digest,false)){dr_obj_publish(OBJ_STORAGE,0,NULL,NULL);return;}
  solo.score=persist.old.score;solo.session=persist.old.session;
  if(solo.session==UINT32_MAX||!dr_start_solo(&solo,&solo_rules,solo.session+1,now)){dr_obj_publish(OBJ_STORAGE,solo.score,NULL,NULL);return;}
 }
 if(!solo.active)return;
 DRObservation o={.seq=++seq,.role=0,.authenticated=true,.city=true,.linked=true};
 for(unsigned i=0;i<3;i++){if(!isfinite(pos[i])||fabsf(pos[i])>5000)return;o.pos[i]=(int32_t)roundf(pos[i]*100.f);}
 if(dr_observe(&solo,&solo_rules,&o,now)&&solo.complete){
  bool ok=drp_commit(&persist,&solo_rules,&solo);dr_obj_publish(ok?OBJ_COMPLETE:OBJ_STORAGE,ok?solo.score:persist.old.score,&solo_rules,pos);
 }else dr_obj_publish(solo.active?OBJ_ACTIVE:OBJ_EXPIRED,solo.score,&solo_rules,pos);
}
bool dr_obj_text(char out[160]){
 if(!out)return false;unsigned s=atomic_load(&ui_status),score=atomic_load(&ui_score);if(!s)return false;
 switch(s){
  case OBJ_WAITING:snprintf(out,160,"Rendezvous: matching updates...");break;
  case OBJ_ACTIVE:snprintf(out,160,"Rendezvous %dm   X%+d Z%+d   Hold inside target",atomic_load(&ui_dist),atomic_load(&ui_dx),atomic_load(&ui_dz));break;
  case OBJ_COMPLETE:snprintf(out,160,"Rendezvous complete  |  Score %u",score);break;
  case OBJ_EXPIRED:snprintf(out,160,"Rendezvous ended  |  Score %u",score);break;
  case OBJ_INCOMPATIBLE:snprintf(out,160,"Duo objective unavailable: mismatched update");break;
  case OBJ_STORAGE:snprintf(out,160,"Objective save unavailable");break;
  default:return false;
 }return true;
}
