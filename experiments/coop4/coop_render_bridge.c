#include "coop_render_bridge.h"
bool usm_coop_render_bind(USMCoopRenderBridge*b,unsigned local,uint64_t rig,bool verified){
 if(!b)return false;
 usm_coop_render_reset(b);
 if(!verified||!rig||!usm_peer_begin(&b->bank,local,USO4_SLOTS))return false;
 usm_peer_set_rig(&b->bank,rig);b->bound=true;return true;
}
void usm_coop_render_reset(USMCoopRenderBridge*b){if(b)memset(b,0,sizeof *b);}
uint64_t usm_coop_render_expected(const USMCoopRenderBridge*b,unsigned slot){return b&&b->bound&&slot<b->bank.total?b->bank.rig:0;}
bool usm_coop_render_accept(USMCoopRenderBridge*b,const USO4RigFrame*f,uint64_t now){
 if(!b||!b->bound||!f||f->target!=b->bank.local||f->rig!=b->bank.rig||f->sender==b->bank.local)return false;
 return usm_peer_part(&b->bank,f->sender,f->rig,now,&f->pose,0,f->root,f->payload)==USM_PEER_COMPLETE;
}
bool usm_coop_render_sample(USMCoopRenderBridge*b,unsigned slot,uint64_t now,float root[16],float bones[66][16],unsigned*sample){
 return b&&b->bound&&root&&bones&&sample&&usm_peer_present(&b->bank,slot,now,root,bones,sample);
}
