#pragma once
#include "logic_vm.h"
/* App startup calls only after signed bundle parser verified source and ABI. */
bool usm_logic_install_signed_source(const uint8_t*text,size_t bytes);
void usm_logic_shutdown(void);
bool usm_logic_live_camera(int rx,int ry,int invert_x,int invert_y,int gain_permille,int*x,int*y);
bool usm_logic_live_event(USMLogicEvent event,const int32_t*args,size_t count,int32_t*out,size_t outputs);
/* Native host contracts. Modules cannot override original prompt/escape safety. */
bool usm_logic_live_movement(int raw_x,int raw_y,int fallback_x,int fallback_y,int*x,int*y);
bool usm_logic_live_context(int action,unsigned live,bool baseline,bool forced);
bool usm_logic_live_crowd(int native_permille,int cap_permille,unsigned pool,bool extra,int* result_permille);
