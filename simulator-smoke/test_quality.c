#include "quality_profile.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
static int checks;
#define CHECK(a) do{assert(a);checks++;}while(0)
int main(void){
 static const double sizes[][3]={{852,393.33333333,3},{844,390,3},{736,414,3},{667,375,2},{568,320,2},{1024,768,2},{1366,1024,2},{812,375,3}};
 for(unsigned i=0;i<sizeof sizes/sizeof sizes[0];i++){
  USMQualitySize last={0};
  for(int q=0;q<3;q++){
   USMQualitySize s;double w=sizes[i][0],h=sizes[i][1],d=sizes[i][2];
   CHECK(usm_quality_config(w,h,d,q,&s));
   CHECK(s.w>=160&&s.h>=90&&s.w<=1920&&s.h<=1080&&!(s.w%2)&&!(s.h%2));
   CHECK((uint64_t)s.w*s.h<=usm_quality_pixels(q));
   CHECK(s.w<=w*d+1e-6&&s.h<=h*d+1e-6);
   CHECK(fabs((double)s.w/s.h-w/h)<2.01/s.h);
   CHECK(s.w>=last.w&&s.h>=last.h);
   last=s;
   if(i==0)printf("recording aspect, profile %d: %dx%d, %d pixels, upscale %.3fx, 8-byte scene %.2f MiB\n",q,s.w,s.h,s.w*s.h,2556./s.w,(double)s.w*s.h*8/(1024*1024));
  }
 }
 USMQualitySize s;
 CHECK(!usm_quality_config(NAN,300,3,1,&s));
 CHECK(!usm_quality_config(400,INFINITY,3,1,&s));
 CHECK(!usm_quality_config(100,300,3,1,&s));
 CHECK(!usm_quality_config(400,80,3,1,&s));
 CHECK(!usm_quality_config(400,300,0,1,&s));
 CHECK(!usm_quality_config(400,300,3,1,NULL));
 CHECK(usm_quality_pixels(-1)==1100000u&&USM_QUALITY_DEFAULT==1);
 for(int i=0;i<=4;i++){
  int x=usm_fps_pref_load(i),y=usm_fps_pref_save(x);
  CHECK(y==(i==2?1:i));
  CHECK(usm_fps_mode_native(x)==(i==4));
  CHECK(usm_fps_mode_interp(x)==(i==3));
  CHECK(usm_fps_mode_cap(x)==(i==0?20:i<=2?30:60));
 }
 CHECK(usm_fps_pref_load(999)==1&&usm_fps_pref_save(999)==1);
 for(int mask=0;mask<8;mask++)for(unsigned ready=0;ready<4;ready++){
  bool m=mask&1,w=mask&2,p=mask&4;
  CHECK(usm_interp_can_present(m,w,p,33333,ready)==(mask==7&&ready>=2));
  CHECK(!usm_interp_can_present(m,w,p,60000,ready));
  CHECK(!usm_interp_can_present(m,w,p,6000,ready));
 }
 printf("R8 quality, legacy preference migration and frame interpolation guard: %d checks passed\n",checks);
 return 0;
}
