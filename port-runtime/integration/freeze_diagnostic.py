"""Bounded private session diagnostics, without turning on verbose draw logging."""

def replace(s, a, b):
    assert s.count(a) == 1, (a, s.count(a))
    return s.replace(a,b)

def platform(s):
    s = replace(s, 'static FILE* s_lf;', '''static FILE* s_lf;
static FILE* s_diag;
static size_t s_diag_bytes;
#define USM_DIAG_LIMIT 262144u
/* Preserve one earlier run. The save path wrappers map these to App Support. */
static void diagnostic_begin(void) {
    rename(USM_DIR "diagnostic.txt",USM_DIR "diagnostic-previous.txt");
    rename(USM_DIR "diagnostic-stall.txt",USM_DIR "diagnostic-stall-previous.txt");
    s_diag=fopen(USM_DIR "diagnostic.txt","w");
    s_diag_bytes=0;
}
static void diagnostic_line(const char*line) {
    if(s_diag) {
        size_t n=strlen(line),remaining=USM_DIAG_LIMIT-s_diag_bytes;
        if(n<=remaining){s_diag_bytes+=fwrite(line,1,n,s_diag);fflush(s_diag);}
    }
    if(!strncmp(line,"gl: no Present",14)||!strncmp(line,"CRASH:",6)) {
        FILE*f=fopen(USM_DIR "diagnostic-stall.txt","w");
        if(f){fputs(line,f);fclose(f);}
    }
}''')
    s = replace(s, 'pthread_mutex_lock(&s_log_mu);\n    if (!s_opts_ready)', 'pthread_mutex_lock(&s_log_mu);\n    diagnostic_line(line);\n    if (!s_opts_ready)')
    s = replace(s, '    vfprintf(stderr,fmt,ap);\n    va_end(ap);\n}\nvoid rc_log', '''    char line[2048];vsnprintf(line,sizeof line,fmt,ap);
    va_end(ap);vlog("CRASH: %s",line);
}
void rc_log''')
    return replace(s, '    mkdirs(g_save_dir);', '    mkdirs(g_save_dir);\n    diagnostic_begin();\n    vlog("diagnostic: boot start\\n");')

def renderer(s):
    s=replace(s,'#include <pthread.h>','#include <pthread.h>\n#include <stdatomic.h>')
    s=replace(s,'static volatile int g_rcmd','static _Atomic int g_rcmd')
    s=replace(s,'static volatile uint32_t g_jobs, g_presents, g_in_flush;','static _Atomic uint32_t g_jobs, g_presents, g_in_flush;')
    s=replace(s,'g_in_flush = 0, g_jobs++;','g_in_flush = 0; g_jobs++;')
    # Limit the insertion to the watchdog's sleep, not any other thread.
    i=s.index('static void* watchdog('); j=s.index('if (log_on()) pthread_create(&w, NULL, watchdog, NULL), pthread_detach(w);',i)
    prefix=s[:i];mid=s[i:j];tail=s[j:]
    mid=replace(mid,'svcSleepThread(1000000000ull);','svcSleepThread(1000000000ull);\n        if (usm_android_paused()) { last=g_presents;quiet=0;continue; }')
    tail=replace(tail,'if (log_on()) pthread_create(&w, NULL, watchdog, NULL), pthread_detach(w);','if (!pthread_create(&w,NULL,watchdog,NULL)) pthread_detach(w);')
    return prefix+mid+tail
