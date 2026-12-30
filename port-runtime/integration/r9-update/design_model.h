#ifndef USM_R10_DESIGN_MODEL_H
#define USM_R10_DESIGN_MODEL_H
#include "ui_design.h"
typedef struct {float x,y,w,h;} UIDesignRect;
typedef struct {float row_top,row_height,left,right,value,prev,next,font;unsigned rows;const USMUIDesign*p;} UIDesignGeometry;
static inline UIDesignGeometry usm_ui_geometry(const USMUIDesign*p){
 if(!usm_ui_design_valid(p))p=NULL;
 return p?(UIDesignGeometry){p->row_top,p->row_height,p->row_left,p->row_right,p->value_left,p->prev_right,p->next_left,p->font/100.f,p->rows,p}:
 (UIDesignGeometry){124,100,75,1205,650,754,1100,1,4,NULL};
}
static inline UIDesignRect usm_ui_tab_rect(unsigned pos){return (UIDesignRect){80+224.f*pos,12,224,100};}
static inline UIDesignRect usm_ui_row_rect(UIDesignGeometry g,unsigned row){return (UIDesignRect){g.left,g.row_top+g.row_height*row,g.right-g.left,g.row_height};}
static inline UIDesignRect usm_ui_prev_rect(UIDesignGeometry g,unsigned row){return (UIDesignRect){g.value,g.row_top+g.row_height*row,g.prev-g.value,g.row_height};}
static inline UIDesignRect usm_ui_next_rect(UIDesignGeometry g,unsigned row){return (UIDesignRect){g.next,g.row_top+g.row_height*row,g.right-g.next,g.row_height};}
static inline bool usm_ui_rect_hit(UIDesignRect r,float x,float y){return x>=r.x&&x<r.x+r.w&&y>=r.y&&y<r.y+r.h;}
static inline UIDesignRect usm_ui_quick_rect(float l,float t,float w,unsigned slot){return (UIDesignRect){l+w*.5f-84+60.f*slot,t+62,48,48};}

#endif /* USM_R10_DESIGN_MODEL_H */
