#!/usr/bin/env python3
"""Read-only private original hero mesh instrumentation, opt-in and bounded.
No remote draws, actor creation, guest writes, or asset export.
"""
from pathlib import Path
PROBE=r'''
static _Atomic uint32_t remote_probe_mesh,remote_probe_palette,remote_probe_n;
static bool remote_mesh_probe_on(void){
#if defined(__APPLE__)
 return false;
#else
 const char*s=getenv("USM_REMOTE_MESH_TRACE");return s&&*s=='1';
#endif
}
static void remote_mesh_probe(Ctx*c){
 if(!remote_mesh_probe_on())return;
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x4f9bb8u)return;
 uint32_t world=LD32(0x95c770u);if(!title_mem(world,0x234))return;
 uint32_t hero=LD32(world+0x230u);if(c->esi!=hero||!title_mem(hero,0x1a))return;
 uint32_t mesh=LD32(sp+4),matrix=LD32(sp+8),params=LD32(sp+12),shader=LD32(sp+16);
 if(matrix!=LD32(hero+0x14)||!title_mem(mesh,0x40)||!title_mem(matrix,64)||!title_mem(params,32))return;
 uint32_t name=LD32(mesh);if(!title_mem(name,32))return;
 uint32_t id=LD32(name),flags=LD32(params),n=LD32(params+4),palette=LD32(params+8),meshbones=LD32(mesh+0x10),bind=LD32(mesh+0x14),sections=LD32(mesh+8);
 bool skin=false;const uint32_t seeds[]={0xeef8a4b7u,0x9ce9e726u,0x30cc68e3u,0xa33ea207u};
 for(unsigned i=0;i<4;i++)if(id>=seeds[i]&&id-seeds[i]<=2)skin=true;
 if(!skin||!(flags&4))return;
 atomic_store(&remote_probe_mesh,mesh);atomic_store(&remote_probe_palette,palette);atomic_store(&remote_probe_n,n);
 uint64_t now=usm_now_ns();static uint64_t last;static unsigned logs;if(logs>=120||now<last||now-last<100000000ull)return;last=now;++logs;
 bool valid=n&&n<=128&&meshbones&&meshbones<=128&&title_mem(palette,(size_t)n*64)&&title_mem(bind,(size_t)meshbones*64);
 uint64_t pose=1469598103934665603ull,rig=1469598103934665603ull;unsigned finite=0;
 if(valid){for(unsigned i=0;i<n*16;i++){float x=LDF32(palette+4*i);if(isfinite(x)&&fabsf(x)<100000.f)finite++;pose^=LD32(palette+4*i);pose*=1099511628211ull;}
  for(unsigned i=0;i<meshbones*16;i++){rig^=LD32(bind+4*i);rig*=1099511628211ull;}}
 if(valid){
  static unsigned captured;static uint64_t captime;
  if(captured<6&&(!captime||now-captime>=900000000ull)){
   captime=now;unsigned sample=captured++;
   char line[768];int z=snprintf(line,sizeof line,"[REMOTEPOSE] sample=%u bone=-1",sample);for(unsigned i=0;i<16&&z>0&&z<(int)sizeof(line);i++)z+=snprintf(line+z,sizeof(line)-z," %.9g",(double)LDF32(matrix+4*i));vlog("%s\n",line);
   for(unsigned bone=0;bone<n;bone++){z=snprintf(line,sizeof line,"[REMOTEPOSE] sample=%u bone=%u",sample,bone);for(unsigned i=0;i<16&&z>0&&z<(int)sizeof(line);i++)z+=snprintf(line+z,sizeof(line)-z," %.9g",(double)LDF32(palette+64*bone+4*i));vlog("%s\n",line);}
  }
 }
 vlog("[REMOTEMESH] hero=%08x vt=%08x mesh=%08x id=%08x flags=%08x count=%u meshcount=%u sections=%u shader=%08x validate=%u finite=%u/%u pose=%016llx rig=%016llx pos %.3f %.3f %.3f palette0 %.3f %.3f %.3f %.3f\n",hero,LD32(hero),mesh,id,flags,n,meshbones,sections,shader,valid,finite,valid?n*16:0,(unsigned long long)pose,(unsigned long long)rig,(double)LDF32(matrix+48),(double)LDF32(matrix+52),(double)LDF32(matrix+56),valid?(double)LDF32(palette+48):0.,valid?(double)LDF32(palette+52):0.,valid?(double)LDF32(palette+56):0.,valid?(double)LDF32(palette+60):0.);
}
#if !defined(__APPLE__)
extern void __real_f_772810(Ctx*c);
static void remote_matrix(uint32_t p,float m[16]){for(unsigned i=0;i<16;i++)m[i]=LDF32(p+4*i);}
/* Original f4139a0 direction ignores input w; f414360 point adds translation regardless of homogeneous w. */
static void remote_mul(const float*a,const float*b,float*out){for(unsigned r=0;r<4;r++)for(unsigned c=0;c<4;c++){out[4*r+c]=r==3?b[12+c]:0.f;for(unsigned k=0;k<3;k++)out[4*r+c]+=a[4*r+k]*b[4*k+c];}}
void __wrap_f_772810(Ctx*c){
 uint32_t node=0,remap=0,mesh=0,params=0,n=0,ids=0,cap=0,first=0,palette=0,bind=0;bool match=false;uint64_t hash=1469598103934665603ull;unsigned max=0;
 if(remote_mesh_probe_on()&&title_mem(c->esp,16)){
  first=LD32(c->esp+4);node=LD32(c->esp+8);remap=LD32(c->esp+12);
  if(title_mem(node,0x98)&&title_mem(remap,16)){
   mesh=LD32(node+0x88);params=LD32(node+0x90);n=LD32(remap+8);ids=LD32(remap+0xc);cap=atomic_load(&remote_probe_n);
   if(mesh==atomic_load(&remote_probe_mesh)&&title_mem(mesh,0x40)&&title_mem(params,32)&&LD32(params)==0x44&&LD32(params+8)==atomic_load(&remote_probe_palette)&&n&&n<=32&&cap&&cap<=128&&title_mem(ids,n*2)){
    palette=LD32(params+8);bind=LD32(mesh+0x14);
    for(unsigned i=0;i<n;i++){unsigned k=LD16(ids+i*2);if(k>max)max=k;hash^=k;hash*=1099511628211ull;}
    match=max<cap&&title_mem(palette,(size_t)cap*64)&&title_mem(bind,(size_t)cap*64);
   }
  }
 }
 __real_f_772810(c);
 if(match&&title_mem(node+0x80,4)&&title_mem(LD32(node+0x80),64)&&title_mem(0x972b20u,n*48)){
  float inv[16],root[16],product[16],err=0.f,invErr=0.f;remote_matrix(LD32(node+0x80),inv);remote_matrix(node,root);remote_mul(root,inv,product);
  for(unsigned i=0;i<16;i++)if(i%4!=3){float d=fabsf(product[i]-(i%5==0?1.f:0.f));if(d>invErr)invErr=d;}
  for(unsigned i=0;i<n;i++){unsigned k=LD16(ids+2*i);float a[16],b[16],tmp[16],expected[16];remote_matrix(bind+k*64,a);remote_matrix(palette+k*64,b);remote_mul(a,b,tmp);remote_mul(tmp,inv,expected);
   for(unsigned col=0;col<3;col++)for(unsigned row=0;row<4;row++){float d=fabsf(expected[4*row+col]-LDF32(0x972b20u+48*i+4*(4*col+row)));if(d>err)err=d;}}
  static uint64_t seen[32];static unsigned used;bool dup=false;for(unsigned i=0;i<used;i++)if(seen[i]==hash)dup=true;
  if(!dup&&used<32){seen[used++]=hash;if(used<=2){unsigned k=LD16(ids);float a[16],b[16],tmp[16],expected[16];remote_matrix(bind+k*64,a);remote_matrix(palette+k*64,b);remote_mul(a,b,tmp);remote_mul(tmp,inv,expected);vlog("[REMOTEVSAMPLE] bone=%u rootW %.4f invW %.4f worldW %.4f bindW %.4f expect %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f actual %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f\n",k,(double)root[15],(double)inv[15],(double)b[15],(double)a[15],(double)expected[0],(double)expected[4],(double)expected[8],(double)expected[12],(double)expected[1],(double)expected[5],(double)expected[9],(double)expected[13],(double)expected[2],(double)expected[6],(double)expected[10],(double)expected[14],(double)LDF32(0x972b20u),(double)LDF32(0x972b24u),(double)LDF32(0x972b28u),(double)LDF32(0x972b2cu),(double)LDF32(0x972b30u),(double)LDF32(0x972b34u),(double)LDF32(0x972b38u),(double)LDF32(0x972b3cu),(double)LDF32(0x972b40u),(double)LDF32(0x972b44u),(double)LDF32(0x972b48u),(double)LDF32(0x972b4cu));}vlog("[REMOTEUPLOAD] start=%u count=%u max=%u cap=%u hash=%016llx root_inverse_err=%.7g vs_mat_err=%.7g\n",first,n,max,cap,(unsigned long long)hash,(double)invErr,(double)err);}
 }
}
#endif
'''
def transform(s):
 anchor='void f_770360(Ctx* c) {\n    menu_trace_mesh(c);'
 assert s.count(anchor)==1
 return s.replace(anchor,PROBE+'\n'+anchor+'\n    remote_mesh_probe(c);')
if __name__=='__main__':
 import sys
 Path(sys.argv[2]).write_text(transform(Path(sys.argv[1]).read_text()))
