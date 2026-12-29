#include "voice.h"
bool dx_valid(const uint8_t *b,size_t n) {
    dex_kind k; uint16_t id,s; const uint8_t *p; uint8_t len;
    return dexlink_unpack(b,n,&k,&id,&s,&p,&len);
}
/* One watch-initiated turn per gate. Zero always means revoke. */
unsigned dx_input(dx_voice *v,const uint8_t *b,size_t n,int16_t *pcm){
    dex_kind k; uint16_t id,s; const uint8_t *p; uint8_t len;
    if(!v||!dexlink_unpack(b,n,&k,&id,&s,&p,&len)||s!=v->next) return 0;
    if(!v->phase && k==DL_START && !s){v->id=id;v->phase=1;}
    else if(!v->phase||id!=v->id) return 0;
    else if(k==DL_CANCEL){v->phase=4;}
    else if(v->phase!=1) return 0;
    else if(k==DL_AUDIO){
        if(!pcm||s>6000||!dexlink_decode(p,len,pcm)) return 0;
    } else if(k==DL_END&&s>=21) v->phase=2;
    else return 0;
    v->next++; return k;
}
size_t dx_reply(dx_voice *v,unsigned mode,const int16_t *pcm,uint8_t *out){
    uint8_t payload[44]={0}; dex_kind k=DL_STATUS;
    if(!v||!out||v->tx>=24002) return 0;
    if(mode==4&&v->phase==2&&!pcm){v->phase=3;payload[0]=4;}
    else if(mode==6&&v->phase==3&&pcm&&v->tx<=24000){
        k=DL_PLAYBACK; dexlink_encode(pcm,payload);
    } else if(mode==1&&v->phase==3&&!pcm&&v->tx>1){v->phase=4;payload[0]=1;}
    else return 0;
    return dexlink_pack(k,v->id,v->tx++,payload,k==DL_STATUS?2:44,out,64);
}
/* v211_visual_qr binary text as decoded by a private QR reader. */
bool dx_visual(const uint8_t *p,size_t n,uint8_t *out){
    if(!out)return false;
    for(unsigned i=0;i<32;i++)out[i]=0;
    if(!p||n!=69||p[0]!='D'||p[1]!='E'||p[2]!='X'||p[3]!='3'||p[4]!=':')return false;
    unsigned any=0;
    for(unsigned i=5;i<69;i++){
        if(!((p[i]>='0'&&p[i]<='9')||(p[i]>='A'&&p[i]<='F')))return false;
        any|=p[i]!='0';
    }
    if(!any)return false;
    for(unsigned i=0;i<64;i++){
        unsigned x=p[5+i];
        out[i/2]=(uint8_t)((out[i/2]<<4)|(x<='9'?x-'0':x-'A'+10));
    }
    return true;
}
