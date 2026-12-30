#ifndef USM_R10_UI_DESIGN_H
#define USM_R10_UI_DESIGN_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#define USM_PATCH_UI_DESIGN_ID 14u
#define USM_UI_DESIGN_BYTES 64u
#define USM_UI_DESIGN_ABI 1u
#define USM_UI_DESIGN_TABS 5u
#define USM_UI_DESIGN_QUICK 3u
typedef struct {uint16_t action,slot,reveal;} USMQuickAction;
typedef struct {uint16_t rows,row_top,row_height,row_left,row_right,value_left,prev_right,next_left,font,home,back,theme;uint16_t tabs[5],quick_count;USMQuickAction quick[3];} USMUIDesign;
static inline uint16_t usm_ui_u16(const uint8_t*p){return (uint16_t)(p[0]|(uint16_t)p[1]<<8);}
static inline bool usm_ui_design_valid(const USMUIDesign*p){
 if(!p||p->rows<3||p->rows>4||p->row_top<120||p->row_top>142||p->row_height<100||p->row_height>132||p->row_top+p->rows*p->row_height>526)return false;
 if(p->row_left<70||p->row_left>100||p->row_right<1180||p->row_right>1210||p->value_left<p->row_left+480||p->prev_right<p->value_left+100||p->next_left<p->prev_right+260||p->row_right<p->next_left+100)return false;
 if(p->font<100||p->font>125||p->home>=5||p->back>1||p->theme>2||p->quick_count>3)return false;
 unsigned seen=0;for(unsigned i=0;i<5;i++){if(p->tabs[i]>=5||(seen&(1u<<p->tabs[i])))return false;seen|=1u<<p->tabs[i];}
 unsigned slots=0,acts=0;for(unsigned i=0;i<3;i++){USMQuickAction a=p->quick[i];if(i>=p->quick_count){if(a.action||a.slot||a.reveal)return false;continue;}
  if(a.action<7||a.action>9||a.slot>=3||!a.reveal||(a.reveal&~13u)||(slots&(1u<<a.slot))||(acts&(1u<<a.action)))return false;
  slots|=1u<<a.slot;acts|=1u<<a.action;
 }
 return true;
}
static inline bool usm_ui_design_decode(const uint8_t*p,size_t n,USMUIDesign*out){
 if(!out)return false;
 memset(out,0,sizeof *out);
 if(!p||n!=USM_UI_DESIGN_BYTES||memcmp(p,"UUI1",4)||usm_ui_u16(p+4)!=USM_UI_DESIGN_ABI||usm_ui_u16(p+6))return false;
 USMUIDesign v={0};uint16_t *d[]={&v.rows,&v.row_top,&v.row_height,&v.row_left,&v.row_right,&v.value_left,&v.prev_right,&v.next_left,&v.font,&v.home,&v.back,&v.theme};
 for(unsigned i=0;i<12;i++)*d[i]=usm_ui_u16(p+8+2*i);
 for(unsigned i=0;i<5;i++)v.tabs[i]=usm_ui_u16(p+32+2*i);
 v.quick_count=usm_ui_u16(p+42);
 for(unsigned i=0;i<3;i++){const uint8_t*b=p+44+6*i;v.quick[i]=(USMQuickAction){usm_ui_u16(b),usm_ui_u16(b+2),usm_ui_u16(b+4)};}
 if(usm_ui_u16(p+62)||!usm_ui_design_valid(&v))return false;
 *out=v;return true;
}
static inline unsigned usm_ui_tab_at(const USMUIDesign*p,unsigned display){return p&&display<5?p->tabs[display]:display;}
static inline unsigned usm_ui_tab_pos(const USMUIDesign*p,unsigned actual){if(p)for(unsigned i=0;i<5;i++)if(p->tabs[i]==actual)return i;return actual;}
static inline unsigned usm_ui_tab_cycle(const USMUIDesign*p,unsigned actual,int delta){unsigned pos=usm_ui_tab_pos(p,actual);return usm_ui_tab_at(p,(pos+5+(delta<0?-1:1))%5);}
static inline bool usm_ui_back_to_home(const USMUIDesign*p,unsigned tab){return p&&p->back&&tab!=p->home;}
/* No new native function identifiers: optional quick buttons can only invoke
 * existing Map, Camera Center, or Options actions, never gameplay scripts.
 * Suppression during escape, native/direct menus, loading/cinematic done
 * at caller's already-observed context gate. */
static inline bool usm_ui_quick_visible(const USMQuickAction*a,unsigned live,bool tools){return a&&!tools&&!(live&2u)&&(live&a->reveal);}
const USMUIDesign*usm_patch_ui_design(void);

#endif /* USM_R10_UI_DESIGN_H */
