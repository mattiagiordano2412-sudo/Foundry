#include "duo_config.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 DuoInvite inv={{192,168,0,9},26422,{1,2},{3,4}};
 char code[DUO_INVITE_TEXT];assert(duo_invite_encode(&inv,code));
 unsigned role;uint64_t tok=duo_config_request(0),p=0;assert(tok&&duo_config_pending(&p,&role)&&tok==p&&role==0);
 assert(!duo_config_request(1));assert(!duo_config_commit(tok,1,"Luna",code));
 assert(!duo_config_commit(tok,0,"../../bad",code));assert(!duo_config_commit(tok,0,"Luna","bad code"));
 assert(duo_config_commit(tok,0,"Luna",code));assert(duo_config_state(&role)==DUO_CONFIG_READY);
 DuoConfig got;assert(!duo_config_take(1,&got));assert(duo_config_take(0,&got)&&!strcmp(got.name,"Luna")&&!memcmp(got.invite.key,inv.key,32));
 assert(!duo_config_take(0,&got)&&!duo_config_cancel(tok)&&!duo_config_request(0));duo_config_clear();
 uint64_t second=duo_config_request(1);assert(second>tok);assert(!duo_config_commit(tok,1,"Sole",code));assert(duo_config_cancel(second));
 assert(duo_config_state(NULL)==DUO_CONFIG_IDLE);puts("Duo native room UI handoff: validated name/invitation, exact generation/role, one consumption, cancellation and reset passed");
}
