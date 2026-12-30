#include "swing_contract.h"
#include <math.h>
#include <string.h>
float swing_entry_scalar(const DispatchProgram *p,float stock,bool eligible){
 if(!eligible||!p||p->id!=DISPATCH_ID_SWING_ENTRY||!p->count||!isfinite(stock)||stock<=0.f)return stock;
 uint32_t bits,result;memcpy(&bits,&stock,4);
 if(!dispatch_eval(p,bits,&result))return stock;
 float next;memcpy(&next,&result,4);
 /* Only narrow positive coefficient adjustments around the original per-hero value.
  * Signed record alone is not permission to ship. No zero/NaN/infinite/negative writes. */
 if(!isfinite(next)||next<=0.f||(double)next<(double)stock*.9||(double)next>(double)stock*1.1)return stock;
 return next;
}
