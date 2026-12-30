#include "core_aggregate.h"
#include <string.h>
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
bool core_record_decode(const uint8_t*p,size_t n,uint32_t version,const uint8_t build[32],DispatchSet*legacy,MathSet*math){
 if(legacy)memset(legacy,0,sizeof *legacy);
 if(math)memset(math,0,sizeof *math);
 if(!p||!legacy||!math||!build||!version||n<8||n>CORE_ID11_MAX)return false;
 if(!memcmp(p,"USMWASM1",8))return dispatch_record_decode(p,n,version,build,legacy);
 /* magic 8, schema LE32 2, repeated signed outer version, build SHA256, count LE32 */
 if(n<52||memcmp(p,"USMCORE2",8)||rd(p+8)!=2||rd(p+12)!=version||memcmp(p+16,build,32))return false;
 uint32_t count=rd(p+48);if(!count||count>2)return false;
 size_t at=52;uint32_t prior=0;
 for(unsigned i=0;i<count;i++){
  if(at>n||n-at<8)goto fail;
  uint32_t id=rd(p+at),size=rd(p+at+4);at+=8;
  if(id<=prior||!size||size>n-at)goto fail;
  if(id==CORE_SECTION_LEGACY){if(!dispatch_record_decode(p+at,size,version,build,legacy))goto fail;}
  else if(id==CORE_SECTION_MATH){
#if defined(USM_CORE_MATH_ENABLE) && !USM_CORE_MATH_ENABLE
   /* A build without math contracts rejects the complete aggregate instead
    * of referring to an unavailable private descriptor or applying only part. */
   goto fail;
#else
   if(!math_record_decode(p+at,size,version,build,math))goto fail;
#endif
  }
  else goto fail;
  prior=id;at+=size;
 }
 if(at!=n)goto fail;
 return true;
fail:memset(legacy,0,sizeof *legacy);memset(math,0,sizeof *math);return false;
}
