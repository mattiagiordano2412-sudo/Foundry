#include "freeroam_session_mode.h"
#include <stdatomic.h>
#include <string.h>
#include <math.h>
#define NS 1000000000ull
static _Atomic(const char*) active_root=NULL;
bool usm_free_hit(float x,float y){return isfinite(x)&&isfinite(y)&&x>=32&&x<286&&y>=398&&y<464;}
bool usm_free_mode_active(void){return atomic_load_explicit(&active_root,memory_order_acquire)!=NULL;}
void usm_free_menu_reset(USMFreeMenu*m){if(!m)return;memset(m,0,sizeof *m);atomic_store_explicit(&active_root,NULL,memory_order_release);}
bool usm_free_menu_down(USMFreeMenu*m,float x,float y,uint64_t now,bool stable){if(!m)return false;m->down=stable&&!m->mode&&usm_free_hit(x,y);m->down_at=now;return m->down;}
bool usm_free_menu_up(USMFreeMenu*m,float x,float y,uint64_t now,bool stable,USMFreePrepare prep,void*ctx){if(!m)return false;bool ok=m->down&&stable&&!m->mode&&now>=m->down_at&&now-m->down_at<=NS&&usm_free_hit(x,y);m->down=false;if(!ok||!prep)return false;const char*root=prep(ctx);if(!root)return false;m->mode=1;m->entered=now;m->departed=false;m->non_title_since=0;atomic_store_explicit(&active_root,root,memory_order_release);return true;}
void usm_free_menu_cancel(USMFreeMenu*m){if(m)m->down=false;}
void usm_free_menu_observe(USMFreeMenu*m,uint64_t now,bool stable,USMFreeRestore restore,void*ctx){if(!m||!m->mode||now<m->entered)return;
 if(!stable){if(!m->non_title_since)m->non_title_since=now;else if(now>=m->non_title_since&&now-m->non_title_since>=250000000ull)m->departed=true;return;}
 m->non_title_since=0;
 if(m->departed||now-m->entered>4*NS){/* restore registry/prefs before deactivating isolated path. */if(restore&&!restore(ctx))return;m->mode=0;m->departed=false;atomic_store_explicit(&active_root,NULL,memory_order_release);}}
int usm_free_flag_result(const char*key,int original){return usm_free_mode_active()&&key&&!strcmp(key,"FORCE_PROGRESSION")?0:original;}
const char*usm_free_save_root(const char*campaign){const char*p=atomic_load_explicit(&active_root,memory_order_acquire);return p?p:campaign;}
