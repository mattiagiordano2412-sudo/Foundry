#include "dex5_phone_turn.h"
#include <string.h>
#define DATA 5u
#define BATCH 6u
#define THINK 3u
#define SPEAK 4u
#define IDLE 1u
#define DEADLINE 45000u
static void wipe(void*p,size_t n){volatile uint8_t*b=p;while(n--)*b++=0;}
static bool valid(const d5p_turn*t){return t&&t->initialized&&t->state!=D5P_FAULT&&t->state!=D5P_DONE&&t->state!=D5P_CANCELLED;}
static void clear_capture(d5p_turn*t){if(t->capture&&t->capture_bytes)wipe(t->capture,t->capture_bytes);t->capture_bytes=0;}
static void clear_reply(d5p_turn*t){if(t->reply&&t->reply_bytes)wipe(t->reply,t->reply_bytes);t->reply_bytes=0;t->reply_frames=0;t->reply_ready=false;}
static void fail(d5p_turn*t){if(!t||!t->initialized)return;clear_capture(t);clear_reply(t);wipe(&t->plan,sizeof t->plan);wipe(&t->input,sizeof t->input);t->pending=false;t->state=D5P_FAULT;}
void d5p_close(d5p_turn*t){if(t&&t->initialized){fail(t);wipe(t,sizeof *t);}}
static bool tick(d5p_turn*t,uint32_t now){
 if(!valid(t))return false;
 /* Unsigned modular time, no backwards jump less than 2^31. */
 if((uint32_t)(now-t->last_now)>0x7fffffffu){fail(t);return false;}
 t->last_now=now;
 if((t->state==D5P_WAIT||t->state==D5P_RECEIVE)&&(uint32_t)(now-t->ended_at)>=DEADLINE){fail(t);return false;}
 return true;
}
bool d5p_init(d5p_turn*t,uint8_t*c,size_t cc,uint8_t*r,size_t rc,unsigned cap,unsigned txn,uint32_t uncertainty,uint32_t now){
 if(!t||t->initialized||!c||!r||cc<3200u||cc>D5P_CAPTURE_MAX||cc%160u||!cap||cap>D5P_MAX_FRAMES||rc<160u*cap||rc>160u*D5P_MAX_FRAMES||txn<15u||txn>50u||uncertainty<1000u||uncertainty>10000u)return false;
 uintptr_t a=(uintptr_t)c,b=(uintptr_t)r;
 if(a>UINTPTR_MAX-cc||b>UINTPTR_MAX-rc||!(a+cc<=b||b+rc<=a))return false;
 memset(t,0,sizeof *t);t->capture=c;t->capture_capacity=cc;t->reply=r;t->reply_capacity=rc;t->frame_cap=cap;t->txn_ms=txn;t->uncertainty=uncertainty;t->last_now=now;t->state=D5P_START;t->initialized=true;return true;
}
bool d5p_allow_multiturn(d5p_turn*t){
 if(!t||!t->initialized||t->state!=D5P_START||t->id||t->has_grant||t->pending)return false;
 t->multiturn=true;return true;
}
static bool next_turn(d5p_turn*t,unsigned outer,const uint8_t*p,size_t n,uint32_t now){
 /* Authentication and local provenance are enforced before this callback,
  * by the held transport and the watch's qualified local owner. No radio
  * operations or session key/outer counter changes occur here. */
 if(!t->multiturn||t->pending||!t->has_grant||t->abort_requested||t->capture_bytes||t->reply_bytes||
    outer!=DATA||!p||!n||(uint32_t)(now-t->last_now)>0x7fffffffu)return false;
 dx_voice fresh={0};
 unsigned kind=dx_input(&fresh,p,n,NULL);
 if(kind!=DL_START||!fresh.id||fresh.id<=t->id)return false;
 /* No old audio/plan survives a completed turn. The outer grant id and
  * negotiated wire limit deliberately survive; inner DX seq is per-turn. */
 t->input=fresh;t->id=fresh.id;t->sent=0;t->tx=0;t->ended_at=0;t->last_now=now;
 t->plan_tx=0;t->plan_sent=0;t->plan_state=D5P_CAPTURE;t->state=D5P_CAPTURE;return true;
}
d5p_input d5p_input_record(d5p_turn*t,unsigned outer,const uint8_t*p,size_t n,uint32_t now){
 if(t&&t->initialized&&t->state==D5P_DONE){
  if(next_turn(t,outer,p,n,now))return D5P_INPUT_START;
  fail(t);return D5P_INPUT_BAD;
 }
 if(!tick(t,now)||!p||!n){fail(t);return D5P_INPUT_BAD;}
 dx_voice tmp=t->input;int16_t pcm[320]={0};unsigned kind=0;size_t samples=0;
 if(outer==DATA){kind=dx_input(&tmp,p,n,pcm);if(kind==DL_AUDIO)samples=80;}
 else if(outer==BATCH){samples=dx_batch_input(&tmp,p,n,pcm);if(samples)kind=DL_AUDIO;}
 if(!kind){wipe(pcm,sizeof pcm);fail(t);return D5P_INPUT_BAD;}
 if(kind==DL_START){
  if(t->state!=D5P_START||!tmp.id){wipe(pcm,sizeof pcm);fail(t);return D5P_INPUT_BAD;}
  t->id=tmp.id;t->state=D5P_CAPTURE;
 }else if(kind==DL_AUDIO){
  if(t->state!=D5P_CAPTURE||!samples||samples*2u>t->capture_capacity-t->capture_bytes){wipe(pcm,sizeof pcm);fail(t);return D5P_INPUT_BAD;}
  for(size_t i=0;i<samples;i++){uint16_t v=(uint16_t)pcm[i];t->capture[t->capture_bytes++]=(uint8_t)v;t->capture[t->capture_bytes++]=(uint8_t)(v>>8);}
 }else if(kind==DL_END){
  if(t->state!=D5P_CAPTURE||t->capture_bytes<3200u){wipe(pcm,sizeof pcm);fail(t);return D5P_INPUT_BAD;}
  t->state=D5P_WAIT;t->ended_at=now;
 }else if(kind==DL_CANCEL){
  clear_capture(t);clear_reply(t);wipe(&t->plan,sizeof t->plan);t->pending=false;t->state=D5P_CANCELLED;
 }else{wipe(pcm,sizeof pcm);fail(t);return D5P_INPUT_BAD;}
 wipe(pcm,sizeof pcm);t->input=tmp;return (d5p_input)kind;
}
const uint8_t*d5p_capture(const d5p_turn*t,size_t*n){if(n)*n=0;if(!t||!n||!t->initialized||t->state!=D5P_WAIT)return NULL;*n=t->capture_bytes;return t->capture;}
void d5p_discard_capture(d5p_turn*t){if(t&&t->initialized)clear_capture(t);}
bool d5p_set_reply(d5p_turn*t,const uint8_t*p,size_t n,uint32_t now){
 if(!tick(t,now)||t->state!=D5P_WAIT||t->reply_ready||t->abort_requested||!p||!n||(n&1u)||n>t->reply_capacity||((n+159u)/160u)>t->frame_cap)return false;
 memmove(t->reply,p,n);t->reply_bytes=n;t->reply_frames=(uint32_t)((n+159u)/160u);t->reply_ready=true;return true;
}
void d5p_request_cancel(d5p_turn*t){if(valid(t))t->abort_requested=true;}
static bool put(d5p_turn*t,d5p_record*r,uint32_t*tx,dex_kind k,const uint8_t*p,uint8_t n){
 if(*tx>UINT16_MAX)return false;
 size_t z=dexlink_pack(k,t->id,(uint16_t)*tx,p,n,r->data,sizeof r->data);
 if(!z)return false;
 (*tx)++;r->kind=DATA;r->bytes=(uint16_t)z;return true;
}
static bool status(d5p_turn*t,d5p_record*r,uint32_t*tx,unsigned mode){uint8_t p[2]={(uint8_t)mode,0};return put(t,r,tx,DL_STATUS,p,2);}
static bool frames(d5p_turn*t,d5p_record*r,uint32_t*sent,uint32_t*tx,unsigned n){
 if(n<1u||n>4u||*sent+n>t->reply_frames)return false;
 size_t off=n>1u?1u:0u;if(n>1u)r->data[0]=(uint8_t)n;
 for(unsigned i=0;i<n;i++){
  int16_t pcm[80]={0};uint8_t adpcm[44];size_t pos=(size_t)(*sent+i)*160u;
  for(unsigned j=0;j<80u&&pos+1u<t->reply_bytes;j++,pos+=2u)pcm[j]=(int16_t)((uint16_t)t->reply[pos]|((uint16_t)t->reply[pos+1u]<<8));
  if(*tx>UINT16_MAX){wipe(pcm,sizeof pcm);return false;}
  dexlink_encode(pcm,adpcm);wipe(pcm,sizeof pcm);
  if(n>1u)r->data[off++]=54;
  size_t z=dexlink_pack(DL_PLAYBACK,t->id,(uint16_t)*tx,adpcm,44,r->data+off,sizeof r->data-off);wipe(adpcm,sizeof adpcm);
  if(z!=54)return false;
  (*tx)++;off+=z;
 }
 *sent+=n;r->bytes=(uint16_t)off;r->kind=n>1u?BATCH:DATA;return true;
}
static unsigned capacity(unsigned limit){return limit>=249u?4u:limit>=194u?3u:limit>=139u?2u:limit>=92u?1u:0u;}
static bool fits(const d5p_turn*t,uint32_t now){
 /* Watch tightens cap when SPEAK commits; conservatively include five
  * control/write transactions and the declared uncertainty. */
 uint32_t elapsed=(uint32_t)(now-t->ended_at);
 uint32_t extra=t->uncertainty+5u*t->txn_ms;
 if(elapsed>=DEADLINE||extra>=DEADLINE-elapsed)return false;
 uint32_t remaining=DEADLINE-elapsed-extra-1u;
 unsigned windows=remaining/(12u*t->txn_ms),records=windows*8u;
 return records>1u&&t->reply_frames<=(records-1u)*capacity(t->wire_limit)&&t->reply_frames<=t->frame_cap;
}
const d5p_window*d5p_prepare(d5p_turn*t,uint64_t id,unsigned count,size_t budget,unsigned limit,uint32_t now){
 if(!tick(t,now))return NULL;
 if(t->pending){
  if(id==t->plan.id&&count==t->plan.count&&budget==t->plan.budget&&limit==t->plan.wire_limit)return &t->plan;
  fail(t);return NULL;
 }
 if((t->has_grant&&id<=t->last_grant)||!count||count>D5P_WINDOW_MAX||budget!=count*249u||!capacity(limit)||limit>249u||(t->wire_limit&&t->wire_limit!=limit)||
    (t->state!=D5P_WAIT&&t->state!=D5P_RECEIVE)||(t->state==D5P_WAIT&&count!=1u)){fail(t);return NULL;}
 wipe(&t->plan,sizeof t->plan);t->plan.id=id;t->plan.count=(uint8_t)count;t->plan.budget=(uint16_t)budget;t->wire_limit=limit;t->plan.wire_limit=(uint16_t)limit;
 t->plan_state=t->state;t->plan_sent=t->sent;t->plan_tx=t->tx;
 bool cancel=t->abort_requested||(t->state==D5P_WAIT&&t->reply_ready&&!fits(t,now));
 bool ok=true;
 if(cancel){
  /* A complete grant is always filled; CANCEL may only be final. */
  for(unsigned i=0;i+1u<count;i++)if(!(ok=status(t,&t->plan.record[i],&t->plan_tx,SPEAK)))break;
  if(ok)ok=put(t,&t->plan.record[count-1u],&t->plan_tx,DL_CANCEL,NULL,0);
  t->plan_state=D5P_CANCELLED;
 }else if(t->state==D5P_WAIT){
  ok=status(t,&t->plan.record[0],&t->plan_tx,t->reply_ready?SPEAK:THINK);
  if(t->reply_ready)t->plan_state=D5P_RECEIVE;
 }else{
  unsigned remaining=t->reply_frames-t->plan_sent;
  bool finish=remaining<=(count-1u)*capacity(limit);
  for(unsigned i=0;i<count&&ok;i++){
   d5p_record*r=&t->plan.record[i];
   if(finish&&i+1u==count){
    ok=t->plan_sent==t->reply_frames&&t->plan_sent>0&&status(t,r,&t->plan_tx,IDLE);
    if(ok)t->plan_state=D5P_DONE;
   }else if(t->plan_sent<t->reply_frames){
    unsigned n=t->reply_frames-t->plan_sent;if(n>capacity(limit))n=capacity(limit);
    ok=frames(t,r,&t->plan_sent,&t->plan_tx,n);
   }else ok=status(t,r,&t->plan_tx,SPEAK);
  }
 }
 size_t total=0;for(unsigned i=0;i<count&&ok;i++){
  if(!t->plan.record[i].bytes||t->plan.record[i].bytes>D5P_RECORD_MAX||(size_t)t->plan.record[i].bytes+28u>limit){ok=false;break;}
  total+=(size_t)t->plan.record[i].bytes+28u;
 }
 if(!ok||total>budget){fail(t);return NULL;}
 t->pending=true;return &t->plan;
}
bool d5p_commit(d5p_turn*t,uint64_t id,uint32_t now){
 if(!tick(t,now)||!t->pending||id!=t->plan.id){fail(t);return false;}
 t->tx=t->plan_tx;t->sent=t->plan_sent;t->state=t->plan_state;t->last_grant=id;t->has_grant=true;t->pending=false;wipe(&t->plan,sizeof t->plan);
 if(t->state==D5P_DONE||t->state==D5P_CANCELLED){clear_capture(t);clear_reply(t);wipe(&t->input,sizeof t->input);}
 return true;
}
const uint8_t*d5p_record_data(const d5p_window*w,unsigned index,uint8_t*kind,size_t*n){
 if(kind)*kind=0;
 if(n)*n=0;
 if(!w||!kind||!n||index>=w->count||index>=D5P_WINDOW_MAX)return NULL;
 const d5p_record*r=&w->record[index];if(!r->bytes||r->bytes>D5P_RECORD_MAX)return NULL;
 *kind=r->kind;*n=r->bytes;return r->data;
}
