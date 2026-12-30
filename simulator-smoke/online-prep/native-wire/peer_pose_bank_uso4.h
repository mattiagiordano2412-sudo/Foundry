#pragma once
/* Opt-in full-rig adapter for the experimental USO4 transport. Not included
   by the shipping Duo runtime. A real lobby/socket route and stock game
   thread must explicitly provision the verified room and matching local rig.
   Never populate a palette from simplified pose or objective snapshots. */
#include "peer_pose_bank.h"
#include "uso4_rig.h"
static inline USMPeerResult usm_peer_accept_uso4_datagram(USMPeerBank*b,const USO4Peer*peer,USO4RigReplay*replay,const uint8_t*data,size_t length,const USO4Endpoint*source,uint64_t now){
 if(!b||b->total!=USO4_SLOTS||!b->rig||!peer||!peer->configured||peer->slot!=b->local)return USM_PEER_REJECT;
 USO4RigFrame frame;
 if(!uso4_rig_peer_receive(peer,replay,data,length,source,now,b->rig,&frame))return USM_PEER_REJECT;
 return usm_peer_part(b,frame.sender,frame.rig,now,&frame.pose,0,frame.root,frame.payload);
}
