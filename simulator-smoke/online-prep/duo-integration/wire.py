import os
import peer_probe,mesh_probe_v3
from pathlib import Path
s=peer_probe.transform(mesh_probe_v3.transform((Path(os.environ['USM_DUO_BASE'])/'hud_fix.c').read_text()))
s=s.replace('#include "peer_fixture_private.h"','extern bool livePose(unsigned,uint64_t,uint64_t,const float*,const float (*)[16],float*,float (*)[16],unsigned*);')
def sub(a,b,val):
 global s
 i=s.index(a);j=s.index(b,i);s=s[:i]+val+s[j:]
sub(' uint64_t rig=1469598103934665603ull;for(unsigned i=0;i<66*16;i++)',' uintptr_t owner=',"""
 uint64_t rig=0xeef8a4b7u;
 for(unsigned i=0;i<66*16;i++)if(i%4!=3){float v=LDF32(bind+4*i);if(!isfinite(v)||fabsf(v)>100)return;rig^=(uint32_t)lrintf(v*1024.f);rig*=1099511628211ull;}
 uint32_t live=LD32(params+8);if(!title_mem(live,66*64))return;
""")
sub(' unsigned sample=(unsigned)((now-start)',' uint32_t slot=atomic_load',"""
 unsigned sample=0;float src[16],local[66][16],dst[16],other[66][16];
 memcpy(src,H(matrix),64);memcpy(local,H(live),sizeof local);
 for(int j=3;j<16;j+=4){src[j]=(j==15);for(int k=0;k<66;k++)local[k][j]=(j==15);}
 uint32_t ctl=LD32(hero+0x8c);unsigned swing=0;
 if(title_mem(ctl,16)&&LD32(ctl)==0x87ead8u&&LD32(0x87ead8u+0x44)==0x449a70u)swing=LD32(ctl+12)==3;
 if(!livePose(swing,rig,now,src,local,dst,other,&sample))return;
 float *xyz=dst+12;
""")
sub(' for(unsigned k=0;k<4;k++)STF32(slot',' ST32(slot+64',' memcpy(H(slot),dst,64);\n')
sub(' for(unsigned k=0;k<66;k++)for(unsigned j=0;j<16;j++){float v=peer_relative',' peer_slot_epoch[i]', ' memcpy(H(palette),other,sizeof other);\n')
s=s.replace('12000000000ull','45000000000ull').replace('#define PEER_SLOTS 360u','#define PEER_SLOTS 900u')
Path('hud.c').write_text(s.replace('title_mem(hero,0x1a)','title_mem(hero,0x90)'))
s=s.replace('title_mem(hero,0x1a)','title_mem(hero,0x90)').replace('#define PEER_SLOTS 900u','#define PEER_SLOTS 256u')
s=s.replace('static uint32_t peer_slot_epoch','static _Atomic unsigned peer_life[PEER_SLOTS];\nstatic uint32_t peer_slot_epoch')
s=s.replace(' if(peer_diag_on()&&e<=20)', ''' if(now<prev&&tls&&atomic_load(&peer_owner_ctx)==(uintptr_t)c){
  for(unsigned j=0;j<atomic_load(&peer_slots);j++){
   if(atomic_load(&peer_life[j])==2&&peer_slot_tls[j]==tls&&e-peer_slot_epoch[j]>=3)
    atomic_store(&peer_life[j],3);
  }
 }
 if(peer_diag_on()&&e<=20)''')
s=s.replace(' if(nth<=20||nth%100==0)vlog("[PEERLIFE]', ''' if(peer_slot_tls[idx]!=tls||peer_slot_epoch[idx]!=atomic_load(&peer_epoch)){
  vlog("[FENCE] mismatch slot=%u\\n",idx);atomic_store(&peer_life[idx],4);
 }else if(atomic_load(&peer_life[idx])==1)atomic_store(&peer_life[idx],2);
 if(nth<=20||nth%100==0)vlog("[PEERLIFE]''')
sub(' uint32_t i=atomic_load(&peer_slots);',' unsigned sample=0;', ' uint64_t now=usm_now_ns();\n')
s=s.replace(' float *xyz=dst+12;', ''' static unsigned submits,reused,skips,head;
 unsigned i=head;
 for(unsigned tries=0;tries<PEER_SLOTS;tries++,i=(i+1)%PEER_SLOTS){
  unsigned state=atomic_load(&peer_life[i]);
  if(state==0||(state==3&&peer_slot_tls[i]==c->tls[0]))break;
 }
 if(atomic_load(&peer_life[i])!=0&&(atomic_load(&peer_life[i])!=3||peer_slot_tls[i]!=c->tls[0])){
  if(++skips%100==1)vlog("[FENCE] exhausted=%u\\n",skips);return;
 }
 head=(i+1)%PEER_SLOTS;
 if(atomic_exchange(&peer_life[i],1)==3)reused++;
 if(++submits%200==0)vlog("[FENCE] sent=%u reused=%u skips=%u\\n",submits,reused,skips);
 float *xyz=dst+12;''').replace(' atomic_store(&peer_slots,i+1);',' if(i>=atomic_load(&peer_slots))atomic_store(&peer_slots,i+1);')
Path('hud.c').write_text(s)
