#ifndef USM_R10_UI_GRAPH_SHARED_H
#define USM_R10_UI_GRAPH_SHARED_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#define USM_PATCH_UI_GRAPH_ID 17u /* signed Settings pages only */
#define USM_GRAPH_ABI 1u
#define USM_GRAPH_MAX_PAGES 6u
#define USM_GRAPH_MAX_NODES 32u
#define USM_GRAPH_MAX_PER_PAGE 8u
#define USM_GRAPH_MAX_DEPTH 6u
#define USM_GRAPH_MAX_TEXT 96u
#define USM_GRAPH_MAX_RECORD 16384u
#define USM_GRAPH_LOCALES 5u
enum { USM_GRAPH_TITLE=1,USM_GRAPH_SETTINGS,USM_GRAPH_DUO,USM_GRAPH_OBJECTIVES };
enum { USM_GRAPH_LABEL=1,USM_GRAPH_BUTTON };
enum { USM_GRAPH_NAV=1,USM_GRAPH_BACK,USM_GRAPH_CLOSE,
 USM_GRAPH_CAMERA_X=10,USM_GRAPH_CAMERA_Y,USM_GRAPH_HAPTICS,
 USM_GRAPH_TITLE_FREE_ROAM=20,USM_GRAPH_TITLE_SETTINGS,USM_GRAPH_TITLE_DUO,
 USM_GRAPH_DUO_HOST=30,USM_GRAPH_DUO_JOIN,USM_GRAPH_DUO_LEAVE,
 USM_GRAPH_OBJECTIVES_OPEN=40 };
/* No names/filesystem paths: explicit stable registry. Current native proof
 * draws only original-font glyphs for asset IDs 1..4. Image assets start at
 * registered 10..12 and must be resolved by a trusted surface adapter, not
 * loaded from strings. Unimplemented image IDs never gain an executable path. */
enum {USM_GRAPH_ASSET_NONE=0,USM_GRAPH_ASSET_LEFT=1,USM_GRAPH_ASSET_RIGHT,USM_GRAPH_ASSET_PLUS,USM_GRAPH_ASSET_STAR,
 USM_GRAPH_ASSET_MAP=10,USM_GRAPH_ASSET_CAMERA,USM_GRAPH_ASSET_OPTIONS};
typedef struct {const uint8_t*bytes;uint16_t size;} USMGraphText;
typedef struct {uint16_t id,parent,surface,first,count;} USMGraphPage;
typedef struct {uint16_t id,kind,action,target,x,y,w,h,style,asset,font;USMGraphText text[USM_GRAPH_LOCALES];} USMGraphNode;
typedef struct {uint16_t pages,nodes;USMGraphPage page[USM_GRAPH_MAX_PAGES];USMGraphNode node[USM_GRAPH_MAX_NODES];} USMGraph;
typedef struct {uint16_t surface,page;uint32_t epoch;} USMGraphState;
typedef struct {uint16_t action,target,node;uint32_t epoch;} USMGraphEvent;
static inline uint16_t ug16(const uint8_t*p){return (uint16_t)(p[0]|(uint16_t)p[1]<<8);}
static inline const USMGraphPage*usm_graph_page(const USMGraph*g,unsigned id){if(g)for(unsigned i=0;i<g->pages;i++)if(g->page[i].id==id)return &g->page[i];return NULL;}
static inline bool usm_graph_asset(unsigned a){return a<=4||(a>=10&&a<=12);}
static inline bool usm_graph_action_allowed(unsigned surface,unsigned a){
 if(a>=USM_GRAPH_NAV&&a<=USM_GRAPH_CLOSE)return true;
 if(surface==USM_GRAPH_SETTINGS)return a>=USM_GRAPH_CAMERA_X&&a<=USM_GRAPH_HAPTICS;
 if(surface==USM_GRAPH_TITLE)return a>=USM_GRAPH_TITLE_FREE_ROAM&&a<=USM_GRAPH_TITLE_DUO;
 if(surface==USM_GRAPH_DUO)return a>=USM_GRAPH_DUO_HOST&&a<=USM_GRAPH_DUO_LEAVE;
 return surface==USM_GRAPH_OBJECTIVES&&a==USM_GRAPH_OBJECTIVES_OPEN;
}
static inline bool usm_graph_text(const uint8_t*p,size_t z){
 /* Current existing native glyph atlas has exactly ASCII 32..126. Do not silently
  * pretend to render unsupported accents/Unicode; signed localization uses
  * portable supplied transliteration until a font extension ships. */
 if(!p||!z||z>USM_GRAPH_MAX_TEXT)return false;
 for(size_t i=0;i<z;i++)if(p[i]<32||p[i]>126)return false;
 return true;
}
static inline bool usm_graph_valid(const USMGraph*g){
 if(!g||!g->pages||g->pages>USM_GRAPH_MAX_PAGES||!g->nodes||g->nodes>USM_GRAPH_MAX_NODES)return false;
 unsigned first=0,roots=0;
 for(unsigned i=0;i<g->pages;i++){const USMGraphPage*p=&g->page[i];if(!p->id||(i&&p->id<=g->page[i-1].id)||p->surface<1||p->surface>4||!p->count||p->count>USM_GRAPH_MAX_PER_PAGE||p->first!=first||p->count>g->nodes-first)return false;first+=p->count;}
 if(first!=g->nodes)return false;
 for(unsigned i=0;i<g->pages;i++){
  const USMGraphPage*p=&g->page[i];
  if(!p->parent){if(roots&(1u<<p->surface))return false;roots|=1u<<p->surface;}
  else {const USMGraphPage*a=p;unsigned depth=0;while(a->parent){const USMGraphPage*b=usm_graph_page(g,a->parent);if(!b||b->surface!=p->surface||++depth>USM_GRAPH_MAX_DEPTH)return false;a=b;}}
  unsigned backs=0,closes=0;uint16_t prev=0;
  for(unsigned j=0;j<p->count;j++){
   const USMGraphNode*n=&g->node[p->first+j];if(!n->id||n->id<=prev||n->kind<1||n->kind>2||n->style>2||n->font<100||n->font>150||!usm_graph_asset(n->asset)||n->x<40||n->y<20||(uint32_t)n->x+n->w>1240||(uint32_t)n->y+n->h>700||n->w<100||n->h<64||(n->asset&&n->w<200))return false;
   prev=n->id;
   if(!usm_graph_text(n->text[0].bytes,n->text[0].size))return false;
   for(unsigned l=1;l<USM_GRAPH_LOCALES;l++)if(n->text[l].size&&!usm_graph_text(n->text[l].bytes,n->text[l].size))return false;
   for(unsigned k=0;k<j;k++){const USMGraphNode*m=&g->node[p->first+k];if(n->x<m->x+m->w+4&&n->x+n->w+4>m->x&&n->y<m->y+m->h+4&&n->y+n->h+4>m->y)return false;}
   if(n->kind==USM_GRAPH_LABEL){if(n->action||n->target)return false;continue;}
   if(n->h<100||!usm_graph_action_allowed(p->surface,n->action))return false;
   if(n->action==USM_GRAPH_NAV){const USMGraphPage*d=usm_graph_page(g,n->target);if(!d||d->parent!=p->id||d->surface!=p->surface)return false;}
   else if(n->target)return false;
   if(n->action==USM_GRAPH_BACK)backs++;
   if(n->action==USM_GRAPH_CLOSE)closes++;
  }
  if(p->parent?(backs!=1||closes):(backs||closes!=1))return false;
  if(p->parent){const USMGraphPage*parent=usm_graph_page(g,p->parent);unsigned incoming=0;for(unsigned j=0;j<parent->count;j++){const USMGraphNode*n=&g->node[parent->first+j];if(n->action==USM_GRAPH_NAV&&n->target==p->id)incoming++;}if(incoming!=1)return false;}
 }
 return first==g->nodes;
}
/* Canonical variable-size record. Pages then nodes; text appended in fixed
 * locale order EN,IT,FR,DE,ES, empty optional = English fallback. */
static inline bool usm_graph_decode(const uint8_t*p,size_t n,USMGraph*out){
 if(!out)return false;memset(out,0,sizeof *out);if(!p||n<12||n>USM_GRAPH_MAX_RECORD||memcmp(p,"UPG1",4)||ug16(p+4)!=USM_GRAPH_ABI||ug16(p+10))return false;
 USMGraph v={.pages=ug16(p+6),.nodes=ug16(p+8)};if(!v.pages||v.pages>USM_GRAPH_MAX_PAGES||!v.nodes||v.nodes>USM_GRAPH_MAX_NODES)return false;size_t at=12;
 for(unsigned i=0;i<v.pages;i++){if(n-at<12)return false;const uint8_t*b=p+at;if(ug16(b+10))return false;v.page[i]=(USMGraphPage){ug16(b),ug16(b+2),ug16(b+4),ug16(b+6),ug16(b+8)};at+=12;}
 for(unsigned i=0;i<v.nodes;i++){
  if(n-at<24)return false;const uint8_t*b=p+at;if(ug16(b+22))return false;USMGraphNode*x=&v.node[i];*x=(USMGraphNode){.id=ug16(b),.kind=ug16(b+2),.action=ug16(b+4),.target=ug16(b+6),.x=ug16(b+8),.y=ug16(b+10),.w=ug16(b+12),.h=ug16(b+14),.style=ug16(b+16),.asset=ug16(b+18),.font=ug16(b+20)};at+=24;
  for(unsigned l=0;l<USM_GRAPH_LOCALES;l++){if(n-at<2)return false;unsigned z=ug16(p+at);at+=2;if(z>n-at||z>USM_GRAPH_MAX_TEXT||(z&&!usm_graph_text(p+at,z)))return false;x->text[l]=(USMGraphText){p+at,z};at+=z;}
 }
 if(at!=n||!usm_graph_valid(&v))return false;*out=v;return true;
}
/* Release adapter exists only for Settings and existing built-in font glyphs.
 * Reject other surfaces and image IDs before a signed record may be staged. */
static inline bool usm_graph_decode_settings(const uint8_t*p,size_t n,USMGraph*out){
 if(!usm_graph_decode(p,n,out))return false;
 for(unsigned i=0;i<out->pages;i++)if(out->page[i].surface!=USM_GRAPH_SETTINGS)goto fail;
 for(unsigned i=0;i<out->nodes;i++)if(out->node[i].asset>=10)goto fail;
 return true;
 fail:memset(out,0,sizeof *out);return false;
}
static inline bool usm_graph_open(const USMGraph*g,unsigned surface,USMGraphState*s){
 if(!s||!g)return false;for(unsigned i=0;i<g->pages;i++)if(g->page[i].surface==surface&&!g->page[i].parent){uint32_t epoch=s->epoch+1;if(!epoch)epoch=1;*s=(USMGraphState){surface,g->page[i].id,epoch};return true;}return false;
}
static inline void usm_graph_label(const USMGraphNode*n,unsigned locale,char out[USM_GRAPH_MAX_TEXT+1]){
 USMGraphText t=n->text[locale<USM_GRAPH_LOCALES?locale:0];if(!t.size)t=n->text[0];memcpy(out,t.bytes,t.size);out[t.size]=0;
}
static inline bool usm_graph_hit(const USMGraph*g,const USMGraphState*s,float x,float y,USMGraphEvent*out){
 if(out)memset(out,0,sizeof *out);const USMGraphPage*p=s?usm_graph_page(g,s->page):NULL;if(!p||!out||p->surface!=s->surface||!(x>=0&&x<=1280&&y>=0&&y<=720))return false;
 for(unsigned i=0;i<p->count;i++){const USMGraphNode*n=&g->node[p->first+i];if(n->kind==USM_GRAPH_BUTTON&&x>=n->x&&x<n->x+n->w&&y>=n->y&&y<n->y+n->h){*out=(USMGraphEvent){n->action,n->target,n->id,s->epoch};return true;}}
 return false;
}
static inline bool usm_graph_event(const USMGraph*g,USMGraphState*s,USMGraphEvent e,unsigned*semantic){
 if(semantic)*semantic=0;const USMGraphPage*p=s?usm_graph_page(g,s->page):NULL;if(!p||!semantic||p->surface!=s->surface||e.epoch!=s->epoch)return false;
 const USMGraphNode*n=NULL;for(unsigned i=0;i<p->count;i++)if(g->node[p->first+i].id==e.node)n=&g->node[p->first+i];
 if(!n||n->kind!=USM_GRAPH_BUTTON||n->action!=e.action||n->target!=e.target)return false;
 if(e.action==USM_GRAPH_NAV){s->page=e.target;s->epoch++;return true;}
 if(e.action==USM_GRAPH_BACK){s->page=p->parent;s->epoch++;return true;}
 if(e.action==USM_GRAPH_CLOSE){s->page=0;s->epoch++;return true;}
 if(!usm_graph_action_allowed(s->surface,e.action))return false;*semantic=e.action;s->epoch++;return true;
}
static inline bool usm_graph_back(const USMGraph*g,USMGraphState*s){const USMGraphPage*p=s?usm_graph_page(g,s->page):NULL;if(!p)return false;s->page=p->parent;s->epoch++;return true;}
const USMGraph*usm_patch_ui_graph(void);

#endif /* USM_R10_UI_GRAPH_SHARED_H */
