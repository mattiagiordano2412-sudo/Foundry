#include "crowd_policy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 assert(usm_crowd_pool_limit(1,1,0)==12);
 assert(usm_crowd_pool_limit(0,1,0)==10);
 assert(usm_crowd_pool_limit(1,0,0)==10);
 assert(usm_crowd_pool_limit(1,1,1)==10);
 assert(usm_crowd_good_window(30,29.9,34,41));
 assert(!usm_crowd_good_window(60,30,34,41));
 assert(!usm_crowd_good_window(30,27,40,50));
 assert(!usm_crowd_good_window(30,30,44,44));
 assert(!usm_crowd_good_window(30,30,34,55));
 assert(usm_crowd_good_window(60,59,18,22));
 unsigned n=0;for(int i=0;i<8;i++){assert(n==(unsigned)i);n=usm_crowd_window_count(n,1);}
 assert(n==8&&usm_crowd_window_count(n,1)==8&&usm_crowd_window_count(n,0)==0);
 assert(usm_crowd_fresh(100,50)&&!usm_crowd_fresh(5000,1000)&&!usm_crowd_fresh(1,0));
 for(unsigned i=0;i<=10000;i++){float d=i*.0001f;float v=usm_crowd_scalar(d,1,12,0);assert(v*12.f<=d*10.f+1e-5f);assert(usm_crowd_scalar(d,1,12,1)<=d);assert(usm_crowd_scalar(d,1,10,0)==d);}
 puts("Crowd opt-in, pressure hysteresis, 10/12 safe cap: 30,003 scalar checks PASS");
}
