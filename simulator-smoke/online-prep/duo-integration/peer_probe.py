#!/usr/bin/env python3
"""Unexecuted host-only second original mesh diagnostic; no networking or actor state edits."""
import pathlib,re,sys,math
from pose_space_ref import relative,affine
def header(log):
 samples={};rigs=set()
 for line in pathlib.Path(log).read_text().splitlines():
  if '[REMOTEMESH]' in line and 'id=eef8a4b7 ' in line and 'validate=1 finite=1056/1056' in line:
   h=re.search(r' rig=([0-9a-f]{16}) ',line);assert h;rigs.add(int(h.group(1),16))
  m=re.match(r'\[REMOTEPOSE\] sample=(\d+) bone=(-?\d+) (.+)',line)
  if m:
   s,k=map(int,m.groups()[:2]);v=list(map(float,m.group(3).split()))
   assert len(v)==16 and all(math.isfinite(x) for x in v)
   assert k not in samples.setdefault(s,{})
   samples[s][k]=v
 assert len(rigs)==1,'fresh same-skin runtime rig must be stable'
 out=['/* Private numeric pose fixture generated locally from genuine city capture. Do not retain externally. */',f'#define PEER_CAPTURED_RIG 0x{next(iter(rigs)):016x}ull','static const float peer_relative[5][66][16]={']
 distinct=set()
 for s in (1,2,3,4,5):
  assert set(samples[s])==set(range(-1,66))
  root=samples[s][-1];assert affine(root) and all(abs(x)<1000 for x in root[12:15])
  bones=relative(root,[samples[s][k] for k in range(66)])
  distinct.add(tuple(tuple(b) for b in bones))
  out.append('{')
  for bone in bones:
   assert affine(bone) and all(abs(x)<8 for x in bone[12:15])
   out.append('{'+','.join(float(x).hex()+'f' for x in bone)+'},')
  out.append('},')
 assert len(distinct)>=3,'fresh capture must contain >=3 genuinely distinct poses'
 out.append('};')
 return '\n'.join(out)+'\n'
CODE=r'''
#if !defined(__APPLE__)
#include "peer_fixture_private.h"
#define PEER_SLOTS 360u
#define PEER_SLOT 4352u
static _Atomic uint32_t peer_base,peer_slots,peer_epoch;
static _Atomic uintptr_t peer_owner_ctx;
static bool peer_diag_on(void);
static uint32_t peer_slot_epoch[PEER_SLOTS],peer_slot_tls[PEER_SLOTS];
extern void __real_f_76e050(Ctx*c);
void __wrap_f_76e050(Ctx*c){
 uint32_t tls=c->tls[0];uint32_t prev=title_mem(tls,4)?LD32(tls):0;
 __real_f_76e050(c);
 uint32_t now=title_mem(tls,4)?LD32(tls):0;
 uint32_t e=atomic_fetch_add(&peer_epoch,1)+1;
 if(peer_diag_on()&&e<=20)vlog("[PEERGEN] epoch=%u tls=%08x cursor=%08x->%08x\n",e,tls,prev,now);
}

static bool peer_diag_on(void){const char*s=getenv("USM_REMOTE_PEER_DIAG");return s&&*s=='1';}
static void peer_gpu_generation(uint32_t p,uint32_t tls,uint32_t nth){
 uint32_t base=atomic_load(&peer_base),idx=(p-base-128u)/PEER_SLOT;
 if(idx>=atomic_load(&peer_slots)||idx>=PEER_SLOTS)return;
 if(nth<=20||nth%100==0)vlog("[PEERLIFE] slot=%u submit_epoch=%u observed_epoch=%u tls=%08x/%08x\n",idx,peer_slot_epoch[idx],atomic_load(&peer_epoch),peer_slot_tls[idx],tls);
}
static bool peer_palette_known(uint32_t p){
 uint32_t base=atomic_load(&peer_base),n=atomic_load(&peer_slots);
 return base&&p>=base+128u&&p-base-128u<PEER_SLOT*n&&(p-base-128u)%PEER_SLOT==0;
}
static void peer_diag_submit(Ctx*c){
 if(!peer_diag_on()||!remote_mesh_probe_on()||!usm_free_mode_active()||usm_pad_context_mode()!=USM_TOUCH_WORLD||usm_loading_active()||tutorial_recent()||pause_recent()||title_recent()||profile_recent())return;
 if(LD8(0x96ff99u)||LD8(0x96ff9au))return;
 uint32_t mgr=LD32(0x968518u);if(!title_mem(mgr,0x44)||LD32(mgr+0x3c)||LD32(mgr+0x40))return;
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x4f9bb8u)return;
 uint32_t w=LD32(0x95c770u);if(!title_mem(w,0x234))return;
 uint32_t hero=LD32(w+0x230u),mesh=LD32(sp+4),matrix=LD32(sp+8),params=LD32(sp+12);
 if(c->esi!=hero||!title_mem(hero,0x1a)||LD32(hero)!=0x8846d0u||matrix!=LD32(hero+0x14)||!title_mem(matrix,64)||!title_mem(mesh,0x40)||!title_mem(params,32))return;
 uint32_t name=LD32(mesh);if(!title_mem(name,32)||LD32(name)!=0xeef8a4b7u||LD32(mesh+0x10)!=66||LD32(mesh+8)!=10||LD32(params)!=0x44||LD32(params+4)!=66)return;
 uint32_t bind=LD32(mesh+0x14);if(!title_mem(bind,66*64))return;
 uint64_t rig=1469598103934665603ull;for(unsigned i=0;i<66*16;i++){rig^=LD32(bind+4*i);rig*=1099511628211ull;}if(rig!=PEER_CAPTURED_RIG){static bool logged;if(!logged){logged=true;vlog("[PEERRIG] mismatch actual=%016llx expected=%016llx\n",(unsigned long long)rig,(unsigned long long)PEER_CAPTURED_RIG);}return;}
 uintptr_t owner=atomic_load(&peer_owner_ctx);if(!owner){uintptr_t empty=0;atomic_compare_exchange_strong(&peer_owner_ctx,&empty,(uintptr_t)c);owner=atomic_load(&peer_owner_ctx);}if(owner!=(uintptr_t)c)return;
 static bool started,attempted,reportedStop;static uint64_t start;static float anchor[3];static uint32_t initialHero;
 float x=LDF32(matrix+48),y=LDF32(matrix+52),z=LDF32(matrix+56);
 if(!isfinite(x)||!isfinite(y)||!isfinite(z)||fabsf(x)>1000||fabsf(z)>1000)return;
 if(!started){if(attempted||y<0.f||y>1.5f)return;attempted=true;void*p=guest_alloc(PEER_SLOT*PEER_SLOTS+63u);if(!p)return;uint32_t raw=GA(p);if(raw>0x7fffffc0u)return;uint32_t a=(raw+63u)&~63u;if(!title_mem(a,PEER_SLOT*PEER_SLOTS))return;atomic_store(&peer_base,a);started=true;start=usm_now_ns();initialHero=hero;anchor[0]=x+2.35f;anchor[1]=y;anchor[2]=z+1.35f;}
 if(hero!=initialHero)return;
 uint32_t i=atomic_load(&peer_slots);
 uint64_t now=usm_now_ns();if(i>=PEER_SLOTS||now<start||now-start>12000000000ull){if(!reportedStop){reportedStop=true;vlog("[PEERSTOP] slots=%u lifetime_end=1\n",i);}return;}
 unsigned sample=(unsigned)((now-start)/900000000ull)%5;
 float xyz[3]={anchor[0]+.12f*(float)sample,anchor[1]+(sample==4?.6f:0.f),anchor[2]+.18f*(float)sample};
 uint32_t slot=atomic_load(&peer_base)+i*PEER_SLOT,palette=slot+128;
 memset(H(slot),0,PEER_SLOT);
 for(unsigned k=0;k<4;k++)STF32(slot+4*(k*5),1.f);
 for(unsigned k=0;k<3;k++)STF32(slot+48+4*k,xyz[k]);
 ST32(slot+64,0x44);ST32(slot+68,66);ST32(slot+72,palette);
 for(unsigned k=0;k<66;k++)for(unsigned j=0;j<16;j++){float v=peer_relative[sample][k][j];if(j>=12&&j<15)v+=xyz[j-12];STF32(palette+64*k+4*j,v);}
 peer_slot_epoch[i]=atomic_load(&peer_epoch);peer_slot_tls[i]=c->tls[0];
 atomic_store(&peer_slots,i+1);
 /* Same game-thread Ctx via original guest_call. Saves/restores regs;
    sentinel RA means hook won't recur. Fourth arg zero invokes original
    default shader 0x971e80; no borrowed local per-frame shader pointer.
    All peer buffers immutable until exit. */
 uint32_t args[4]={mesh,slot,slot+64,0};guest_call(0x770360u,4,args);
 if(i<4||i%30==0)vlog("[PEERDIAG] submit=%u sample=%u root=%.3f %.3f %.3f local=%.3f %.3f %.3f palette=%08x mesh=%08x\n",i,sample,(double)xyz[0],(double)xyz[1],(double)xyz[2],(double)x,(double)y,(double)z,palette,mesh);
}
#endif
'''
def transform(s):
 a='void f_770360(Ctx* c) {\n    menu_trace_mesh(c);\n    remote_mesh_probe(c);'
 assert s.count(a)==1
 s=s.replace(a,CODE+'\n'+a+'\n#if !defined(__APPLE__)\n    peer_diag_submit(c);\n#endif')
 a='extern void __real_f_772810(Ctx*c);';assert s.count(a)==1
 s=s.replace(a,a+'\nstatic bool peer_palette_known(uint32_t p);\nstatic void peer_gpu_generation(uint32_t p,uint32_t tls,uint32_t nth);')
 a=' __real_f_772810(c);\n if(match';assert s.count(a)==1
 s=s.replace(a,''' bool peer=title_mem(node,0x98)&&title_mem(params,32)&&LD32(params)==0x44&&LD32(params+4)==66&&peer_palette_known(LD32(params+8))&&n&&n<=20&&title_mem(ids,n*2);
 uint32_t pp=peer?LD32(params+8):0;
 __real_f_772810(c);
 if(peer){static _Atomic unsigned total;unsigned t=atomic_fetch_add(&total,1)+1;peer_gpu_generation(pp,c->tls[0],t);if(t<=20||t%100==0)vlog("[PEERGPU] consumed=%u palette=%08x section_bones=%u first=%u\\n",t,pp,n,first);}
 if(match''')
 return s
if __name__=='__main__':
 source,log,out,h=sys.argv[1:]
 pathlib.Path(out).write_text(transform(pathlib.Path(source).read_text()))
 pathlib.Path(h).write_text(header(log))
