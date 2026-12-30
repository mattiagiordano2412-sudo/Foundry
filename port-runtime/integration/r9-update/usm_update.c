#include "usm_update.h"
#include "allowlist.h"
#include "dispatch_build_id.h"
#include <string.h>
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static bool dds_ok(const uint8_t*p,size_t n,uint32_t hash){
 if(n<128||memcmp(p,"DDS ",4)||rd(p+4)!=124||rd(p+76)!=32)return false;
 uint32_t h=rd(p+12),w=rd(p+16),m=rd(p+28);bool found=false;
 for(size_t i=0;i<sizeof usm_update_hashes/sizeof usm_update_hashes[0];i++){
  if(usm_update_hashes[i].hash==hash&&usm_update_hashes[i].w==w&&usm_update_hashes[i].h==h){found=true;break;}
 }
 if(!found||w==0||h==0||w>4096||h>4096||m>1||rd(p+80)!=0x41||rd(p+84)||rd(p+88)!=32||rd(p+92)!=0x00ff0000||rd(p+96)!=0x0000ff00||rd(p+100)!=0x000000ff||rd(p+104)!=0xff000000||rd(p+112))return false;
 return n==128+(uint64_t)w*h*4;
}
bool usm_update_parse(const uint8_t*p,size_t n,uint32_t min,USMUpdateVerify verify,void*ctx,USMUpdateView*out){
 if(out)memset(out,0,sizeof *out);
 if(!p||!out||!verify||n<20+USM_UPDATE_SIG_BYTES||n>USM_UPDATE_MAX_BYTES||memcmp(p,"USMDATA2",8))return false;
 uint32_t abi=rd(p+8),version=rd(p+12),count=rd(p+16);
 if(abi!=USM_UPDATE_ABI||version<=min||!count||count>USM_UPDATE_MAX_FILES)return false;
 const size_t end=n-USM_UPDATE_SIG_BYTES;
 if(!verify(p,end,p+end,USM_UPDATE_SIG_BYTES,ctx))return false;
 out->version=version;out->count=count;size_t at=20;uint32_t prior=0;uint32_t textures=0;
 for(unsigned i=0;i<count;i++){
  if(at>end||end-at<8)goto fail;
  uint32_t hash=rd(p+at),size=rd(p+at+4);at+=8;
  if(size>end-at || hash<=prior)goto fail;
  if(hash==USM_PATCH_CONTENT_ID){
   if(!usm_content_parse(p+at,size,&out->content))goto fail;
  }else if(hash==USM_PATCH_MODULE_ID){
   if(!usm_module_text_valid(p+at,size))goto fail;
   out->module=(USMPatchModule){p+at,size};
  }else if(hash==USM_PATCH_SHADER_ID){
   if(!usm_shader_record_decode(p+at,size,&out->shader))goto fail;
  }else if(hash==USM_PATCH_WASM_ID){
   const uint8_t*build=usm_dispatch_build_id();if(!build||!core_record_decode(p+at,size,version,build,&out->guest_dispatch,&out->guest_math))goto fail;
   out->core_present=true;
  }else if(hash==USM_PATCH_LAYOUT_ID){
   if(!usm_layout_profile_decode(p+at,size,&out->layout))goto fail;
   out->layout_present=true;
  }else if(hash<=USM_PATCH_MAX){
   if(size!=4)goto fail;
   int32_t x=(int32_t)rd(p+at);
   switch(hash){
    case USM_PATCH_CAMERA_GAIN:if(x<50||x>150)goto fail;break;
    case USM_PATCH_CAMERA_X:case USM_PATCH_CAMERA_Y:if(x<0||x>1)goto fail;break;
    case USM_PATCH_TOUCH_OPACITY:if(x<35||x>100)goto fail;break;
    case USM_PATCH_COLOR_GRADE:if(x<0||x>3)goto fail;break;
    case USM_PATCH_TOUCH_POLICY:if(x<0||x>1)goto fail;break;
    case USM_PATCH_CAMERA_FRAMING:if(x<100||x>112)goto fail;break;
    default:goto fail;
   }
   out->settings.mask|=1u<<hash;out->settings.value[hash]=x;
  }else{
   if(!dds_ok(p+at,size,hash))goto fail;
   out->item[textures++]=(USMUpdateItem){hash,p+at,size};
  }
  prior=hash;at+=size;
 }
 if(at!=end)goto fail;
 out->count=textures;return true;
fail: memset(out,0,sizeof *out);return false;
}
