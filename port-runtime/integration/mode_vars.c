#include "mode_vars.h"
#include <string.h>
#define ONE 0x3f800000u
static const uint32_t story[4]={0,ONE,0,0}, free_roam[4]={ONE,0,ONE,ONE};
/* Bytecode 1d01 pushes exact IEEE-754 literal; 1c11 stores four bytes into
   the relocated original script variable address (confirmed f_5ae779/5ae75e).
   Each branch's literal and destination must match on both sides. */
static bool pair(const ModeMem*m,uint32_t p,uint32_t val,uint32_t*out){
 if(m->read16(m->ctx,p)!=0x1d01u || m->read16(m->ctx,p+6)!=0x1c11u)return false;
 uint32_t v=((uint32_t)m->read16(m->ctx,p+2)<<16)|m->read16(m->ctx,p+4);
 uint32_t a=((uint32_t)m->read16(m->ctx,p+8)<<16)|m->read16(m->ctx,p+10);
 if(v!=val||!a||(a&3)||!m->span(m->ctx,a,4))return false;
 *out=a;return true;
}
static bool decode(const ModeMem*m,uint32_t p,unsigned *script,uint32_t out[4]){
 if(!p||p>UINT32_MAX-0x70||!m->span(m->ctx,p,0x70)||m->read16(m->ctx,p)!=0x1d06u)return false;
 uint32_t a,b; if(m->read16(m->ctx,p+4)==0x0205u && m->read16(m->ctx,p+6)==0x10u &&
 pair(m,p+8,0,&a)&&pair(m,p+0x18,ONE,&b)&&a==b){
  if(m->read16(m->ctx,p+0x14)!=0x0305u||m->read16(m->ctx,p+0x16)!=0xcu)return false;
  *script=0;out[0]=a;return true;
 }
 if(m->read16(m->ctx,p+4)!=0x1d06u||m->read16(m->ctx,p+0x20)!=0x0205u||m->read16(m->ctx,p+0x22)!=0x28u)return false;
 if(m->read16(m->ctx,p+0x48)!=0x0305u||m->read16(m->ctx,p+0x4a)!=0x24u)return false;
 for(unsigned i=0;i<3;i++){if(!pair(m,p+0x24+12*i,story[i+1],&a)||!pair(m,p+0x4c+12*i,free_roam[i+1],&b)||a!=b)return false;out[i+1]=a;}
 if(out[2]-out[1]!=0x18u||out[3]-out[1]!=0x1cu)return false;
 *script=1;return true;
}
bool mode_vars_capture(ModeVars*v,const ModeMem*m,uint32_t pc){
 uint32_t fields[4]={0};unsigned s;if(v->active||!decode(m,pc,&s,fields))return false;
 if(v->pc[s]&&v->pc[s]!=pc){memset(v,0,sizeof *v);return false;}
 v->pc[s]=pc;if(s==0)v->field[0]=fields[0];else memcpy(v->field+1,fields+1,12);return true;
}
static bool valid(ModeVars*v,const ModeMem*m){
 uint32_t f[4]={0};unsigned s;
 if(!v->pc[0]||!v->pc[1]||v->pc[0]==v->pc[1]||!decode(m,v->pc[0],&s,f)||s!=0||!decode(m,v->pc[1],&s,f)||s!=1)return false;
 for(unsigned i=0;i<4;i++){if(f[i]!=v->field[i])return false;for(unsigned j=0;j<i;j++)if(f[i]==f[j])return false;}
 return true;
}
bool mode_vars_values(ModeVars*v,const ModeMem*m,uint32_t out[4]){
 if(!valid(v,m))return false;
 for(unsigned i=0;i<4;i++)out[i]=m->read32(m->ctx,v->field[i]);
 return true;
}
bool mode_vars_can_enter(ModeVars*v,const ModeMem*m){uint32_t a[4];return !v->active&&mode_vars_values(v,m,a)&&!memcmp(a,story,sizeof a);}
static bool put_values(ModeVars*v,const ModeMem*m,const uint32_t dst[4],const uint32_t before[4]){
 for(unsigned i=0;i<4;i++)m->write32(m->ctx,v->field[i],dst[i]);
 uint32_t got[4];if(mode_vars_values(v,m,got)&&!memcmp(got,dst,16))return true;
 /* All four destinations were validated immediately before this synchronous
    game-thread transaction. Preserve prior values on failure. */
 for(unsigned i=0;i<4;i++)m->write32(m->ctx,v->field[i],before[i]);
 return false;
}
bool mode_vars_enter(ModeVars*v,const ModeMem*m){if(!mode_vars_can_enter(v,m)||!put_values(v,m,free_roam,story))return false;v->active=true;return true;}
bool mode_vars_restore(ModeVars*v,const ModeMem*m){uint32_t before[4];if(!v->active||!mode_vars_values(v,m,before)||!put_values(v,m,story,before))return false;v->active=false;return true;}
