"""Preserve PE metadata for translated CRT header reads; bounds and visible trap reporting."""
def transform(s):
 def rep(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a,s.count(a));s=s.replace(a,b)
 rep('    memset(image, 0, IMAGE_SIZE);','''    memset(image, 0, IMAGE_SIZE);
    // The guest CRT inspects its own MZ/PE headers. The user file stays byte-for-byte unchanged.
    uint32_t headers=*(uint32_t*)(file+pe+24+60);
    if(!headers||headers>IMAGE_SIZE||headers>(uint32_t)sz){free(file);return 0;}
    memcpy(image,file,headers);''')
 rep('        memcpy(image + va, file + off, raw < vsz ? raw : vsz);','''        uint32_t count=raw<vsz?raw:vsz;
        if(va>IMAGE_SIZE||vsz>IMAGE_SIZE-va||off>(uint32_t)sz||count>(uint32_t)sz-off){free(file);return 0;}
        memcpy(image+va,file+off,count);''')
 rep('void fatal(const char*msg){vcrash("FATAL: %s\\n",msg);terminate_thread(msg);}','''void fatal(const char*msg){vcrash("FATAL: %s\\n",msg);terminate_thread(msg);}
// Do not pretend untranslated instructions succeeded; surface exact guest PC on iPhone.
static void usm_guest_trap(uint32_t address){char reason[128];snprintf(reason,sizeof reason,"Game stopped at guest address 0x%08x. Reopen the app.",address);fatal(reason);}''')
 rep('    uint32_t entry = load_exe();','    rc_on_trap=usm_guest_trap;\n    uint32_t entry = load_exe();')
 return s

def transform_save(s):
 old='    c->eax = rmdir(p) == 0;';assert s.count(old)==1
 # The guest can only remove an empty directory under its own writable save tree.
 return s.replace(old,'''    struct stat st;size_t n=strlen(p);
    c->eax = n>6 && !strncmp(p,"save:/",6) && !strstr(p,"..") && !stat(p,&st) && S_ISDIR(st.st_mode) && remove(p)==0;''')
