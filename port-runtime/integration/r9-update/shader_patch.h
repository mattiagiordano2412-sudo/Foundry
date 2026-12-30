#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#define USM_PATCH_SHADER_ID 12u
#define USM_SHADER_ABI 1u
#define USM_SHADER_MAX_SOURCE 4096u
#define USM_SHADER_MAX_RECORD (16u+2u*(8u+USM_SHADER_MAX_SOURCE))
typedef struct {const uint8_t*body;size_t length;} USMShaderSource;
typedef struct {USMShaderSource post,framegen;} USMShaderView;
static inline uint32_t usm_shader_rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static inline bool usm_shader_eq(const uint8_t*p,size_t n,const char*s){return strlen(s)==n&&!memcmp(p,s,n);}
static inline bool usm_shader_alpha(uint8_t c){return (c>='a'&&c<='z')||(c>='A'&&c<='Z')||c=='_';}
static inline bool usm_shader_digit(uint8_t c){return c>='0'&&c<='9';}
static inline bool usm_shader_ident(uint8_t c){return usm_shader_alpha(c)||usm_shader_digit(c);}
static inline bool usm_shader_space(uint8_t c){return c==' '||c=='\t'||c=='\r'||c=='\n';}
static inline bool usm_shader_oneof(const uint8_t*p,size_t n,const char*const*s,size_t ns){for(size_t i=0;i<ns;i++)if(usm_shader_eq(p,n,s[i]))return true;return false;}
/* A deliberately restricted GLSL ES fragment main BODY (not arbitrary GLSL).
 * Fixed signed shell creates uniforms and main wrapper. No macros, custom
 * functions/recursion/loops, arrays, extra textures, extensions, image/atomic
 * operations, discard, barriers, or unbounded resource access. */
static inline bool usm_shader_body_valid(const uint8_t*p,size_t n,unsigned role){
 if(!p||!n||n>USM_SHADER_MAX_SOURCE||(role!=1&&role!=2))return false;
 static const char*const common[]={"float","int","bool","vec2","vec3","vec4","ivec2","ivec3","ivec4","true","false","if","else","highp","mediump","lowp","const","v_uv","fragColor","u_inv_res","u_fxaa_level","u_sharpen_mode","u_color_grade"};
 static const char*const calls[]={"float","int","bool","vec2","vec3","vec4","ivec2","ivec3","ivec4","abs","min","max","clamp","mix","step","smoothstep","dot","length","distance","normalize","sqrt","inversesqrt","floor","ceil","fract","sign","pow","exp","exp2","log","log2","sin","cos","tan","atan","mod","texture"};
 unsigned tokens=0,samples=0,math=0,braces=0,paren=0,conds=0;bool write=false;
 for(size_t i=0;i<n;){
  uint8_t c=p[i];if(usm_shader_space(c)){i++;continue;}if(++tokens>768)return false;
  if(usm_shader_alpha(c)){
   size_t a=i++;while(i<n&&usm_shader_ident(p[i]))i++;size_t k=i-a;if(k>40)return false;
   size_t j=i;while(j<n&&usm_shader_space(p[j]))j++;
   bool call=j<n&&p[j]=='(';
   bool builtin=usm_shader_oneof(p+a,k,calls,sizeof calls/sizeof calls[0]);
   bool ordinary=usm_shader_oneof(p+a,k,common,sizeof common/sizeof common[0]);
   bool tex=role==1?usm_shader_eq(p+a,k,"u_tex"):(usm_shader_eq(p+a,k,"u_tex_cur")||usm_shader_eq(p+a,k,"u_tex_prev")||usm_shader_eq(p+a,k,"u_blend"));
   bool swizzle=k<=4;for(size_t l=a;l<i&&swizzle;l++)swizzle=strchr("rgbaxyzwstpq",p[l])!=NULL;
   bool local=k>=3&&p[a]=='p'&&p[a+1]=='_';
   bool isif=usm_shader_eq(p+a,k,"if");if(isif&&++conds>12)return false;
   if(call&&!builtin&&!isif)return false;
   if(!ordinary&&!builtin&&!tex&&!swizzle&&!local)return false;
   if(builtin&&call){if(++math>128)return false;if(usm_shader_eq(p+a,k,"texture")&&++samples>16)return false;}
   if(usm_shader_eq(p+a,k,"fragColor")&&j<n&&p[j]=='=')write=true;
   continue;
  }
  if(usm_shader_digit(c)||(c=='.'&&i+1<n&&usm_shader_digit(p[i+1]))){
   size_t a=i;bool dot=false,ex=false;
   while(i<n){c=p[i];if(usm_shader_digit(c)){i++;continue;}if(c=='.'&&!dot&&!ex){dot=true;i++;continue;}if((c=='e'||c=='E')&&!ex){ex=true;i++;if(i<n&&(p[i]=='+'||p[i]=='-'))i++;continue;}break;}
   if(i-a>18)return false;
   continue;
  }
  if(c=='{' ){if(++braces>6)return false;}
  else if(c=='}'){if(!braces)return false;braces--;}
  else if(c=='('){if(++paren>16)return false;}
  else if(c==')'){if(!paren)return false;paren--;}
  else if(!strchr(";,.?:+-*/%=!<>&|",c)||!c)return false;
  /* Refuse comments and increment/decrement; no token concatenation escapes. */
  if(i+1<n&&((c=='/'&&(p[i+1]=='/'||p[i+1]=='*'))||((c=='+'||c=='-')&&p[i+1]==c)))return false;
  i++;
 }
 return !braces&&!paren&&write&&samples>0;
}
static inline bool usm_shader_record_decode(const uint8_t*p,size_t n,USMShaderView*out){
 if(out)memset(out,0,sizeof *out);
 if(!p||!out||n<16||n>USM_SHADER_MAX_RECORD||memcmp(p,"USMSHD12",8)||usm_shader_rd(p+8)!=USM_SHADER_ABI)return false;
 uint32_t count=usm_shader_rd(p+12),prior=0;if(!count||count>2)return false;USMShaderView v={0};size_t a=16;
 for(unsigned i=0;i<count;i++){if(n-a<8)return false;unsigned role=usm_shader_rd(p+a),z=usm_shader_rd(p+a+4);a+=8;if(role<=prior||role>2||z>n-a||!usm_shader_body_valid(p+a,z,role))return false;USMShaderSource s={p+a,z};if(role==1)v.post=s;else v.framegen=s;prior=role;a+=z;}
 if(a!=n)return false;
 *out=v;return true;
}
bool usm_shader_failed(void);
bool usm_shader_ready(void);
