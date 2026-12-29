#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
/* Isolated source-only mode controller. No guest memory writes. Main game thread
   prepares/restores sandbox; path/flag readers can inspect atomic active state. */
typedef const char*(*USMFreePrepare)(void*ctx);typedef bool(*USMFreeRestore)(void*ctx);
typedef struct{bool down;uint64_t down_at;unsigned mode;uint64_t entered,non_title_since;bool departed;} USMFreeMenu;
/* Distinct original-menu action on unused left-bottom art panel, logical 640x480.
   66 logical units high = 44pt at 320pt height. Actual visual integration pending. */
bool usm_free_hit(float x,float y);
void usm_free_menu_reset(USMFreeMenu*m);
bool usm_free_menu_down(USMFreeMenu*m,float x,float y,uint64_t now,bool title_stable);
/* Returns true only on completed tap after sandbox prepare succeeds; caller maps
   original New Game click (no synthetic save/progression writes). */
bool usm_free_menu_up(USMFreeMenu*m,float x,float y,uint64_t now,bool title_stable,USMFreePrepare prepare,void*ctx);
void usm_free_menu_cancel(USMFreeMenu*m);
void usm_free_menu_observe(USMFreeMenu*m,uint64_t now,bool title_stable,USMFreeRestore restore,void*ctx);
bool usm_free_mode_active(void);
/* For exact original flag getter only. All other options are untouched. */
int usm_free_flag_result(const char*key,int original);
/* Sandbox path must be precreated and immutable for a session, distinct from
   campaign. This function never interprets remote/user-supplied path strings. */
const char*usm_free_save_root(const char*campaign);
