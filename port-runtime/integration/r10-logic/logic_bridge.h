#pragma once
#include "logic_vm.h"
/* App startup calls only after signed bundle parser verified source and ABI. */
bool usm_logic_install_signed_source(const uint8_t*text,size_t bytes);
void usm_logic_shutdown(void);
bool usm_logic_failed(void);
uint64_t usm_logic_successful_calls(void);
bool usm_logic_live_camera(int rx,int ry,int invert_x,int invert_y,int gain_permille,int*x,int*y);
bool usm_logic_live_event(USMLogicEvent event,const int32_t*args,size_t count,int32_t*out,size_t outputs);
/* Native host contracts. Modules cannot override original prompt/escape safety. */
bool usm_logic_live_movement(int raw_x,int raw_y,int fallback_x,int fallback_y,int*x,int*y);
bool usm_logic_live_context(int action,unsigned live,bool baseline,bool forced);
bool usm_logic_live_crowd(int native_permille,int cap_permille,unsigned pool,bool extra,int* result_permille);
typedef struct{int mode;int swipe_points;int period_ms;int icon_points;} USMQTEPolicy;
/* mode 0=tap, 1=swipe, 2=either; original target tag and actual game pulse remain native. */
USMQTEPolicy usm_logic_qte_policy(int meter_permille);
bool usm_logic_qte_accept(USMQTEPolicy p,int displacement,int spent_ms,bool completed_inside);
/* World-only ambience and authenticated playout pacing. Native world/depth/TTL
   gates remain the authority; the module computes only bounded parameters. */
int usm_logic_live_grade(unsigned rgb,int stock_permille,int mode);
unsigned usm_logic_live_network(int behind_ms,unsigned wall_ms,unsigned stock_steps);
