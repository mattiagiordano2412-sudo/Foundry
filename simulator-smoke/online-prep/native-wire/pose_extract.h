#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
typedef struct {float pos[3], rot[4];} USMOnlinePose;
bool usm_online_matrix_pose(const float matrix[16],USMOnlinePose*out);
USMOnlinePose usm_online_blend(USMOnlinePose a,USMOnlinePose b,float t);
bool usm_online_project_anchor(const float world_xyz[3],const float view[16],const float projection[16],float*out_x,float*out_y,float*out_depth);
