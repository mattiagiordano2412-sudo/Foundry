#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include "qte_visible_catalog.h"
#include "tutorial_prompts.h"
int main(void){
 char in[2200],raw[1025],rewritten[1025],norm[513],part[513];unsigned checks=0;
 size_t count=sizeof usm_qte_visible_aliases/sizeof*usm_qte_visible_aliases;assert(count>=100);
 for(size_t i=0;i<count;i++){const USMQTEVisibleAlias*a=&usm_qte_visible_aliases[i];assert(a->size&&a->size<=512&&a->gesture>=1&&a->gesture<=7);for(size_t j=0;j<i;j++){const USMQTEVisibleAlias*b=&usm_qte_visible_aliases[j];assert(a->a!=b->a||a->b!=b->b||a->size!=b->size);}}
 assert(usm_qte_normalize("  qA!! sample\n text  ",norm,sizeof norm)&&!strcmp(norm,"QA SAMPLE TEXT"));
 assert(!usm_qte_normalize("sample",norm,2));
 while(fgets(in,sizeof in,stdin)){
  char*sep=strchr(in,':');assert(sep);*sep=0;unsigned kind=atoi(in);char*hex=sep+1;size_t n=strcspn(hex,"\r\n");assert(!(n%2)&&n/2<sizeof raw);
  for(size_t i=0;i<n/2;i++){char b[3]={hex[i*2],hex[i*2+1],0};raw[i]=(char)strtoul(b,NULL,16);}raw[n/2]=0;
  rewritten[0]=0;usm_touch_prompt_rewrite(raw,rewritten,sizeof rewritten);
  const char*variants[]={raw,rewritten};
  for(unsigned k=0;k<2;k++){
   if(!usm_qte_normalize(variants[k],norm,sizeof norm))continue;
   assert(usm_qte_visible_lookup(norm)==kind);checks++;
   size_t len=strlen(norm);for(size_t split=1;split<len;split++)if(norm[split]==' '){
    USMQTEVisibleRun a;usm_qte_visible_begin(&a);memcpy(part,norm,split);part[split]=0;
    unsigned first=usm_qte_visible_line(&a,part);assert(usm_qte_visible_line(&a,part)==first);assert(usm_qte_visible_line(&a,norm+split+1)==kind);checks+=2;
   }
  }
 }
 USMQTEVisibleRun a;usm_qte_visible_begin(&a);assert(!usm_qte_visible_line(&a,"SYNTHETIC UNKNOWN PHRASE"));assert(!usm_qte_visible_line(&a,"HOLD JUMP"));usm_qte_visible_begin(&a);assert(!usm_qte_visible_line(&a,"TAP PUNCH TO PUNCH"));assert(!usm_qte_visible_line(&a,"TAP KICK TO KICK"));
 puts("Unknown/partial/ordinary-action gestures rejected; exact catalogue split-line and duplicate tests pass.");printf("%zu guarded catalogue entries, %u optional private exact-line checks\n",count,checks);return 0;
}
