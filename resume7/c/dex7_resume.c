#include "dex7_resume.h"
#include "p114_ramkey.h"
#include <string.h>
static const uint8_t mac_label[]="DexLink-v7 owner resume mac key v1";
static const uint8_t kdf_label[]="DexLink-v7 owner resume derive key v1";
static const uint8_t frame_domain[]="DexLink-v7 owner resume authentication v1";
static const uint8_t session_domain[]="DexLink-v7 owner resume session v1";
static bool nz(const uint8_t*p,size_t n){uint8_t a=0;while(n--)a|=*p++;return a!=0;}
static bool eq(const uint8_t*a,const uint8_t*b,size_t n){uint8_t x=0;while(n--)x|=*a++^*b++;return x==0;}
static void encode(uint8_t*p,const d7_binding*b){memcpy(p,b->pair,16);memcpy(p+16,b->phone,16);memcpy(p+32,b->watch,16);for(unsigned i=0;i<8;i++)p[48+i]=(uint8_t)(b->generation>>(56-8*i));}
static bool overlap(const void*a,size_t an,const void*b,size_t bn){
 uintptr_t x=(uintptr_t)a,y=(uintptr_t)b;return x<=y?y-x<an:x-y<bn;
}
static bool binding_ok(const d7_binding*b){return b&&b->generation&&nz(b->pair,16)&&nz(b->phone,16)&&nz(b->watch,16)&&!eq(b->phone,b->watch,16);}
static bool domain_hmac(const uint8_t*k,const uint8_t*label,size_t ln,const uint8_t*data,size_t n,uint8_t out[32]){
 uint8_t temp[192];if(ln+n>sizeof temp)return false;memcpy(temp,label,ln);memcpy(temp+ln,data,n);
 bool ok=p114_hmac_sha256(k,32,temp,ln+n,out);p114_wipe(temp,sizeof temp);return ok;
}
void d7_close(d7_resume*s){if(s){p114_wipe(s,sizeof *s);s->closed=true;s->started_once=true;}}
bool d7_tick(d7_resume*s,uint32_t now){
 if(!s||!s->started_once||s->closed)return false;
 if((uint32_t)(now-s->started)>=10000u||!s->p.alive(s->p.ctx,&s->bind)){d7_close(s);return false;}return true;
}
bool d7_init(d7_resume*s,const d7_policy*p,const d7_binding*b,unsigned role,uint8_t root[32],uint32_t now){
 if(!root)return false;
 /* Invalid alias is an integration error: do not wipe through another object. */
 if((s&&overlap(s,sizeof *s,root,32))||(b&&overlap(b,sizeof *b,root,32))||(p&&overlap(p,sizeof *p,root,32))||
 (s&&b&&overlap(s,sizeof *s,b,sizeof *b))||(s&&p&&overlap(s,sizeof *s,p,sizeof *p)))return false;
 bool ok=s&&!s->started_once&&!s->closed&&p&&p->alive&&p->random&&p->storage_qualified&&p->entropy_qualified&&p->owner_qualified&&p->local_tap_qualified&&binding_ok(b)&&(role==D7_PHONE||role==D7_WATCH)&&nz(root,32);
 if(ok)ok=p->alive(p->ctx,b);
 if(!ok){p114_wipe(root,32);return false;}
 memset(s,0,sizeof *s);s->started_once=true;s->p=*p;s->bind=*b;s->role=(uint8_t)role;s->started=now;
 uint8_t enc[D7_BIND];encode(enc,b);
 ok=domain_hmac(root,mac_label,sizeof mac_label-1,enc,sizeof enc,s->mac)&&domain_hmac(root,kdf_label,sizeof kdf_label-1,enc,sizeof enc,s->kdf);
 p114_wipe(root,32);p114_wipe(enc,sizeof enc);
 uint8_t *nonce=role==D7_PHONE?s->na:s->nb;
 if(!ok||!s->p.random(s->p.ctx,nonce,32)||!nz(nonce,32)||!d7_tick(s,now)){d7_close(s);return false;}return true;
}
static bool tag(d7_resume*s,const uint8_t*b,uint8_t*out){return domain_hmac(s->mac,frame_domain,sizeof frame_domain-1,b,122,out);}
static bool emit(d7_resume*s,unsigned type,uint8_t*out){out[0]=7;out[1]=(uint8_t)type;encode(out+2,&s->bind);memcpy(out+58,s->na,32);memcpy(out+90,s->nb,32);return tag(s,out,out+122);}
static bool derive(d7_resume*s){
 uint8_t material[121];encode(material,&s->bind);memcpy(material+56,s->na,32);memcpy(material+88,s->nb,32);material[120]=1;
 bool ok=domain_hmac(s->kdf,session_domain,sizeof session_domain-1,material,sizeof material,s->secret);p114_wipe(material,sizeof material);
 if(ok){p114_wipe(s->mac,32);p114_wipe(s->kdf,32);s->ready=true;}return ok;
}
bool d7_phone_start(d7_resume*s,uint8_t out[D7_FRAME],uint32_t now){
 if(s&&out&&overlap(s,sizeof *s,out,D7_FRAME)){d7_close(s);return false;}
 if(!out||!d7_tick(s,now)||s->role!=D7_PHONE||s->stage!=0||!emit(s,1,out)||!d7_tick(s,now)){if(out)p114_wipe(out,D7_FRAME);d7_close(s);return false;}
 s->stage=1;return true;
}
bool d7_receive(d7_resume*s,const uint8_t*in,size_t n,uint8_t out[D7_FRAME],size_t*used,uint32_t now){
 if((s&&used&&overlap(s,sizeof *s,used,sizeof *used))||(s&&out&&overlap(s,sizeof *s,out,D7_FRAME))||
 (s&&in&&overlap(s,sizeof *s,in,n))||(in&&out&&overlap(in,n,out,D7_FRAME))||
 (used&&in&&overlap(used,sizeof *used,in,n))||(used&&out&&overlap(used,sizeof *used,out,D7_FRAME))){d7_close(s);return false;}
 if(used)*used=0;
 uint8_t binding[D7_BIND],proof[32];bool ok=false;
 if(!d7_tick(s,now)||!in||!out||!used||n!=D7_FRAME||s->ready||in[0]!=7)goto end;
 encode(binding,&s->bind);if(!eq(binding,in+2,D7_BIND)||!tag(s,in,proof)||!eq(proof,in+122,32))goto end;
 if(s->role==D7_WATCH&&s->stage==0&&in[1]==1&&nz(in+58,32)&&!nz(in+90,32)&&!eq(in+58,s->nb,32)){
  memcpy(s->na,in+58,32);ok=emit(s,2,out);s->stage=2;*used=D7_FRAME;
 }else if(s->role==D7_PHONE&&s->stage==1&&in[1]==2&&eq(in+58,s->na,32)&&nz(in+90,32)&&!eq(in+90,s->na,32)){
  memcpy(s->nb,in+90,32);ok=emit(s,3,out);s->stage=3;*used=D7_FRAME;
 }else if(s->role==D7_WATCH&&s->stage==2&&in[1]==3&&eq(in+58,s->na,32)&&eq(in+90,s->nb,32)){
  ok=emit(s,4,out)&&derive(s);s->stage=4;*used=D7_FRAME;
 }else if(s->role==D7_PHONE&&s->stage==3&&in[1]==4&&eq(in+58,s->na,32)&&eq(in+90,s->nb,32)){
  ok=derive(s);s->stage=4;p114_wipe(out,D7_FRAME);
 }
 if(ok)ok=d7_tick(s,now);
end:p114_wipe(binding,sizeof binding);p114_wipe(proof,sizeof proof);
 if(!ok){if(out)p114_wipe(out,D7_FRAME);if(used)*used=0;d7_close(s);}
 return ok;
}
bool d7_take(d7_resume*s,uint8_t out[32],uint32_t now){
 if(s&&out&&overlap(s,sizeof *s,out,32)){d7_close(s);return false;}
 if(!out||!d7_tick(s,now)||!s->ready){if(out)p114_wipe(out,32);d7_close(s);return false;}
 memcpy(out,s->secret,32);bool valid=d7_tick(s,now);d7_close(s);if(!valid)p114_wipe(out,32);return valid;
}
