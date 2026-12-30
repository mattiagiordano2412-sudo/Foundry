#ifndef USM_SIGNED_LAYOUT_PROFILE_H
#define USM_SIGNED_LAYOUT_PROFILE_H
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>
/* Versioned typed data record ID8. No executable expressions or script strings.
 * Slots 0..5 follow the six actual action IDs; slot 6 is the separately visible
 * original L2 action when Spider-Man's dedicated combined webzip occupies slot 4.
 * x position is normalized across 3 grid steps from the right, y across 1 step
 * from bottom. Only exact safe grid coordinates are allowed, preserving 44pt targets. */
#define USM_PATCH_LAYOUT_ID 8u
#define USM_LAYOUT_PROFILE_BYTES 64u
#define USM_LAYOUT_ACTIONS 7u
enum {USM_LAYOUT_REVEAL_SWING=1u,USM_LAYOUT_REVEAL_SPIDER=8u};
typedef struct { uint16_t x,y,reveal; } USMLayoutAction;
typedef struct { uint16_t radar_center;USMLayoutAction slot[USM_LAYOUT_ACTIONS]; } USMLayoutProfile;
static inline unsigned usm_layout_col(uint16_t x){return x==0?0:x==333?1:x==667?2:x==1000?3:UINT32_MAX;}
static inline bool usm_layout_profile_valid(const USMLayoutProfile*p){
 if(!p||p->radar_center<90||p->radar_center>100)return false;
 unsigned occupied=0;
 for(unsigned i=0;i<USM_LAYOUT_ACTIONS;i++){
  const USMLayoutAction*a=&p->slot[i];unsigned c=usm_layout_col(a->x);if(c>3||(a->y!=0&&a->y!=1000))return false;
  /* Keep the wider optional raw L2 slot in its established upper far-left location.
     Other actions only permute inside the audited 3x2 gameplay cluster. */
  if(i==6?(c!=3||a->y!=1000):(c>=3))return false;
  unsigned row=a->y==1000,bit=1u<<(row*4+c);if(occupied&bit)return false;occupied|=bit;
  unsigned allowed=(i==2||i==3)?USM_LAYOUT_REVEAL_SWING:i==6?(USM_LAYOUT_REVEAL_SWING|USM_LAYOUT_REVEAL_SPIDER):0;
  if(a->reveal&~allowed)return false;
 }
 return true;
}
static inline uint16_t usm_layout_u16(const uint8_t*p){return (uint16_t)(p[0]|(uint16_t)p[1]<<8);}
static inline bool usm_layout_profile_decode(const uint8_t*p,size_t n,USMLayoutProfile*out){
 if(!out||!p||n!=USM_LAYOUT_PROFILE_BYTES||memcmp(p,"ULP1",4)||usm_layout_u16(p+6))return false;
 USMLayoutProfile v={.radar_center=usm_layout_u16(p+4)};
 for(unsigned i=0;i<USM_LAYOUT_ACTIONS;i++){
  const uint8_t*a=p+8+8*i;
  v.slot[i]=(USMLayoutAction){usm_layout_u16(a),usm_layout_u16(a+2),usm_layout_u16(a+4)};
  if(usm_layout_u16(a+6))return false;
 }
 if(!usm_layout_profile_valid(&v))return false;
 *out=v;return true;
}
/* Immutable selected view; NULL in builds without a signed profile. Implemented
   by update_store.c; returned pointer lives until process exit. */
const USMLayoutProfile*usm_patch_layout(void);

#endif /* USM_SIGNED_LAYOUT_PROFILE_H */
