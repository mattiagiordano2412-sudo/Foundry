#include "update_status.h"
int usm_update_badge_progress(USMUpdateBadge*b,uint64_t received,uint64_t total){
 if(!b||b->state!=USM_UPDATE_DOWNLOADING||!total||received>total||received<b->received||(b->total&&b->total!=total))return 0;
 b->received=received;b->total=total;return 1;
}
float usm_update_badge_green(const USMUpdateBadge*b){
 if(!b)return 0;
 if(b->state==USM_UPDATE_CURRENT)return 1;
 if(b->state==USM_UPDATE_STAGED)return 0.98f;
 if(b->state==USM_UPDATE_DOWNLOADING&&b->total){float g=(float)((double)b->received/b->total);return g<0.98f?g:0.98f;}
 return 0;
}
