"""Rewrite actual original stored console shortcuts at both text lookup and final font layout."""
def transform(s):
 s=s.replace('#include "usm_android.h"','#include "usm_android.h"\n#include "tutorial_prompts.h"\n#include "touch_context.h"\n#include "qte_prompt_catalog.h"',1)
 a=s.index('void f_779570(Ctx* c) {');b=s.index('void f_81c580(Ctx* c)',a)
 s=s[:a]+'''/* The original PC data also contains literal console markup, not just dynamic bindings.
   Store display-only replacements in bounded guest buffers; never alter the source pack. */
static struct { uint32_t source, copy, mask, gesture; } mobile_prompt_cache[1024];
static unsigned mobile_prompt_count;
static struct { uint32_t copy, mask, gesture; } mobile_prompt_masks[2048];
static unsigned mobile_prompt_bucket(uint32_t p){return ((p>>4)^(p>>11))&2047u;}
static pthread_mutex_t mobile_prompt_lock=PTHREAD_MUTEX_INITIALIZER;
static uint32_t mobile_prompt_pointer(uint32_t text) {
    if(!text)return text;
    char rewritten[1024];if(!usm_touch_prompt_rewrite((const char*)H(text),rewritten,sizeof rewritten))return text;
    pthread_mutex_lock(&mobile_prompt_lock);
    for(unsigned i=0;i<mobile_prompt_count;i++)if(mobile_prompt_cache[i].source==text&&!strcmp((const char*)H(mobile_prompt_cache[i].copy),rewritten)){uint32_t result=mobile_prompt_cache[i].copy;pthread_mutex_unlock(&mobile_prompt_lock);return result;}
    if(mobile_prompt_count==1024){pthread_mutex_unlock(&mobile_prompt_lock);return text;} /* never overwrite retained game string pointers */
    unsigned id=mobile_prompt_count++;mobile_prompt_cache[id].source=text;
    mobile_prompt_cache[id].mask=usm_touch_prompt_mask((const char*)H(text));
    const USMQTEText* q=usm_qte_lookup((const char*)H(text));
    mobile_prompt_cache[id].gesture=q?q->gesture:0;
    mobile_prompt_cache[id].copy=G(guest_alloc(strlen(rewritten)+1));
    memcpy(H(mobile_prompt_cache[id].copy),rewritten,strlen(rewritten)+1);uint32_t result=mobile_prompt_cache[id].copy;
    if(mobile_prompt_cache[id].mask||mobile_prompt_cache[id].gesture){unsigned h=mobile_prompt_bucket(result);while(mobile_prompt_masks[h].copy)h=(h+1)&2047u;mobile_prompt_masks[h].copy=result;mobile_prompt_masks[h].mask=mobile_prompt_cache[id].mask;mobile_prompt_masks[h].gesture=mobile_prompt_cache[id].gesture;}
    pthread_mutex_unlock(&mobile_prompt_lock);return result;
}
static uint32_t mobile_prompt_actions(uint32_t text) {
    if(!text)return 0;
    uint32_t mask=usm_touch_prompt_mask((const char*)H(text));
    if(mask)return mask;
    /* The lookup hook may already have returned a rewritten string to the renderer. */
    pthread_mutex_lock(&mobile_prompt_lock);
    for(unsigned h=mobile_prompt_bucket(text);mobile_prompt_masks[h].copy;h=(h+1)&2047u)if(mobile_prompt_masks[h].copy==text){mask=mobile_prompt_masks[h].mask;break;}
    pthread_mutex_unlock(&mobile_prompt_lock);
    return mask;
}
static unsigned mobile_prompt_gesture(uint32_t text){
    if(!text)return 0;
    const USMQTEText*q=usm_qte_lookup((const char*)H(text));if(q)return q->gesture;
    unsigned gesture=0;pthread_mutex_lock(&mobile_prompt_lock);
    for(unsigned h=mobile_prompt_bucket(text);mobile_prompt_masks[h].copy;h=(h+1)&2047u)if(mobile_prompt_masks[h].copy==text){gesture=mobile_prompt_masks[h].gesture;break;}
    pthread_mutex_unlock(&mobile_prompt_lock);return gesture;
}
void f_779570(Ctx* c) {
    uint32_t sp=c->esp,text=ARG(8),mapped=mobile_prompt_pointer(text);
    if(text){uint64_t t=usm_now_ns();usm_pad_note_prompt(mobile_prompt_actions(text),t);usm_pad_note_gesture_hint(mobile_prompt_gesture(text),t);}
    if(mapped!=text)ST32(sp+4*8,mapped);
    fo_779570(c);
    if(mapped!=text)ST32(sp+4*8,text);
}

'''+s[b:]
 old='    fo_81c580(c);\n}';assert s.count(old)==1;s=s.replace(old,'    fo_81c580(c);\n    c->eax=mobile_prompt_pointer(c->eax);\n}')
 return s

