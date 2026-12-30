#include "three_ui_state.h"
#include <assert.h>
#include <stdio.h>
static USM3UISnapshot make(uint64_t now){USM3UISnapshot s={.runtime_bridge_verified=true,.authenticated_host_state=true,.session_id=9,.observed_ns=now,.host_seq=0xfffffffeu,.local_slot=0,.phase=USM3_UI_FORMING,.member_mask=1,.connected_mask=1,.ready_mask=1};strcpy(s.name[0],"Host");return s;}
int main(void){
 uint64_t now=1000000000;USM3UITracker t={0};USM3UISnapshot s=make(now);USM3UIViewState v;
 v=usm3_ui_view(&t,now);assert(!v.visible&&!v.can_start&&!v.event_visible);
 s.runtime_bridge_verified=false;assert(!usm3_ui_accept(&t,&s,now));s.runtime_bridge_verified=true;s.authenticated_host_state=false;assert(!usm3_ui_accept(&t,&s,now));s.authenticated_host_state=true;
 assert(usm3_ui_accept(&t,&s,now));v=usm3_ui_view(&t,now);assert(v.visible&&v.can_ready&&!v.can_start&&v.connected_count==1);
 s.member_mask=7;s.connected_mask=7;s.ready_mask=3;s.host_seq++;s.observed_ns++;assert(usm3_ui_accept(&t,&s,now+1));v=usm3_ui_view(&t,now+1);assert(v.connected_count==3&&v.ready_count==2&&!v.can_start);
 s.ready_mask=7;s.host_seq++;s.observed_ns++;assert(usm3_ui_accept(&t,&s,now+2));v=usm3_ui_view(&t,now+2);assert(v.can_start&&v.ready_count==3); /* sequence wrap accepted */
 assert(!usm3_ui_accept(&t,&s,now+2));s.host_seq=0xffffffffu;assert(!usm3_ui_accept(&t,&s,now+2));s.host_seq=0;
 USM3UISnapshot bad=s;bad.host_seq++;bad.session_id++;assert(!usm3_ui_accept(&t,&bad,now+2));bad=s;bad.host_seq++;bad.connected_mask=3;assert(!usm3_ui_accept(&t,&bad,now+2));
 USM3UITracker guest={0};USM3UISnapshot g=s;g.local_slot=2;assert(usm3_ui_accept(&guest,&g,now+2));assert(!usm3_ui_view(&guest,now+2).can_start); /* guests cannot start */
 s.phase=USM3_UI_ACTIVE;s.host_seq++;s.observed_ns++;s.event=(USM3UIEvent){.event_id=1,.generation=1,.type=USM3_UI_RACE,.status=USM3_UI_EVENT_ACTIVE,.member_mask=7,.checkpoint_count=5,.progress={1,2,3}};
 assert(usm3_ui_accept(&t,&s,now+3));v=usm3_ui_view(&t,now+3);assert(!v.can_start&&!v.can_ready&&!v.event_visible); /* no original bridge proof */
 s.original_event_verified=true;s.host_seq++;s.observed_ns++;assert(usm3_ui_accept(&t,&s,now+4));v=usm3_ui_view(&t,now+4);assert(v.event_visible&&v.state.event.progress[2]==3);
 bad=s;bad.host_seq++;bad.event.progress[0]=0;assert(!usm3_ui_accept(&t,&bad,now+4));bad=s;bad.host_seq++;bad.event.rank[0]=1;assert(!usm3_ui_accept(&t,&bad,now+4));
 s.host_seq++;s.observed_ns++;s.event.progress[2]=5;s.event.rank[2]=1;assert(usm3_ui_accept(&t,&s,now+5));
 bad=s;bad.host_seq++;bad.event.rank[1]=1;bad.event.progress[1]=5;assert(!usm3_ui_accept(&t,&bad,now+5));
 s.host_seq++;s.observed_ns++;s.event.progress[0]=5;s.event.rank[0]=2;s.event.disconnected_mask=2;s.connected_mask=5;s.ready_mask=5;s.event.status=USM3_UI_EVENT_COMPLETE;
 assert(usm3_ui_accept(&t,&s,now+6));v=usm3_ui_view(&t,now+6);assert(v.event_visible&&v.state.event.rank[2]==1&&v.state.event.rank[0]==2&&!v.state.event.rank[1]);
 bad=s;bad.host_seq++;bad.event.status=USM3_UI_EVENT_ACTIVE;assert(!usm3_ui_accept(&t,&bad,now+6));
 v=usm3_ui_view(&t,now+6+USM3_UI_TTL_NS);assert(v.visible&&!v.fresh&&!v.can_start&&!v.event_visible&&v.can_leave);
 usm3_ui_reset(&t);assert(!usm3_ui_view(&t,now).visible);
 s=make(now);s.member_mask=s.connected_mask=s.ready_mask=7;s.phase=USM3_UI_ACTIVE;
 s.event=(USM3UIEvent){.event_id=2,.generation=1,.type=USM3_UI_CRIME,.status=USM3_UI_EVENT_COMPLETE,.member_mask=7,.checkpoint_count=1,.progress={1,0,1}};
 assert(usm3_ui_accept(&t,&s,now));assert(!usm3_ui_view(&t,now).event_visible); /* no verified guest completion */
 s.host_seq++;s.observed_ns++;s.original_event_verified=true;assert(usm3_ui_accept(&t,&s,now+1));assert(usm3_ui_view(&t,now+1).event_visible);
 bad=s;bad.host_seq++;bad.event.rank[0]=1;assert(!usm3_ui_accept(&t,&bad,now+1));
 s.host_seq++;s.observed_ns++;s.original_event_verified=false;assert(usm3_ui_accept(&t,&s,now+2));assert(!usm3_ui_view(&t,now+2).event_visible);
 puts("Three-player UI projection PASS: no bridge/no authority, host-only start after 3 ready, sequence wrap/replay, session mismatch, invalid masks, no synthetic event display, authentic race/crime presentation, rank validation/disconnect, proof revoked, stale hide and reset");
}
