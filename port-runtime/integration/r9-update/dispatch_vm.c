#include "dispatch_vm.h"
#include <string.h>
#define MAX_WASM 512u
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
typedef struct {const uint8_t*p,*end;} Cursor;
static bool byte(Cursor*c,uint8_t*v){if(c->p==c->end)return false;*v=*c->p++;return true;}
/* Enforce canonical unsigned LEB128, bounded to uint32_t. */
static bool uleb(Cursor*c,uint32_t*v){uint32_t n=0;uint8_t b=0;for(unsigned i=0;i<5;i++){if(!byte(c,&b)||(i==4&&(b&0xf0)))return false;n|=(uint32_t)(b&127)<<(7*i);if(!(b&128)){if(i&&!(b&127))return false;*v=n;return true;}}return false;}
/* Signed i32 constant LEB128; validate terminal high/sign bits, no signed-overflow shifts. */
static bool sleb(Cursor*c,uint32_t*v){uint32_t n=0;uint8_t b=0;for(unsigned i=0;i<5;i++){if(!byte(c,&b))return false;if(i==4&&((b&0x78)!=0&&(b&0x78)!=0x78))return false;n|=(uint32_t)(b&127)<<(7*i);if(!(b&128)){unsigned bits=7*(i+1);if(bits<32&&(b&64))n|=UINT32_MAX<<bits;*v=n;return true;}}return false;}
static bool section(Cursor*c,uint8_t id,Cursor*out){uint8_t b;uint32_t n;if(!byte(c,&b)||b!=id||!uleb(c,&n)||(size_t)(c->end-c->p)<n)return false;*out=(Cursor){c->p,c->p+n};c->p+=n;return true;}
static bool exact(Cursor c,const uint8_t*p,size_t n){return (size_t)(c.end-c.p)==n&&!memcmp(c.p,p,n);}
static unsigned pop(uint8_t op){switch(op){case 0x20:case 0x41:return 0;case 0x45:case 0x69:return 1;case 0x1b:return 3;case 0x46:case 0x47:case 0x49:case 0x4b:case 0x4d:case 0x4f:case 0x6a:case 0x6b:case 0x6c:case 0x6e:case 0x70:case 0x71:case 0x72:case 0x73:case 0x74:case 0x76:return 2;default:return 255;}}
static bool decode(const uint8_t*p,size_t n,DispatchProgram*out){
 static const uint8_t magic[]={0,0x61,0x73,0x6d,1,0,0,0};
 static const uint8_t type1[]={1,0x60,1,0x7f,1,0x7f};
 static const uint8_t type3[]={1,0x60,3,0x7f,0x7f,0x7f,1,0x7f};
 unsigned arity=out->id==DISPATCH_ID_CLOCK?3:1;
 const uint8_t*type=arity==3?type3:type1;size_t type_n=arity==3?sizeof type3:sizeof type1;
 out->arity=arity;
 static const uint8_t func[]={1,0};static const uint8_t exp[]={1,3,'r','u','n',0,0};
 if(n<8||n>MAX_WASM||memcmp(p,magic,8))return false;
 Cursor c={p+8,p+n},s,b;
 if(!section(&c,1,&s)||!exact(s,type,type_n)||!section(&c,3,&s)||!exact(s,func,sizeof func)||!section(&c,7,&s)||!exact(s,exp,sizeof exp)||!section(&c,10,&s)||c.p!=c.end)return false;
 uint32_t count,z,locals;if(!uleb(&s,&count)||count!=1||!uleb(&s,&z)||(size_t)(s.end-s.p)!=z)return false;b=s;
 if(!uleb(&b,&locals)||locals)return false;
 unsigned depth=0,ops=0;uint8_t op;
 while(byte(&b,&op)){
  if(op==0x0b){if(depth!=1||!ops||b.p!=b.end)return false;out->count=ops;return true;}
  unsigned take=pop(op);if(take==255||take>depth||ops>=DISPATCH_MAX_OPS)return false;
  uint32_t arg=0;if(op==0x20&&(!uleb(&b,&arg)||arg>=arity))return false;if(op==0x41&&!sleb(&b,&arg))return false;
  depth=depth-take+1;if(depth>16)return false;
  out->ops[ops++]=(DispatchOp){op,arg};
 }return false;
}
bool dispatch_load(const uint8_t*p,size_t n,uint32_t min,const uint8_t build[32],DispatchVerify verify,void*ctx,DispatchProgram*out){
 /* magic + ABI + version + exact guest address + body len + SHA256 build binding + wasm + RSA2048 signature */
 if(out)memset(out,0,sizeof *out);
 if(!p||!build||!out||!verify||n<56+DISPATCH_SIG||n>56+MAX_WASM+DISPATCH_SIG||memcmp(p,"USMDCALL",8)||rd(p+8)!=1||memcmp(p+24,build,32))return false;
 uint32_t ver=rd(p+12),id=rd(p+16),sz=rd(p+20);
 if(ver<=min||(id!=DISPATCH_ID_TIME&&id!=DISPATCH_ID_MASK&&id!=DISPATCH_ID_CLOCK&&id!=DISPATCH_ID_SWING_ENTRY)||sz!=n-56-DISPATCH_SIG)return false;
 if(!verify(p,n-DISPATCH_SIG,p+n-DISPATCH_SIG,DISPATCH_SIG,ctx))return false;
 DispatchProgram v={.id=id,.version=ver};if(!decode(p+56,sz,&v))return false;*out=v;return true;
}
bool dispatch_eval_multi(const DispatchProgram*p,const uint32_t*args,unsigned arity,uint32_t*out){
 if(!p||!args||!out||arity!=p->arity||arity<1||arity>3||!p->count||p->count>DISPATCH_MAX_OPS)return false;
 uint32_t s[16];unsigned d=0;
 for(unsigned i=0;i<p->count;i++){
  DispatchOp x=p->ops[i];unsigned take=pop(x.op);if(take==255||take>d||d-take>=16)return false;
  uint32_t a=0,b=0,c=0,r=0;if(take==3)c=s[--d];if(take>=2)b=s[--d];if(take>=1)a=s[--d];
  switch(x.op){
   case 0x20:if(x.arg>=arity)return false;r=args[x.arg];break;case 0x41:r=x.arg;break;
   case 0x45:r=!a;break;case 0x69:r=(uint32_t)__builtin_popcount(a);break;
   case 0x1b:r=c?a:b;break;case 0x46:r=a==b;break;case 0x47:r=a!=b;break;
   case 0x49:r=a<b;break;case 0x4b:r=a>b;break;case 0x4d:r=a<=b;break;case 0x4f:r=a>=b;break;
   case 0x6a:r=a+b;break;case 0x6b:r=a-b;break;case 0x6c:r=a*b;break;
   case 0x6e:if(!b)return false;r=a/b;break;case 0x70:if(!b)return false;r=a%b;break;
   case 0x71:r=a&b;break;case 0x72:r=a|b;break;case 0x73:r=a^b;break;
   case 0x74:r=a<<(b&31);break;case 0x76:r=a>>(b&31);break;
   default:return false;
  }s[d++]=r;
 }
 if(d!=1)return false;
 *out=s[0];return true;
}

bool dispatch_eval(const DispatchProgram*p,uint32_t arg,uint32_t*out){return dispatch_eval_multi(p,&arg,1,out);}
bool dispatch_record_decode(const uint8_t*p,size_t n,uint32_t version,const uint8_t build[32],DispatchSet*out){
  if(out)memset(out,0,sizeof *out);
  /* magic + ABI + 32-byte exact executable build binding + count; each sorted ID/len/wasm. */
  if(!p||!out||!build||!version||n<48||n>48+DISPATCH_MAX_ENTRIES*(8+MAX_WASM)||memcmp(p,"USMWASM1",8)||rd(p+8)!=1||memcmp(p+12,build,32))return false;
  unsigned count=rd(p+44);if(!count||count>DISPATCH_MAX_ENTRIES)return false;
  size_t at=48;uint32_t prior=0;DispatchSet set={.count=count};
  for(unsigned i=0;i<count;i++){
    if(at>n||n-at<8)return false;
    uint32_t id=rd(p+at),size=rd(p+at+4);at+=8;
    if(id<=prior||(id!=DISPATCH_ID_TIME&&id!=DISPATCH_ID_MASK&&id!=DISPATCH_ID_CLOCK&&id!=DISPATCH_ID_SWING_ENTRY)||size>MAX_WASM||size>n-at)return false;
    DispatchProgram prog={.id=id,.version=version};if(!decode(p+at,size,&prog))return false;
    set.program[i]=prog;prior=id;at+=size;
  }
  if(at!=n)return false;
  *out=set;return true;
}
