#include "wardrobe_contract.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    const uint64_t t=1000000000ull;
    USMWardrobeSnapshot s={.session=1,.profile=2,.menu_epoch=3,.observation=4,.observed_ns=t,.original_menu_active=true,.original_menu_stable=true,.rows_verified=true,.active_known=true,.active_row=11,.count=4,.rows={{11,USM_WARDROBE_UNLOCKED},{12,USM_WARDROBE_LOCKED},{13,USM_WARDROBE_UNKNOWN},{14,USM_WARDROBE_UNLOCKED}}};
    USMWardrobeIntent q={0};
    assert(!usm_wardrobe_intent(&s,11,t,&q)&&q.row==0);
    assert(!usm_wardrobe_intent(&s,12,t,&q));assert(!usm_wardrobe_intent(&s,13,t,&q));assert(!usm_wardrobe_intent(&s,99,t,&q));
    assert(!usm_wardrobe_intent(&s,14,t+USM_WARDROBE_OBSERVATION_TTL_NS,&q));
    assert(usm_wardrobe_intent(&s,14,t,&q)&&q.row==14);
    assert(usm_wardrobe_revalidate(&q,&s,t));
    USMWardrobeSnapshot n=s;n.menu_epoch++;assert(!usm_wardrobe_revalidate(&q,&n,t));
    n=s;n.profile++;assert(!usm_wardrobe_revalidate(&q,&n,t));
    n=s;n.rows[3].availability=USM_WARDROBE_LOCKED;assert(!usm_wardrobe_revalidate(&q,&n,t));
    n=s;n.original_menu_stable=false;assert(!usm_wardrobe_revalidate(&q,&n,t));
    n=s;n.rows[3].row=11;assert(!usm_wardrobe_revalidate(&q,&n,t));
    n=s;n.active_known=false;assert(!usm_wardrobe_revalidate(&q,&n,t));
    USMWardrobeDispatch d={0},again={0};
    n=s;n.rows[3].availability=USM_WARDROBE_LOCKED;
    assert(!usm_wardrobe_take(&q,&n,t,&d)&&q.row==0);
    assert(!usm_wardrobe_take(&q,&s,t,&d)); /* stale intent consumed */
    assert(usm_wardrobe_intent(&s,14,t,&q));
    n=s;n.observation++;n.observed_ns++; /* new observation immediately before dispatch */
    assert(usm_wardrobe_take(&q,&n,t+1,&d)&&q.row==0&&d.observation==n.observation);
    assert(!usm_wardrobe_take(&q,&n,t+1,&again));
    assert(usm_wardrobe_ack(&d,&s,t+1,false)==USM_WARDROBE_REJECTED);
    assert(usm_wardrobe_ack(&d,&s,t+1,true)==USM_WARDROBE_PENDING);
    n.active_row=14;assert(usm_wardrobe_ack(&d,&n,t+1,true)==USM_WARDROBE_PENDING); /* unchanged sequence */
    n.observation++;n.observed_ns++;n.original_menu_active=false;n.original_menu_stable=false;n.rows_verified=false;n.count=0;
    assert(usm_wardrobe_ack(&d,&n,t+2,true)==USM_WARDROBE_APPLIED);
    n.profile++;assert(usm_wardrobe_ack(&d,&n,t+2,true)==USM_WARDROBE_UNVERIFIED);
    n.profile--;n.active_known=false;assert(usm_wardrobe_ack(&d,&n,t+2,true)==USM_WARDROBE_PENDING);
    assert(usm_wardrobe_ack(&d,&n,t+1+USM_WARDROBE_ACK_TTL_NS,true)==USM_WARDROBE_UNVERIFIED);
    puts("Wardrobe adapter synthetic gate: locked/unknown/stale, menu/profile transition, changed unlock, duplicate row, one-shot consumption, unconfirmed dispatch, fresh actual applied observation, and timeout PASS");
}
