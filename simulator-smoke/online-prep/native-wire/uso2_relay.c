#include "uso2_relay.h"
#include <string.h>
#define TTL_MS 2000ull
static bool endpoint_ok(const USO2Endpoint*a){if(!a||!a->port||(a->family!=4&&a->family!=6))return false;if(a->family==4)for(unsigned i=4;i<16;i++)if(a->address[i])return false;return true;}
static bool same(const USO2Endpoint*a,const USO2Endpoint*b){return a->family==b->family&&a->port==b->port&&!memcmp(a->address,b->address,16);}
static bool live(const USO2Member*m,uint64_t now){return m->live&&now>=m->seen_ms&&now-m->seen_ms<=TTL_MS;}
bool uso2_relay_init(USO2Relay*r,const uint8_t room[16],const uint8_t key[32]){if(!r)return false;memset(r,0,sizeof *r);if(!room||!key)return false;unsigned rv=0,kv=0;for(unsigned i=0;i<16;i++)rv|=room[i];for(unsigned i=0;i<32;i++)kv|=key[i];if(!rv||!kv)return false;memcpy(r->room,room,16);memcpy(r->key,key,32);return true;}
USO2Route uso2_relay_route(USO2Relay*r,const uint8_t*b,size_t n,const USO2Endpoint*addr,uint64_t now,USO2Endpoint*out){
 if(!r||!out||!endpoint_ok(addr)||now<r->last_clock)return USO2_REJECT;
 USO2Frame f;if(!uso2_decode(b,n,r->key,r->room,&f))return USO2_REJECT;
 USO2Member*m=&r->member[f.slot],*peer=&r->member[1-f.slot];bool occupied=live(m,now);
 if(!uso2_newer(f.seq,m->last_seq,m->seq_seen))return USO2_REJECT;
 if(occupied&&(!same(addr,&m->endpoint)||m->skin!=f.skin||memcmp(m->name,f.name,32)))return USO2_REJECT;
 if(live(peer,now)&&same(addr,&peer->endpoint))return USO2_REJECT;
 if(!occupied&&f.kind!=USO2_JOIN)return USO2_REJECT;
 r->last_clock=now;m->last_seq=f.seq;m->seq_seen=true;m->seen_ms=now;
 if(f.kind==USO2_BYE)m->live=false;
 else{m->live=true;m->endpoint=*addr;m->skin=f.skin;memcpy(m->name,f.name,32);}
 if(live(peer,now)){*out=peer->endpoint;return USO2_FORWARD;}
 return USO2_ACCEPT_LOCAL;
}
