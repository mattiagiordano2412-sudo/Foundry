#include "world_fog_state.h"
#include <assert.h>
#include <stdio.h>
#define C(x) do{assert(x);checks++;}while(0)
int main(void){
 int checks=0;USMWorldFogState s={true,0,0};
 for(unsigned e=0;e<2;e++)for(unsigned func=1;func<=8;func++)C(usm_stencil_clips(e,func)==(e&&func!=8));
 for(int i=0;i<1000;i++){C(usm_world_fog_step(&s,true,false,false,0));C(usm_world_fog_step(&s,true,false,false,4104));}
 C(usm_world_fog_step(&s,true,false,false,0));
 C(usm_world_fog_step(&s,true,false,false,0));
 C(!usm_world_fog_step(&s,true,false,false,0));
 C(!usm_world_fog_step(&s,true,false,false,3));
 C(usm_world_fog_step(&s,true,false,false,30));
 for(int i=0;i<12;i++)C(usm_world_fog_step(&s,true,false,false,3));
 C(!usm_world_fog_step(&s,true,false,false,3));
 C(usm_world_fog_step(&s,true,false,false,5000));
 C(!usm_world_fog_step(&s,false,false,false,5000)); /* native fog off */
 C(!usm_world_fog_step(&s,true,true,false,5000)); /* native cutscene */
 C(!usm_world_fog_step(&s,true,false,true,5000)); /* explicit non-world */
 C(usm_world_fog_step(&s,true,false,false,4104));
 printf("World classifier: %d checks passed (alternating mask + native exit)\n",checks);
 return 0;
}
