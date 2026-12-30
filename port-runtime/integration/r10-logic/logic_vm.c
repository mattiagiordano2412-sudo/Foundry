#include "logic_vm.h"
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
#include <stdlib.h>
#include <string.h>
#include <limits.h>
#include <math.h>
struct USMLogicVM{lua_State *L;size_t used,peak;unsigned remaining,failures;uint32_t exports;int module;bool disabled;};
static const char* names[USM_LOGIC_EVENT_COUNT]={"camera","context","qte","movement","swing","combat","crowd","render","network"};
static void *bounded_alloc(void*ud,void*p,size_t old,size_t n){USMLogicVM*v=ud;if(!p)old=0;if(!n){free(p);v->used-=old;return NULL;}if(n>USM_LOGIC_HEAP||old>v->used||n>USM_LOGIC_HEAP-(v->used-old))return NULL;void*q=realloc(p,n);if(q){v->used=v->used-old+n;if(v->used>v->peak)v->peak=v->used;}return q;}
static void quota(lua_State*L,lua_Debug*ar){(void)ar;USMLogicVM*v=*(USMLogicVM**)lua_getextraspace(L);if(v->remaining<=512){v->remaining=0;luaL_error(L,"instruction budget exceeded");}v->remaining-=512;}
static void begin(USMLogicVM*v,unsigned gas){v->remaining=gas;lua_sethook(v->L,quota,LUA_MASKCOUNT,512);}
static void end(USMLogicVM*v){lua_sethook(v->L,NULL,0,0);}
static int restrict_libs(lua_State*L){/* No base/package/io/os/debug/coroutine libraries. Math only, no RNG. */luaL_requiref(L,"math",luaopen_math,1);lua_pushnil(L);lua_setfield(L,-2,"random");lua_pushnil(L);lua_setfield(L,-2,"randomseed");lua_pop(L,1);return 0;}
typedef struct{const char*source;size_t bytes;USMLogicVM*v;} InitArgs;
static int init_module(lua_State*L){InitArgs*a=lua_touserdata(L,1);if(!a)return luaL_error(L,"missing source");
 if(luaL_loadbufferx(L,a->source,a->bytes,"signed-game-module","t")!=LUA_OK)return lua_error(L);
 lua_call(L,0,1);if(!lua_istable(L,-1))return luaL_error(L,"expected module table");
 unsigned n=0;bool abi=false;lua_pushnil(L);while(lua_next(L,-2)){
  if(lua_type(L,-2)!=LUA_TSTRING)return luaL_error(L,"invalid module key");
  size_t len=0;const char*k=lua_tolstring(L,-2,&len);
  if(len==3&&!memcmp(k,"abi",3)){if(!lua_isinteger(L,-1)||lua_tointeger(L,-1)!=USM_LOGIC_ABI)return luaL_error(L,"incompatible module ABI");abi=true;}
  else{bool valid=false;for(unsigned i=0;i<USM_LOGIC_EVENT_COUNT;i++)if(len==strlen(names[i])&&!memcmp(k,names[i],len)){valid=true;a->v->exports|=1u<<i;}if(!valid||!lua_isfunction(L,-1))return luaL_error(L,"invalid module callback");n++;}
  lua_pop(L,1);
 }
 if(!abi||!n)return luaL_error(L,"missing ABI or callbacks");
 a->v->module=luaL_ref(L,LUA_REGISTRYINDEX);return 0;
}
USMLogicVM*usm_logic_new(const char *source,size_t bytes){
 if(!source||!bytes||bytes>USM_LOGIC_MAX_SOURCE||memchr(source,0,bytes))return NULL;
 USMLogicVM*v=calloc(1,sizeof *v);if(!v)return NULL;v->L=lua_newstate(bounded_alloc,v);if(!v->L){free(v);return NULL;}lua_State*L=v->L;*(USMLogicVM**)lua_getextraspace(L)=v;
 lua_pushcfunction(L,restrict_libs);if(lua_pcall(L,0,0,0)!=LUA_OK)goto fail;
 InitArgs args={source,bytes,v};lua_pushcfunction(L,init_module);lua_pushlightuserdata(L,&args);begin(v,65536);int status=lua_pcall(L,1,0,0);end(v);if(status!=LUA_OK)goto fail;return v;
fail: usm_logic_free(v);return NULL;
}
void usm_logic_free(USMLogicVM*v){if(v){if(v->L)lua_close(v->L);free(v);}}
size_t usm_logic_heap_peak(const USMLogicVM*v){return v?v->peak:0;}
unsigned usm_logic_failures(const USMLogicVM*v){return v?v->failures:0;}
uint32_t usm_logic_exports(const USMLogicVM*v){return v?v->exports:0;}
typedef struct {USMLogicEvent event;const int32_t*args;size_t count,outputs;int32_t result[8];bool present;} CallArgs;
static int invoke_module(lua_State*L){CallArgs*a=lua_touserdata(L,1);USMLogicVM*v=*(USMLogicVM**)lua_getextraspace(L);if(!a||!v)return luaL_error(L,"invalid call");
 if(!lua_checkstack(L,24))return luaL_error(L,"stack cap");
 lua_rawgeti(L,LUA_REGISTRYINDEX,v->module);lua_pushstring(L,names[a->event]);lua_rawget(L,-2);if(!lua_isfunction(L,-1))return 0;lua_remove(L,-2);for(size_t i=0;i<a->count;i++)lua_pushinteger(L,a->args[i]);lua_call(L,(int)a->count,(int)a->outputs);for(size_t i=0;i<a->outputs;i++){int good=0;lua_Integer x=lua_tointegerx(L,2+(int)i,&good);if(!good||x<INT32_MIN||x>INT32_MAX)return luaL_error(L,"invalid callback result");a->result[i]=(int32_t)x;}a->present=true;return 0;
}
bool usm_logic_run(USMLogicVM*v,USMLogicEvent event,const int32_t*args,size_t count,int32_t*out,size_t outputs){
 if(!v||v->disabled||(unsigned)event>=USM_LOGIC_EVENT_COUNT||count>16||outputs>8||!outputs||!out||(count&&!args))return false;
 lua_State*L=v->L;int top=lua_gettop(L);CallArgs a={event,args,count,outputs,{0},false};lua_pushcfunction(L,invoke_module);lua_pushlightuserdata(L,&a);begin(v,8192);int status=lua_pcall(L,1,0,0);end(v);lua_settop(L,top);if(status!=LUA_OK){v->failures++;v->disabled=true;return false;}if(!a.present)return false;memcpy(out,a.result,outputs*sizeof *out);return true;
}
bool usm_logic_camera(USMLogicVM*v,int rx,int ry,int ix,int iy,int gain,int*x,int*y){if(!x||!y||rx<-32768||rx>32767||ry<-32768||ry>32767||ix<0||ix>1||iy<0||iy>1||gain<500||gain>1500)return false;int32_t args[5]={rx,ry,ix,iy,gain},out[2];if(!usm_logic_run(v,USM_LOGIC_CAMERA,args,5,out,2))return false;if(out[0]<-32768||out[0]>32767||out[1]<-16384||out[1]>16384){v->failures++;v->disabled=true;return false;}*x=out[0];*y=out[1];return true;}
