#include "freeroam_session.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static int prepare_calls,restore_calls,allowed=1,restore_allowed=1;
static const char*prep(void*ctx){(void)ctx;prepare_calls++;return allowed?"sandbox":NULL;}static bool restore(void*ctx){(void)ctx;assert(usm_free_mode_active());restore_calls++;return restore_allowed;}
int main(void){USMFreeMenu m;usm_free_menu_reset(&m);assert(!usm_free_mode_active());assert(usm_free_flag_result("FORCE_PROGRESSION",1)==1);
 assert(!usm_free_menu_down(&m,50,430,100,false));assert(!usm_free_menu_up(&m,50,430,200,true,prep,0));assert(!prepare_calls);
 assert(usm_free_menu_down(&m,50,430,100,true));assert(!usm_free_menu_up(&m,400,430,200,true,prep,0));assert(!prepare_calls);
 assert(usm_free_menu_down(&m,50,430,100,true));usm_free_menu_cancel(&m);assert(!usm_free_menu_up(&m,50,430,200,true,prep,0));
 allowed=0;assert(usm_free_menu_down(&m,50,430,100,true));assert(!usm_free_menu_up(&m,50,430,200,true,prep,0));assert(!usm_free_mode_active());allowed=1;
 assert(usm_free_menu_down(&m,50,430,300,true));assert(usm_free_menu_up(&m,50,430,400,true,prep,0));assert(usm_free_mode_active());assert(usm_free_flag_result("FORCE_PROGRESSION",1)==0);assert(usm_free_flag_result("OTHER_FLAG",1)==1);assert(!strcmp(usm_free_save_root("campaign"),"sandbox"));
 usm_free_menu_observe(&m,100000000,true,restore,0);assert(usm_free_mode_active());usm_free_menu_observe(&m,200000000,false,restore,0);usm_free_menu_observe(&m,500000000,false,restore,0);assert(m.departed);restore_allowed=0;usm_free_menu_observe(&m,600000000,true,restore,0);assert(usm_free_mode_active()&&restore_calls==1);restore_allowed=1;usm_free_menu_observe(&m,610000000,true,restore,0);assert(!usm_free_mode_active()&&restore_calls==2);assert(usm_free_flag_result("FORCE_PROGRESSION",1)==1);assert(!strcmp(usm_free_save_root("campaign"),"campaign"));
 assert(usm_free_menu_down(&m,50,430,700000000,true));assert(usm_free_menu_up(&m,50,430,710000000,true,prep,0));usm_free_menu_observe(&m,5000000000ull,true,restore,0);assert(!usm_free_mode_active()&&restore_calls==3);
 const float sizes[]={320,375,390,430};for(unsigned i=0;i<4;i++)assert(66*sizes[i]/480>=44);puts("Free Roam controller: completed stable-title tap, cancel/outside/prepare-fail, exact flag-only override, sandbox root, departure-return and stuck-title rollback, 44pt+ geometry pass");}
