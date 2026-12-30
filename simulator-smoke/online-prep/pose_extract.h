#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
typedef struct {float pos[3], rot[4];} USMOnlinePose;
typedef bool (*USMOnlineRead)(void *ctx,uint32_t address,void *out,size_t bytes);
/* Candidate telemetry only, player's actual world matrix. `city_verified` must come from
   independently verified game state; generic world/UI context is insufficient. */
/* Read exact original predicates; both independent city and live gameplay state
   must also be verified by caller. Unknown state fails closed. */
bool usm_online_free_roam_gate(USMOnlineRead read,void*ctx,bool city_verified,bool gameplay_context);
bool usm_online_extract_pose(USMOnlineRead read,void*ctx,uint32_t animator,bool city_verified,USMOnlinePose*out);
bool usm_online_matrix_pose(const float matrix[16],USMOnlinePose*out);
USMOnlinePose usm_online_blend(USMOnlinePose a,USMOnlinePose b,float t);
/* Name-tag anchor in D3D viewport normalized coordinates [0,1], top-left origin.
   Use only captured real main-view transform and an actually rendered remote avatar;
   visibility/occlusion are separate renderer gates. */
bool usm_online_project_anchor(const float world_xyz[3],const float view[16],const float projection[16],float*out_x,float*out_y,float*out_depth);

/* Exact original swing state. False = unknown; output unchanged. */
bool usm_online_swing_state(USMOnlineRead read,void*ctx,bool city_live,bool*out);
