#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
/* Exact per-language original gameplay prompt lookup, never infer from a word
 * such as SWING or ZIP in arbitrary prose. All strings remain in owner's pack. */
enum {TP_BASIC=1,TP_SWING,TP_WEBZIP,TP_WEB,TP_HANG,TP_FEED,TP_LEAP,TP_VENOM_PAIR,TP_ALTERNATE};
typedef struct{uint64_t hash;uint16_t size;uint8_t kind,lang;} USMTutorialSemantic;
static const USMTutorialSemantic tp_catalog[]={
#include "tutorial_semantic.inc"
};
static inline const USMTutorialSemantic*tp_lookup(const char*s){
 if(!s)return NULL;uint64_t h=UINT64_C(14695981039346656037);size_t n=0;
 while(n<512&&s[n])h=(h^(unsigned char)s[n++])*UINT64_C(1099511628211);if(!n||n==512)return NULL;
 size_t lo=0,hi=sizeof tp_catalog/sizeof *tp_catalog;while(lo<hi){size_t m=lo+(hi-lo)/2;if(tp_catalog[m].hash<h)lo=m+1;else hi=m;}
 if(lo<sizeof tp_catalog/sizeof *tp_catalog&&tp_catalog[lo].hash==h&&tp_catalog[lo].size==n)return &tp_catalog[lo];return NULL;
}
static inline const char*tp_zip_line(unsigned lang){static const char*const text[]={
 "TAP \"WEBZIP\" TO WEB ZIP!","TOCCA \"WEBZIP\" PER LA RAGNATELA VELOCE!","TOUCHE \"WEBZIP\" POUR LANCER LA TOILE !","TIPPE \"WEBZIP\" F\xDC" "R DEN NETZSCHUSS!","TOCA \"WEBZIP\" PARA LANZAR LA TELARA\xD1" "A!"};return lang<5?text[lang]:text[0];}
/* Label semantics map the original trigger to the actual visible control. A
 * modified hold policy may restore the separate SWING control on next launch. */
static inline const char*tp_trigger_label(unsigned kind,bool hold,bool left){
 if(kind==TP_SWING&&!left)return hold?"\"JUMP\"":"\"SWING\"";
 if(kind==TP_HANG)return "\"WEB\""; /* French original typo R2: same actual L2+Jump action as other languages */
 if(kind==TP_WEB&&left)return "\"WEB\"";
 if((kind==TP_FEED||kind==TP_VENOM_PAIR)&&left)return "\"FEED\"";
 if((kind==TP_LEAP||kind==TP_VENOM_PAIR)&&!left)return "\"LEAP\"";
 return left?"\"ZIP\"":"\"SWING\"";
}
