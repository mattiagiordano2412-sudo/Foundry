#pragma once
#include "usm_android.h"
#include "web_path.h"
bool remote_web_submit(Ctx*c,const WebPath*w,const float*root,unsigned sample,bool local_swing);
void local_web_mesh_probe(Ctx*c);
unsigned remote_web_gpu_match(uint32_t vb,uint32_t ib,uint32_t off,int32_t base,uint32_t stride,uint32_t type,uint32_t verts,uint32_t prim,bool* remote,bool* idle,unsigned* sample);

bool remote_web_submit_slot(unsigned channel,Ctx*,const WebPath*,const float*,unsigned,bool);
