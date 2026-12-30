#pragma once
/* Include only on current render-context thread, after GL declarations. */
#include "shader_patch.h"
#include <stdio.h>
typedef struct {const char*name;GLenum type;bool required;} USMShaderUniform;
static inline GLuint usm_shader_compile(GLenum type,const char*src,size_t bytes){
 GLuint s=glCreateShader(type);if(!s)return 0;GLint z=(GLint)bytes;glShaderSource(s,1,&src,&z);glCompileShader(s);GLint ok=0;glGetShaderiv(s,GL_COMPILE_STATUS,&ok);if(!ok){glDeleteShader(s);return 0;}return s;
}
static inline bool usm_shader_reflect(GLuint prog,unsigned role){
 static const USMShaderUniform post[]={{"u_tex",GL_SAMPLER_2D,true},{"u_inv_res",GL_FLOAT_VEC2,false},{"u_fxaa_level",GL_INT,false},{"u_sharpen_mode",GL_INT,false},{"u_color_grade",GL_INT,false}};
 static const USMShaderUniform frame[]={{"u_tex_cur",GL_SAMPLER_2D,true},{"u_tex_prev",GL_SAMPLER_2D,true},{"u_inv_res",GL_FLOAT_VEC2,false},{"u_blend",GL_FLOAT,false},{"u_fxaa_level",GL_INT,false},{"u_sharpen_mode",GL_INT,false},{"u_color_grade",GL_INT,false}};
 const USMShaderUniform*u=role==1?post:frame;unsigned count=role==1?5:7,seen=0;
 GLint uniforms=0,attrs=0,blocks=0;glGetProgramiv(prog,GL_ACTIVE_UNIFORMS,&uniforms);glGetProgramiv(prog,GL_ACTIVE_ATTRIBUTES,&attrs);glGetProgramiv(prog,GL_ACTIVE_UNIFORM_BLOCKS,&blocks);
 if(uniforms<0||(unsigned)uniforms>count||attrs<0||attrs>1||blocks!=0||glGetFragDataLocation(prog,"fragColor")!=0)return false;
 if(attrs){GLchar name[64]={0};GLsizei len=0;GLenum type=0;GLint sz=0;glGetActiveAttrib(prog,0,sizeof name,&len,&sz,&type,name);if(strcmp(name,"gl_VertexID")||type!=GL_INT||sz!=1||glGetAttribLocation(prog,name)>=0)return false;}
 for(GLint i=0;i<uniforms;i++){GLchar name[64]={0};GLsizei len=0;GLenum type=0;GLint sz=0;glGetActiveUniform(prog,i,sizeof name,&len,&sz,&type,name);if(sz!=1||len<1||len>=63)return false;bool good=false;
  for(unsigned j=0;j<count;j++)if(!strcmp(name,u[j].name)){if(type!=u[j].type||(seen&(1u<<j))||glGetUniformLocation(prog,name)<0)return false;seen|=1u<<j;good=true;break;}
  if(!good)return false;
 }
 for(unsigned i=0;i<count;i++)if(u[i].required&&!(seen&(1u<<i)))return false;
 return true;
}
static inline GLuint usm_shader_new(const char*stock_vs,USMShaderSource s,unsigned role){
 if(!usm_shader_body_valid(s.body,s.length,role))return 0;
 static const char common[]="#version 300 es\nprecision mediump float;precision mediump int;\nuniform highp vec2 u_inv_res;uniform int u_fxaa_level;uniform int u_sharpen_mode;uniform int u_color_grade;in highp vec2 v_uv;layout(location=0) out vec4 fragColor;\n";
 const char*roles=role==1?"uniform sampler2D u_tex;\nvoid main(){fragColor=texture(u_tex,v_uv);\n":"uniform sampler2D u_tex_cur;uniform sampler2D u_tex_prev;uniform float u_blend;\nvoid main(){fragColor=mix(texture(u_tex_prev,v_uv),texture(u_tex_cur,v_uv),0.5);\n";
 char source[USM_SHADER_MAX_SOURCE+512];size_t a=strlen(common),b=strlen(roles);if(a+b+s.length+3>sizeof source)return 0;
 memcpy(source,common,a);memcpy(source+a,roles,b);memcpy(source+a+b,s.body,s.length);memcpy(source+a+b+s.length,"\n}",3);
 GLuint v=usm_shader_compile(GL_VERTEX_SHADER,stock_vs,strlen(stock_vs)),f=usm_shader_compile(GL_FRAGMENT_SHADER,source,a+b+s.length+2),p=0;GLint linked=0;
 if(v&&f&&(p=glCreateProgram())){glAttachShader(p,v);glAttachShader(p,f);glLinkProgram(p);glGetProgramiv(p,GL_LINK_STATUS,&linked);}
 if(v)glDeleteShader(v);if(f)glDeleteShader(f);
 if(!linked||!usm_shader_reflect(p,role)){if(p)glDeleteProgram(p);return 0;}return p;
}
/* Atomic pair staging: any failure retains both stock programs. A late failure
 * is published by the caller to existing durable rollback coordinator. */
static inline bool usm_shader_try_pair(const char*vs,const USMShaderView*v,GLuint*post,GLuint*framegen){
 if(!v||(!v->post.body&&!v->framegen.body))return true;
 if((v->post.body&&!*post)||(v->framegen.body&&!*framegen))return false;
 GLuint p=0,f=0;if(v->post.body&&!(p=usm_shader_new(vs,v->post,1)))goto fail;
 if(v->framegen.body&&!(f=usm_shader_new(vs,v->framegen,2)))goto fail;
 if(p){glDeleteProgram(*post);*post=p;}if(f){glDeleteProgram(*framegen);*framegen=f;}return true;
fail:if(p)glDeleteProgram(p);if(f)glDeleteProgram(f);return false;
}
