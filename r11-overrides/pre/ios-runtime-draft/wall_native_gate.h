#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <math.h>
/* Ground RUN original wall candidate continuity only; all native collision
 * and material/eligibility predicates must already have succeeded. */
typedef struct{uint32_t actor;uint64_t since,last;float px,py,pz,nx,ny,nz,dist;bool fired;} WallNativeGate;
static inline void wall_native_reset(WallNativeGate *g){*g=(WallNativeGate){0};}
static inline bool wall_native_ready(WallNativeGate *g,uint32_t actor,uint64_t now,float px,float py,float pz,float dist,float nx,float ny,float nz){
 if(!actor||!now||!isfinite(px)||!isfinite(py)||!isfinite(pz)||!isfinite(dist)||!isfinite(nx)||!isfinite(ny)||!isfinite(nz)||dist<0||dist>=.8f||fabsf(ny)>.25f){wall_native_reset(g);return false;}
 float norm=nx*nx+ny*ny+nz*nz;
 if(norm<.9f||norm>1.1f){wall_native_reset(g);return false;}
 float dx=px-g->px,dy=py-g->py,dz=pz-g->pz;
 if(g->actor!=actor||!g->last||now<g->last||now-g->last>120000000ull||
  dx*dx+dy*dy+dz*dz>.25f||nx*g->nx+ny*g->ny+nz*g->nz<.985f||fabsf(dist-g->dist)>.25f){
   *g=(WallNativeGate){.actor=actor,.since=now,.last=now,.px=px,.py=py,.pz=pz,.nx=nx,.ny=ny,.nz=nz,.dist=dist};return false;}
 g->last=now;
 if(!g->fired&&now-g->since>=180000000ull){g->fired=true;return true;}return false;
}
