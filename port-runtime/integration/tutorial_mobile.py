"""Rewrite actual original stored console shortcuts at both text lookup and final font layout."""
def transform(s):
 s=s.replace('#include "usm_android.h"','#include "usm_android.h"\n#include "tutorial_prompts.h"',1)
 a=s.index('void f_779570(Ctx* c) {');b=s.index('void f_81c580(Ctx* c)',a)
 s=s[:a]+'''/* The original PC data also contains literal console markup, not just dynamic bindings.
   Store display-only replacements in bounded guest buffers; never alter the source pack. */
static uint32_t mobile_prompt_pointer(uint32_t text) {
    if(!text)return text;
    char rewritten[1024];if(!usm_touch_prompt_rewrite((const char*)H(text),rewritten,sizeof rewritten))return text;
    static struct { uint32_t source, copy; } cache[1024];static unsigned count;
    static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;pthread_mutex_lock(&lock);
    for(unsigned i=0;i<count;i++)if(cache[i].source==text&&!strcmp((const char*)H(cache[i].copy),rewritten)){uint32_t result=cache[i].copy;pthread_mutex_unlock(&lock);return result;}
    if(count==1024){pthread_mutex_unlock(&lock);return text;} /* never overwrite retained game string pointers */
    unsigned id=count++;cache[id].source=text;cache[id].copy=G(guest_alloc(strlen(rewritten)+1));
    memcpy(H(cache[id].copy),rewritten,strlen(rewritten)+1);uint32_t result=cache[id].copy;pthread_mutex_unlock(&lock);return result;
}
void f_779570(Ctx* c) {
    uint32_t sp=c->esp,text=ARG(8),mapped=mobile_prompt_pointer(text);
    if(mapped!=text)ST32(sp+4*8,mapped);
    fo_779570(c);
    if(mapped!=text)ST32(sp+4*8,text);
}

'''+s[b:]
 old='    fo_81c580(c);\n}';assert s.count(old)==1;s=s.replace(old,'    fo_81c580(c);\n    c->eax=mobile_prompt_pointer(c->eax);\n}')
 return s
