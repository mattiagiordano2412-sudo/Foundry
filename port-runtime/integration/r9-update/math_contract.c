#include "math_contract.h"
#include "rt.h"
#include <math.h>
#include <string.h>
#define WASM_MAX 1024u
typedef struct{const uint8_t*p,*e;} Cur;
static bool b(Cur*c,uint8_t*v){if(c->p==c->e)return false;*v=*c->p++;return true;}
static bool u(Cur*c,uint32_t*v){uint32_t n=0;uint8_t x;for(unsigned i=0;i<5;i++){if(!b(c,&x)||(i==4&&(x&0xf0)))return false;n|=(uint32_t)(x&127)<<(7*i);if(!(x&128)){if(i&&!(x&127))return false;*v=n;return true;}}return false;}
static bool sec(Cur*c,uint8_t n,Cur*s){uint8_t q;uint32_t z;if(!b(c,&q)||q!=n||!u(c,&z)||(size_t)(c->e-c->p)<z)return false;*s=(Cur){c->p,c->p+z};c->p+=z;return true;}
static bool eq(Cur*c,uint8_t n){uint8_t v;return b(c,&v)&&v==n;}
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static unsigned take(uint8_t o){switch(o){case 0x20:case 0x43:return 0;case 0x8c:case 0x91:return 1;case 0x92:case 0x93:case 0x94:case 0x95:return 2;default:return 255;}}
bool math_decode_wasm(const MathContract*k,const uint8_t*p,size_t n,MathProgram*out){
 if(!k||!out||!p||n<8||n>WASM_MAX||memcmp(p,"\0asm\1\0\0\0",8))return false;
 Cur c={p+8,p+n},s;uint32_t z;
 if(!sec(&c,1,&s)||!eq(&s,1)||!eq(&s,0x60)||!u(&s,&z)||z!=k->nr)return false;
 for(unsigned i=0;i<k->nr;i++)if(!eq(&s,0x7d))return false;
 unsigned result=k->xp?1:k->nw;
 if(!u(&s,&z)||z!=result)return false;
 for(unsigned i=0;i<result;i++)if(!eq(&s,0x7d))return false;
 if(s.p!=s.e||!sec(&c,3,&s)||!eq(&s,1)||!eq(&s,0)||s.p!=s.e||
    !sec(&c,7,&s)||!eq(&s,1)||!eq(&s,3)||!eq(&s,'r')||!eq(&s,'u')||!eq(&s,'n')||!eq(&s,0)||!eq(&s,0)||s.p!=s.e||
    !sec(&c,10,&s)||c.p!=c.e||!u(&s,&z)||z!=1||!u(&s,&z)||(size_t)(s.e-s.p)!=z||!u(&s,&z)||z!=0)return false;
 MathProgram v={.c=k};unsigned depth=0;uint8_t op;
 while(b(&s,&op)){
  if(op==0x0b){if(depth!=result||!v.nops||s.p!=s.e)return false;*out=v;return true;}
  unsigned pop=take(op);if(pop>depth||v.nops>=MATH_OPS)return false;
  MathOp q={.op=op};
  if(op==0x20){if(!u(&s,&z)||z>=k->nr)return false;q.arg=z;}
  if(op==0x43){if(s.e-s.p<4)return false;z=rd(s.p);s.p+=4;memcpy(&q.imm,&z,4);if(!isfinite(q.imm))return false;}
  depth=depth-pop+1;if(depth>32)return false;v.ops[v.nops++]=q;
 }
 return false;
}
bool math_eval(const MathProgram*p,const float*in,float*out){
 if(!p||!p->c||!p->nops||p->nops>MATH_OPS)return false;
 float st[32];unsigned d=0;
 for(unsigned i=0;i<p->nops;i++){
  MathOp q=p->ops[i];unsigned pop=take(q.op);if(pop>d||d-pop>=32)return false;
  float a=0,bb=0,r=0;if(pop==2)bb=st[--d];if(pop>=1)a=st[--d];
  switch(q.op){case 0x20:if(q.arg>=p->c->nr)return false;r=in[q.arg];break;case 0x43:r=q.imm;break;
   case 0x8c:r=-a;break;case 0x91:if(a<0)return false;r=sqrtf(a);break;
   case 0x92:r=a+bb;break;case 0x93:r=a-bb;break;case 0x94:r=a*bb;break;case 0x95:if(bb==0)return false;r=a/bb;break;
   default:return false;
  }
  if(!isfinite(r))return false;
  st[d++]=r;
 }
 unsigned n=p->c->xp?1:p->c->nw;if(d!=n)return false;
 for(unsigned i=0;i<n;i++)out[i]=st[i];
 return true;
}
bool math_record_decode(const uint8_t*r,size_t size,uint32_t version,const uint8_t build[32],MathSet*out){
 if(out)memset(out,0,sizeof *out);
 if(!r||!out||!build||!version||size<48||size>48+MATH_MAX*(8+WASM_MAX)||
    memcmp(r,"USMMATH1",8)||rd(r+8)!=1||memcmp(r+12,build,32)||rd(r+44)>MATH_MAX||!rd(r+44))return false;
 out->version=version;out->count=rd(r+44);size_t at=48;uint32_t prev=0;
 for(unsigned i=0;i<out->count;i++){
  if(at>size||size-at<8)goto fail;
  uint32_t id=rd(r+at),z=rd(r+at+4);at+=8;
  if(id<=prev||z>WASM_MAX||z>size-at)goto fail;
  const MathContract*k=NULL;for(unsigned j=0;j<contract_count;j++)if(contracts[j].id==id){k=&contracts[j];break;}
  if(!k||!math_decode_wasm(k,r+at,z,&out->p[i]))goto fail;
  prev=id;at+=z;
 }
 if(at!=size)goto fail;
 return true;
fail: memset(out,0,sizeof *out);return false;
}
bool math_load_signed(const uint8_t*p,size_t n,uint32_t min,const uint8_t build[32],MathVerify verify,void*ctx,MathSet*out){
 if(out)memset(out,0,sizeof *out);
 if(!p||!out||!verify||!build||n<28+48+256||n>28+48+MATH_MAX*(8+WASM_MAX)+256||
    memcmp(p,"USMDATA2",8)||rd(p+8)!=9||rd(p+12)<=min||rd(p+16)!=1||rd(p+20)!=11||rd(p+24)!=n-28-256)return false;
 if(!verify(p,n-256,p+n-256,256,ctx))return false;
 return math_record_decode(p+28,n-28-256,rd(p+12),build,out);
}
static bool overlap(uint32_t a,uint32_t b){return a<=b?b-a<4:a-b<4;}
static bool address(uint32_t root,uint8_t off,uint32_t*out){
 if(root>UINT32_MAX-off)return false;
 uint32_t x=root+off;if((x&3)||!math_guest_span(x,4))return false;*out=x;return true;
}
static bool output_valid(const MathProgram*p,const float*in,float*out){
 if(!math_eval(p,in,out))return false;
 unsigned n=p->c->xp?1:p->c->nw;
 for(unsigned i=0;i<n;i++)if(!isfinite(out[i])||fabsf(out[i])>1e8f)return false;
 return true;
}
bool math_guest_try_ex(const MathProgram*p,Ctx*c,bool exclusive_fixture,bool*module_error){
 if(module_error)*module_error=false;
 if(!p||!p->c||!c||!exclusive_fixture)return false;
 const MathContract*k=p->c;
 if((c->esp&3)||c->esp>UINT32_MAX-28||!math_guest_span(c->esp,28)||c->fdepth>7)return false;
 uint32_t root[8]={c->eax,c->ecx,c->edx,c->esp};
 for(unsigned i=4;i<8;i++)root[i]=LD32(c->esp+4*(i-3));
 uint32_t args[7];for(unsigned i=0;i<7;i++)args[i]=LD32(c->esp+4*i);
 uint32_t raddr[16],waddr[9],rpre[16],wpre[9];float in[16],out[9];
 for(unsigned i=0;i<k->nr;i++){MathSpan s=k->read[i];if(!address(root[s.root],s.offset,&raddr[i]))return false;rpre[i]=LD32(raddr[i]);memcpy(&in[i],&rpre[i],4);if(!isfinite(in[i])||fabsf(in[i])>1e6f)return false;}
 for(unsigned i=0;i<k->nw;i++){
  MathSpan s=k->write[i];if(!address(root[s.root],s.offset,&waddr[i]))return false;
  for(unsigned j=0;j<7;j++)if(overlap(waddr[i],c->esp+4*j))return false;
  for(unsigned j=0;j<i;j++)if(overlap(waddr[i],waddr[j]))return false;
  for(unsigned j=0;j<k->nr;j++)if(overlap(waddr[i],raddr[j])&&(s.root!=k->read[j].root||s.offset!=k->read[j].offset))return false;
  wpre[i]=LD32(waddr[i]);
 }
 if(!output_valid(p,in,out)){
  /* Only flag signed logic fault if stock computation would be valid under same inputs.
   * Native-ineligible (e.g. original zero divisor, alias, preimage mismatch) simply falls back. */
  if(module_error){MathProgram stock;float ref[9];if(math_decode_wasm(k,k->stock,k->stock_size,&stock)&&output_valid(&stock,in,ref))*module_error=true;}
  return false;
 }
 /* Buffered preimage validation and exact native write locations only. */
 for(unsigned i=0;i<7;i++)if(LD32(c->esp+4*i)!=args[i])return false;
 for(unsigned i=0;i<k->nr;i++)if(!math_guest_span(raddr[i],4)||LD32(raddr[i])!=rpre[i])return false;
 for(unsigned i=0;i<k->nw;i++)if(!math_guest_span(waddr[i],4)||LD32(waddr[i])!=wpre[i])return false;
 for(unsigned i=0;i<k->nw;i++){uint32_t bits;memcpy(&bits,&out[i],4);ST32(waddr[i],bits);}
 c->eax=root[k->regs[0]];c->ecx=root[k->regs[1]];c->edx=root[k->regs[2]];
 if(k->xp)FPUSH(out[0]);
 c->target=args[0];c->esp+=4+k->pop;return true;
}

bool math_guest_try(const MathProgram*p,Ctx*c,bool exclusive_fixture){return math_guest_try_ex(p,c,exclusive_fixture,NULL);}
