#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
/* Exact per-language hashes generated from the owner's localized pack strings.
   These visual cues never decide success, physics, or replace original gameplay. */
enum {USM_HINT_NONE=0,USM_HINT_RAPID=1,USM_HINT_HOLD_JUMP=2,USM_HINT_HOLD_ZIP=3,USM_HINT_HOLD_SWING=4,USM_HINT_SWIPE_MOVE=5,USM_HINT_DRAG_ATTACK=6,USM_HINT_DOUBLE_ACTION=7};
typedef struct{uint32_t hash;uint16_t size;uint8_t gesture;const char *rewrite;} USMQTEText;
static const USMQTEText usm_qte_texts[]={
#include "qte_prompt_catalog.inc"
};
static inline const USMQTEText *usm_qte_lookup(const char*s){if(!s)return NULL;uint32_t h=2166136261u;size_t n=0;while(n<512&&s[n])h=(h^(unsigned char)s[n++])*16777619u;if(n==512)return NULL;size_t lo=0,hi=sizeof usm_qte_texts/sizeof *usm_qte_texts;while(lo<hi){size_t m=lo+(hi-lo)/2;const USMQTEText*q=&usm_qte_texts[m];if(q->hash<h||(q->hash==h&&q->size<n))lo=m+1;else hi=m;}if(lo<sizeof usm_qte_texts/sizeof *usm_qte_texts&&usm_qte_texts[lo].hash==h&&usm_qte_texts[lo].size==n)return &usm_qte_texts[lo];return NULL;}
