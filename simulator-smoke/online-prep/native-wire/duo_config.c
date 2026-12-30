#include "duo_config.h"
#include "uso2_wire.h"
#include <pthread.h>
#include <string.h>
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static DuoConfig config;
static uint64_t counter;
static DuoConfigState state;
static void scrub(void){
 volatile unsigned char*p=(volatile unsigned char*)&config;
 for(size_t i=0;i<sizeof config;i++)p[i]=0;
 state=DUO_CONFIG_IDLE;
}
uint64_t duo_config_request(unsigned role){
 if(role>1)return 0;
 pthread_mutex_lock(&lock);
 // No new room can replace an active match or a pending UI without explicit cancellation.
 uint64_t t=0;
 if(state==DUO_CONFIG_IDLE&&counter<UINT64_MAX){scrub();config.role=role;t=config.token=++counter;state=DUO_CONFIG_REQUESTED;}
 pthread_mutex_unlock(&lock);return t;
}
bool duo_config_pending(uint64_t*token,unsigned*role){
 if(!token||!role)return false;
 pthread_mutex_lock(&lock);bool ok=state==DUO_CONFIG_REQUESTED;
 if(ok){*token=config.token;*role=config.role;}pthread_mutex_unlock(&lock);return ok;
}
bool duo_config_commit(uint64_t token,unsigned role,const char*name,const char*invite){
 if(!token||role>1||!name||!invite)return false;
 DuoConfig v={.token=token,.role=role};size_t n=strnlen(name,32);
 if(n<1||n>20)return false;
 memcpy(v.name,name,n);if(!uso2_name_valid(v.name)||!duo_invite_decode(invite,&v.invite))return false;
 pthread_mutex_lock(&lock);bool ok=state==DUO_CONFIG_REQUESTED&&config.token==token&&config.role==role;
 if(ok){config=v;state=DUO_CONFIG_READY;}pthread_mutex_unlock(&lock);
 volatile unsigned char*p=(volatile unsigned char*)&v;for(size_t i=0;i<sizeof v;i++)p[i]=0;return ok;
}
bool duo_config_take(unsigned role,DuoConfig*out){
 if(!out||role>1)return false;
 pthread_mutex_lock(&lock);bool ok=state==DUO_CONFIG_READY&&config.role==role;
 if(ok){*out=config;uint64_t t=config.token;scrub();config.role=role;config.token=t;state=DUO_CONFIG_ACTIVE;}
 pthread_mutex_unlock(&lock);return ok;
}
bool duo_config_cancel(uint64_t token){
 pthread_mutex_lock(&lock);bool ok=token&&config.token==token&&(state==DUO_CONFIG_REQUESTED||state==DUO_CONFIG_READY);
 if(ok)scrub();
 pthread_mutex_unlock(&lock);return ok;
}
void duo_config_clear(void){pthread_mutex_lock(&lock);scrub();pthread_mutex_unlock(&lock);}
DuoConfigState duo_config_state(unsigned*role){pthread_mutex_lock(&lock);DuoConfigState s=state;if(role)*role=config.role;pthread_mutex_unlock(&lock);return s;}
