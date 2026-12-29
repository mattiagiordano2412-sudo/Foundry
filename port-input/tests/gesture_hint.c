#include "pad.h"
#include "qte_prompt_catalog.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 size_t n=sizeof usm_qte_texts/sizeof *usm_qte_texts;
 unsigned gestures=0;for(size_t i=0;i<n;i++){const USMQTEText*q=&usm_qte_texts[i];assert(q->gesture>=1&&q->gesture<=7);gestures|=1u<<q->gesture;for(size_t j=0;j<i;j++)assert(q->hash!=usm_qte_texts[j].hash||q->size!=usm_qte_texts[j].size);}
 assert(!usm_qte_lookup("unknown prompt"));assert(!usm_qte_lookup(NULL));
 usm_pad_reset();usm_pad_context_scene(false,false);uint64_t t=1000000000ull;
 assert(!usm_pad_gesture_hint_at(t));usm_pad_note_gesture_hint(2,t);assert(usm_pad_gesture_hint_at(t)==2);assert(!usm_pad_gesture_hint_at(t+650000000ull));
 for(int i=1;i<=9;i++)usm_pad_note_gesture_hint(2,t+500000000ull*i);
 assert(!usm_pad_gesture_hint_at(t+4500000000ull));usm_pad_note_gesture_hint(3,t+4500000001ull);assert(usm_pad_gesture_hint_at(t+4500000001ull)==3);
 usm_pad_context_scene(true,false);assert(!usm_pad_gesture_hint_at(t+4500000002ull));usm_pad_context_scene(false,false);assert(!usm_pad_gesture_hint_at(t+4500000003ull));
 printf("%zu unique localized strings; gesture bitmask %x; expiry and context transitions passed\n",n,gestures);return 0;
}
