#ifndef USM_COOP_RENDER_BRIDGE_H
#define USM_COOP_RENDER_BRIDGE_H
#include "coop_session.h"
#include "peer_pose_bank.h"
/* The verified runtime provisions the original locally loaded compatible rig.
 * Call and sample on the existing game/render owner thread, never a socket thread.
 * This bridge stores matrices; it never creates guest actors or unlocks assets. */
typedef struct {USMPeerBank bank;bool bound;} USMCoopRenderBridge;
bool usm_coop_render_bind(USMCoopRenderBridge*,unsigned local_slot,uint64_t native_rig,bool native_verified);
void usm_coop_render_reset(USMCoopRenderBridge*);
uint64_t usm_coop_render_expected(const USMCoopRenderBridge*,unsigned slot);
bool usm_coop_render_accept(USMCoopRenderBridge*,const USO4RigFrame *authenticated,uint64_t now_ms);
bool usm_coop_render_sample(USMCoopRenderBridge*,unsigned slot,uint64_t now_ms,float root[16],float bones[66][16],unsigned *sample);
#endif
