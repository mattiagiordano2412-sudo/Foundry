"""Experimental four-variable, source-only Free Roam integration.
Use with freeroam_integration.py; no original data or private generated source in this module.
Apply helpers to private R8 runtime, and lifted_mode() to local generated recomp_026.
"""
from freeroam_integration import once,platform,registry,gl,options,user32,hud
def hud_mode(s):
 s=hud(s).replace('"freeroam_session.h"','"freeroam_session_mode.h"')
 s=once(s,'static const char* r8_free_prepare','extern bool usm_mode_can_enter(void),usm_mode_enter(void),usm_mode_restore(void);\nextern bool usm_free_file_transition_begin(void);extern void usm_free_file_transition_end(void);\nstatic const char* r8_free_prepare')
 s=once(s,'if(!usm_free_prepare_path(g_save_dir)||!usm_free_registry_enter())','if(!usm_mode_can_enter()||!usm_free_prepare_path(g_save_dir)||!usm_free_registry_enter())')
 s=once(s,'static void r8_free_restore(void*unused){(void)unused;usm_free_registry_restore();vlog("[FREE] returned to original title; campaign root restored\\n");}', 'static bool r8_free_restore(void*unused){(void)unused;if(!usm_free_file_transition_begin())return false;if(!usm_mode_restore()){usm_free_file_transition_end();return false;}usm_free_registry_restore();usm_free_file_transition_end();vlog("[FREE] returned to original title; campaign root restored\\n");return true;}')
 s=once(s,'const bool ready=atomic_load(&r8_free_art_ready)&&title_recent()&&title_pointer_ready(usm_title_actor);','const bool ready=atomic_load(&r8_free_art_ready)&&title_recent()&&title_pointer_ready(usm_title_actor)&&usm_mode_can_enter();')
 s=once(s,'if(usm_free_menu_up(&r8_free_menu,x,y,t,ready,r8_free_prepare,NULL))vlog("[FREE] sandbox selected; dispatching original New Game\\n");','''if(!usm_free_file_transition_begin()){usm_free_menu_cancel(&r8_free_menu);return;}
        if(usm_free_menu_up(&r8_free_menu,x,y,t,ready,r8_free_prepare,NULL)){if(usm_mode_enter())vlog("[FREE] sandbox selected; dispatching original New Game\\n");else{usm_free_registry_restore();usm_free_menu_reset(&r8_free_menu);}}usm_free_file_transition_end();''')
 # restore callback runs before atomic path retirement; hold transition lock until controller
 # has restored and switched root, not just callback.
 s=once(s,'if(!usm_free_file_transition_begin())return false;if(!usm_mode_restore()){usm_free_file_transition_end();return false;}usm_free_registry_restore();usm_free_file_transition_end();','if(!usm_mode_restore())return false;usm_free_registry_restore();')
 s=once(s,'void usm_free_title_tick(void){usm_free_menu_observe(&r8_free_menu,usm_now_ns(),title_recent(),r8_free_restore,NULL);}', 'void usm_free_title_tick(void){if(!usm_free_mode_active())return;bool title=title_recent();if(!title){usm_free_menu_observe(&r8_free_menu,usm_now_ns(),false,r8_free_restore,NULL);return;}if(usm_free_file_transition_begin()){usm_free_menu_observe(&r8_free_menu,usm_now_ns(),true,r8_free_restore,NULL);usm_free_file_transition_end();}}')
 return s

def kernel_guard(s):
 s=once(s,'    int writable;          /* flush only guest-writable files before close */','    int writable;          /* flush only guest-writable files before close */\n    unsigned save_domain;  /* 1 campaign, 2 fresh isolated free-roam session */')
 anchor='static void create_file(Ctx* c, const char* name) {'
 s=once(s,anchor,'''/* Serializes guest Win32 save file creation against changes to the immutable
   session root. Retained save handles/mappings prohibit switching roots; the
   write check additionally fails closed if a retained handle appears. */
#include <stdatomic.h>
#include "freeroam_session.h"
static pthread_mutex_t free_io_transition=PTHREAD_MUTEX_INITIALIZER;
static atomic_uint free_save_handles=0;
bool usm_free_file_transition_begin(void){
 pthread_mutex_lock(&free_io_transition);
 if(atomic_load(&free_save_handles)){pthread_mutex_unlock(&free_io_transition);return false;}
 return true;
}
void usm_free_file_transition_end(void){pthread_mutex_unlock(&free_io_transition);}
static unsigned free_io_domain(void){return usm_free_mode_active()?2u:1u;}
static bool free_write_allowed(const Obj*o){return o&&(!o->save_domain||o->save_domain==free_io_domain());}
static void create_file_impl(Ctx* c, const char* name) {''')
 s=once(s,'    h_get(h)->writable=(fl & O_ACCMODE)!=O_RDONLY;','''    h_get(h)->writable=(fl & O_ACCMODE)!=O_RDONLY;
    if(!strncmp(p,"save:/",6)||!strncmp(p,"sdmc:/switch/usm/",17)||!strcmp(p,"sdmc:/switch/usm")){
       h_get(h)->save_domain=free_io_domain();atomic_fetch_add(&free_save_handles,1);}
''')
 s=once(s,'static void CreateFileA_(Ctx* c) { create_file(c, S(0)); }','''static void create_file(Ctx*c,const char*name){pthread_mutex_lock(&free_io_transition);create_file_impl(c,name);pthread_mutex_unlock(&free_io_transition);}
static void CreateFileA_(Ctx* c) { create_file(c, S(0)); }''')
 s=once(s,'c->eax = o && o->kind == H_FILE && ftruncate','c->eax = free_write_allowed(o) && o->kind == H_FILE && ftruncate')
 s=once(s,'int n = o && o->kind == H_FILE ? (int)write','int n = free_write_allowed(o) && o->kind == H_FILE ? (int)write')
 # CloseHandle finishes pending requests and then removes each live handle exactly once.
 s=once(s,'if(!ok){o->kind=H_FREE;set_error(c,29);c->eax=0;return;}','if(o->save_domain){atomic_fetch_sub(&free_save_handles,1);o->save_domain=0;}\n        if(!ok){o->kind=H_FREE;set_error(c,29);c->eax=0;return;}')
 s=once(s,'    if (o && o->kind != H_WAIT) o->kind = H_FREE;','    if(o&&o->kind==H_MAP&&o->save_domain){atomic_fetch_sub(&free_save_handles,1);o->save_domain=0;}\n    if (o && o->kind != H_WAIT) o->kind = H_FREE;')
 s=once(s,'static void CreateFileMappingA_(Ctx* c) {','static void CreateFileMappingA_impl(Ctx* c) {')
 s=once(s,'static void MapViewOfFile_(Ctx* c) {','static void CreateFileMappingA_(Ctx*c){pthread_mutex_lock(&free_io_transition);CreateFileMappingA_impl(c);pthread_mutex_unlock(&free_io_transition); }\nstatic void MapViewOfFile_(Ctx* c) {')
 s=once(s,'    h_get(h)->fd = f->fd;','    if(!h){c->eax=0;return;}\n    h_get(h)->fd = f->fd;\n    h_get(h)->save_domain=f->save_domain;if(f->save_domain)atomic_fetch_add(&free_save_handles,1);')
 return s

def readiness(s):
 s=once(s,'static _Atomic bool r8_free_art_ready;','static _Atomic bool r8_free_art_ready,r8_free_mode_ready;')
 s=once(s,'extern bool usm_free_file_transition_begin(void);','extern bool usm_free_file_transition_begin(void),usm_free_file_transition_ready(void);')
 s=once(s,'return !usm_free_mode_active()&&last&&t>=last&&t-last<180000000ull;','return !usm_free_mode_active()&&atomic_load(&r8_free_mode_ready)&&last&&t>=last&&t-last<180000000ull;')
 s=once(s,'void usm_free_title_tick(void){if(!usm_free_mode_active())return;bool title=title_recent();','void usm_free_title_tick(void){bool title=title_recent();atomic_store(&r8_free_mode_ready,title&&!usm_free_mode_active()&&usm_free_file_transition_ready()&&usm_mode_can_enter());if(!usm_free_mode_active())return;')
 s=once(s,'if(!usm_free_file_transition_begin()){usm_free_menu_cancel(&r8_free_menu);return;}','if(!usm_free_file_transition_begin()){usm_free_menu_cancel(&r8_free_menu);atomic_store(&r8_free_mode_ready,false);vlog("[FREE] existing save handles; selection canceled\\n");return;}')
 return s

def kernel_readiness(s):
 a='void usm_free_file_transition_end(void){pthread_mutex_unlock(&free_io_transition);}'
 return once(s,a,a+'\nbool usm_free_file_transition_ready(void){return atomic_load(&free_save_handles)==0;}')
