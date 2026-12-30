#pragma once
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#include "tutorial_semantic.h"
/* Only display labels are rewritten. Retain all other text, format directives and markup. */
static inline unsigned char usm_prompt_lower(unsigned char c){return c>='A'&&c<='Z'?(unsigned char)(c+('a'-'A')):c;}
static inline bool usm_prompt_match(const char *p,const char *pattern){while(*pattern){if(!*p||usm_prompt_lower((unsigned char)*p++)!=usm_prompt_lower((unsigned char)*pattern++))return false;}return true;}
static inline bool usm_touch_prompt_rewrite_raw(const char *in,char *out,size_t cap){
 static const struct {const char *from,*to;} map[]={
  {"~crossTO","JUMP TO"},{"~cross","JUMP"},{"~circle","ACTION"},{"~square","PUNCH"},{"~triangle","KICK"},{"~l2","ZIP"},{"~r2","SWING"},{"~both_lr","ZIP / SWING"},{"~updown","MOVE UP/DOWN"},
  {"LEFT ANALOG STICK","MOVE CONTROL"},{"RIGHT ANALOG STICK","CAMERA CONTROL"},{"RIGHT STICK","CAMERA CONTROL"},{"LEFT STICK","MOVE CONTROL"},{"SELECT BUTTON","MAP"},{"START BUTTON","PAUSE"},{"R3 BUTTON","CENTER CAMERA"},{"PRESS R3","TAP CENTER CAMERA"},
  {"LEVETTA ANALOGICA SINISTRA","CONTROLLO MOVIMENTO"},{"LEVETTA ANALOGICA DESTRA","CONTROLLO VISUALE"},{"TASTO SELECT","TASTO MAP"},{"TASTO START","TASTO PAUSE"},{"PREMI R3","TOCCA CENTER CAMERA"},
  {"JOYSTICK ANALOGIQUE GAUCHE","JOYSTICK GAUCHE"},{"JOYSTICK ANALOGIQUE DROIT","COMMANDE CAMERA"},{"TOUCHE SELECT","TOUCHE MAP"},{"TOUCHE R3","TOUCHE CENTER CAMERA"},
  {"LINKER ANALOG-STICK","LINKER JOYSTICK"},{"LINKEN ANALOG-STICK","LINKEN JOYSTICK"},{"RECHTER ANALOG-STICK","KAMERA-STEUERUNG"},{"RECHTEN ANALOG-STICK","KAMERA-STEUERUNG"},{"SELECT-TASTE","MAP-TASTE"},{"START-TASTE","PAUSE-TASTE"},{"R3-TASTE","CENTER CAMERA-TASTE"},
  {"JOYSTICK ANAL\xD3" "GICO IZQUIERDO","JOYSTICK IZQUIERDO"},{"JOYSTICK ANAL\xD3" "GICO DERECHO","CONTROL DE CAMARA"},{"BOT\xD3" "N SELECT","BOTON MAP"},{"BOT\xD3" "N R3","BOTON CENTER CAMERA"},
  {"PRESS \"PUNCH\"","TAP \"PUNCH\""},
  {"PRESS \"KICK\"","TAP \"KICK\""},
  {"PRESS \"ACTION\"","TAP \"ACTION\""},
  {"PRESS \"PAUSE\"","TAP \"PAUSE\""},
  {"PRESS \"MAP\"","TAP \"MAP\""},
  {"PREMI \"PUNCH\"","TOCCA \"PUNCH\""},
  {"PREMI \"KICK\"","TOCCA \"KICK\""},
  {"PREMI \"ACTION\"","TOCCA \"ACTION\""},
  {"PREMI \"PAUSE\"","TOCCA \"PAUSE\""},
  {"PREMI \"MAP\"","TOCCA \"MAP\""},
  {"APPUYEZ SUR \"PUNCH\"","TOUCHEZ \"PUNCH\""},
  {"APPUYEZ SUR \"KICK\"","TOUCHEZ \"KICK\""},
  {"APPUYEZ SUR \"ACTION\"","TOUCHEZ \"ACTION\""},
  {"APPUYEZ SUR \"PAUSE\"","TOUCHEZ \"PAUSE\""},
  {"APPUYEZ SUR \"MAP\"","TOUCHEZ \"MAP\""},
  {"PULSA \"PUNCH\"","TOCA \"PUNCH\""},
  {"PULSA \"KICK\"","TOCA \"KICK\""},
  {"PULSA \"ACTION\"","TOCA \"ACTION\""},
  {"PULSA \"PAUSE\"","TOCA \"PAUSE\""},
  {"PULSA \"MAP\"","TOCA \"MAP\""},
  {"PRESS SPACE TO RESUME","TAP PAUSE TO RESUME"}
 };
 size_t pos=0,steps=0;bool changed=false;if(!in||!out||cap<2)return false;
 while(*in&&steps++<1024){const char *replacement=NULL;size_t consumed=1;
  for(size_t i=0;i<sizeof map/sizeof *map;i++)if(usm_prompt_match(in,map[i].from)){replacement=map[i].to;consumed=strlen(map[i].from);break;}
  if(replacement){size_t n=strlen(replacement);if(n>=cap-pos){out[0]=0;return false;}memcpy(out+pos,replacement,n);pos+=n;changed=true;}
  else{if(pos+1>=cap){out[0]=0;return false;}out[pos++]=*in;}
  in+=consumed;
 }
 if(*in){out[0]=0;return false;}out[pos]=0;return changed;
}


/* Only actual owner gameplay records use semantic quoted labels. Unknown text
 * receives the previous generic display rewrite, never a guessed action. */
static inline bool usm_touch_prompt_rewrite_policy(const char*in,char*out,size_t cap,bool hold){
 if(!in||!out||cap<2)return false;const USMTutorialSemantic*q=tp_lookup(in);
 if(!q)return usm_touch_prompt_rewrite_raw(in,out,cap);
 char temp[1024];size_t n=0;unsigned steps=0;
 if(q->kind==TP_WEBZIP){const char*p=tp_zip_line(q->lang);size_t z=strlen(p);if(z>=cap){out[0]=0;return false;}memcpy(out,p,z+1);return true;}
 while(*in&&steps++<1024){const char*r=NULL;size_t len=1;
  if(usm_prompt_match(in,"~crossTO")){r="\"JUMP\" TO";len=8;}
  else if(usm_prompt_match(in,"~cross")){r="\"JUMP\"";len=6;}
  else if(usm_prompt_match(in,"~circle")){r="\"ACTION\"";len=7;}
  else if(usm_prompt_match(in,"~square")){r="\"PUNCH\"";len=7;}
  else if(usm_prompt_match(in,"~triangle")){r="\"KICK\"";len=9;}
  else if(usm_prompt_match(in,"~l2")){r=tp_trigger_label(q->kind,hold,true);len=3;}
  else if(usm_prompt_match(in,"~r2")){r=tp_trigger_label(q->kind,hold,false);len=3;}
  if(r){size_t z=strlen(r);if(z>=sizeof temp-n){out[0]=0;return false;}memcpy(temp+n,r,z);n+=z;}
  else{if(n+1>=sizeof temp){out[0]=0;return false;}temp[n++]=*in;}in+=len;
 }
 if(*in||n>=cap){out[0]=0;return false;}temp[n]=0;
 char final[1024];if(usm_touch_prompt_rewrite_raw(temp,final,sizeof final)){size_t z=strlen(final);if(z>=cap){out[0]=0;return false;}memcpy(out,final,z+1);}
 else memcpy(out,temp,n+1);
 return true;
}
static inline bool usm_touch_prompt_rewrite(const char*in,char*out,size_t cap){return usm_touch_prompt_rewrite_policy(in,out,cap,true);}
