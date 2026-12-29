#include "voice.h"
#include <string.h>
unsigned dx_capacity(size_t mtu_value) {
    return mtu_value>=249?4:mtu_value>=194?3:mtu_value>=139?2:mtu_value>=92?1:0;
}
bool dx_batch_valid(const uint8_t *b,size_t n,unsigned kind) {
    if(!b||n<111||b[0]<2||b[0]>4||n!=1u+55u*b[0]||
       (kind!=DL_AUDIO&&kind!=DL_PLAYBACK))return false;
    uint16_t session=0,first=0;
    for(unsigned i=0;i<b[0];i++){
        const uint8_t *p=b+1+55*i,*audio;
        uint8_t len;uint16_t id,seq;dex_kind k;
        if(p[0]!=54||!dexlink_unpack(p+1,54,&k,&id,&seq,&audio,&len)||
           (unsigned)k!=kind||len!=44||audio[2]>88||audio[3])return false;
        if(!i){session=id;first=seq;}
        if(id!=session||seq!=(uint16_t)(first+i))return false;
    }
    return true;
}
// Commit neither voice state nor decoded samples until the last frame passes.
size_t dx_batch_input(dx_voice *v,const uint8_t *b,size_t n,int16_t *out){
    if(!v||!out||!dx_batch_valid(b,n,DL_AUDIO))return 0;
    dx_voice tmp=*v;int16_t pcm[320];
    for(unsigned i=0;i<b[0];i++)
        if(dx_input(&tmp,b+2+55*i,54,pcm+80*i)!=DL_AUDIO)return 0;
    *v=tmp;memcpy(out,pcm,b[0]*160u);return b[0]*80u;
}
// Pull from already rendered PCM16LE only on write credit. No coalescing timer.
size_t dx_play_record(dx_voice *v,const uint8_t *pcm,size_t bytes,size_t limit,
                      uint8_t *out,size_t *consumed){
    unsigned cap=dx_capacity(limit);
    if(!v||!pcm||!bytes||bytes>3840000||(bytes&1)||!cap||!out||!consumed)return 0;
    unsigned count=(unsigned)((bytes+159)/160);
    if(count>cap)count=cap;
    dx_voice tmp=*v;size_t used=0,off=0;
    if(count>1)out[off++]=(uint8_t)count;
    for(unsigned i=0;i<count;i++){
        int16_t samples[80]={0};
        for(unsigned j=0;j<80&&used<bytes;j++,used+=2)
            samples[j]=(int16_t)(pcm[used]|((unsigned)pcm[used+1]<<8));
        if(count>1)out[off++]=54;
        if(dx_reply(&tmp,DL_PLAYBACK,samples,out+off)!=54)return 0;
        off+=54;
    }
    if(off+28>limit||(count>1&&!dx_batch_valid(out,off,DL_PLAYBACK)))return 0;
    *consumed=used;*v=tmp;return off;
}
