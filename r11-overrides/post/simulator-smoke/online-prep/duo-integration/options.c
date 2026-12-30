#include "freeroam_session_mode.h"
#include "pad.h"
#ifdef USM_UPDATE_ENABLED
#include "update_store.h"
#else
#define usm_patch_value(id,fallback) (fallback)
#endif
/* In-game Options Menu for Ultimate Spider-Man on Android.
   Accessible by pressing Minus (-) in-game. Provides granular controls over graphics,
   controls, performance, QoL, system, and debug settings. */
#include <math.h>
#include "options_menu.h"
#include "quality_profile.h"
#include <stdatomic.h>
#include <errno.h>
#include "pad.h"
#include "menu_layout.h"
#include "menu_policy.h"
#ifdef USM_UPDATE_ENABLED
#include "ui_graph.h"
static USMGraphState g_graph;
extern char g_lang_letter;
static bool graph_native_supported(const USMGraph*g){if(!g)return false;for(unsigned i=0;i<g->pages;i++)if(g->page[i].surface==USM_GRAPH_SETTINGS)for(unsigned j=0;j<g->page[i].count;j++)if(g->node[g->page[i].first+j].asset>=10)return false;return true;}
#endif
#include <glad/glad.h>
#include "android_compat.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "menu_font.h"
#include "usm_android.h"

static int g_open = 0;
static int g_tab = 0;
static int g_row = 0;
static int g_scroll_top=0;
#define VISIBLE_TABS USM_MENU_TABS
static int menu_confirm = -1;

extern int cull_enabled(void);   /* gl.c: culling.txt, switchable while the game runs */
extern void cull_set(int on);
#define CULL_ROW 5               /* s_perf_rows[]: "Enable Culling" */
#define ANIM_ROW 6               /* s_perf_rows[]: "Distant characters" (native.c anim_half.txt) */
#define SMOKE_ROW 7              /* s_perf_rows[]: "Smoke & fire detail" (native.c smoke.txt) */
extern float anim_half_get(void);
extern void anim_half_set(float metres);
extern int smoke_get(void);
extern void smoke_set(int step);
static const float kAnimM[4] = {0.f, 8.f, 12.f, 20.f};  /* the row's choices, metres; 0 = full rate everywhere */
static int s_anim_last = 1, s_smoke_last = 2;            /* the choices the files were last set to (or read as) */

enum { TAB_GRAPHICS, TAB_CONTROLS, TAB_PERF, TAB_QOL, TAB_SYSTEM, TAB_DEBUG, NUM_TABS };
static const char* kTabNames[NUM_TABS] = {
    "Graphics", "Touch", "Perf.", "Extras", "System", "Debug"
};

typedef struct {
    const char* name;
    int cur;
    int num_opts;
    const char* opts[8];
    const char* help;
} MenuRow;

static MenuRow s_graphics_rows[] = {
    {"View distance", 5, 6, {"80 m", "100 m", "120 m", "150 m", "200 m", "Max"}, "City view distance before fog"},
    {"Far city fog", 1, 2, {"Off", "On"}, "Show distance fog over Manhattan"},
    {"Texture quality", 0, 4, {"Full", "High (1024)", "Medium (512)", "Low (256)"}, "Save + restart. Smaller textures reduce memory use."},
    {"Render scale", 0, 6, {"100%", "90%", "80%", "70%", "60%", "50%"}, "Live. 50% means one quarter of the pixels."},
    {"Anti-aliasing", 0, 4, {"Off", "Low", "Medium", "Ultra"}, "Removes pixelated edges and jaggies from character and city"},
    {"Upscale / sharp", 0, 3, {"Bilinear", "Mild sharp", "Strong sharp"}, "Contrast sharpening before bilinear upscale; not FSR."},
    {"Anisotropic filter", 2, 5, {"Off", "2x", "4x", "8x", "16x"}, "Sharper roads and walls seen at an angle"},
    {"GPU capabilities", 0, 2, {"Safe", "High (Test)"}, "Save + restart. High is experimental; effects may be missing."},
    {"Detailed shadows", 0, 2, {"Off", "On"}, "Save + restart. Original detailed shadows, experimental."},
    {"Chrome reflections", 0, 2, {"Off", "On"}, "Save + restart. Original reflections, experimental."},
    {"Internal resolution", USM_QUALITY_DEFAULT, 3, {"Balanced", "HD", "Max"}, "Save + restart. HD default; Balanced saves GPU work."},
    {"Visual style", 1, 4, {"Original", "Restored", "Comic", "HD Signs"}, "Restored UI + sharper city signs. Save + restart; memory-bounded."},
    {"Color grade", 0, 4, {"Off", "Comic", "City lights", "Neon NY"}, "Save + restart. City lights with colorful signs."}
};

/* New mobile settings are a strict, bounded appendix to the existing settings.ini. */
#define MOBILE_RES_ROW 10
#define MOBILE_STYLE_ROW 11
#define MOBILE_GRADE_ROW 12
static const char* const mobile_keys[3]={"mobile_resolution","visual_preset","color_grade"};
static const int mobile_max[3]={2,3,3},mobile_default[3]={USM_QUALITY_DEFAULT,1,0};
static int parse_mobile_option(const char*line,int*idx,int*value){
    for(int k=0;k<3;k++){
        size_t n=strlen(mobile_keys[k]);
        if(strncmp(line,mobile_keys[k],n)||line[n]!='=')continue;
        const char*p=line+n+1;char*end=NULL;
        while(*p==' '||*p=='\t')p++;
        if(*p<'0'||*p>'9')return 0;
        errno=0;long v=strtol(p,&end,10);
        if(errno||end==p||v<0||v>mobile_max[k])return 0;
        while(*end==' '||*end=='\t'||*end=='\r'||*end=='\n')end++;
        if(*end)return 0;
        *idx=k;*value=(int)v;return 1;
    }return 0;
}
int options_startup_mobile_value(const char*key){
    if(!key)return -1;
    int k=0;while(k<3&&strcmp(key,mobile_keys[k]))k++;
    if(k==3)return -1;
    int result=mobile_default[k];FILE*f=fopen(USM_DIR "settings.ini","r");
    if(!f)f=fopen("romfs:/settings.ini","r");
    if(f){char line[128];while(fgets(line,sizeof line,f)){int idx,v;if(parse_mobile_option(line,&idx,&v)&&idx==k)result=v;}fclose(f);}
    return result;
}
/* Called by renderer as a saved-restart option. Cache once, not file I/O per frame. */
int options_get_color_grade(void){
    static _Atomic int stored=-1;int v=atomic_load(&stored);
    if(v<0){v=options_startup_mobile_value("color_grade");int expected=-1;atomic_compare_exchange_strong(&stored,&expected,v);v=atomic_load(&stored);}
    return usm_patch_value(USM_PATCH_COLOR_GRADE,v>=0&&v<=3?v:0);
}

#define FREE_FRAMING_ROW 5
static _Atomic int free_framing_choice=1;
static MenuRow s_controls_rows[] = {
    {"Invert camera X", 0, 2, {"Normal", "Inverted"}, "Horizontal camera rotation"},
    {"Invert camera Y", 0, 2, {"Normal", "Inverted"}, "Vertical camera pitch"},
    {"Camera sensitivity", 2, 5, {"0.5x", "0.75x", "1.0x", "1.25x", "1.5x"}, "Right-side drag sensitivity"},
    {"Touch haptics", 1, 2, {"Off", "On"}, "Light feedback when pressing action buttons"},
    {"Swap confirm/cancel", 0, 2, {"Default", "Swapped"}, "Swap A and B button functions"},
    {"Free Roam framing",1,2,{"Original","Closer"},"10% closer view when roaming; stock for scripted cameras."},
    {"Touch controls",0,1,{"Mobile layout"},"Drag left to move, right to look."},
    {"Jump",0,1,{"Up arrow"},"Jump and release web swing"},
    {"Action",0,1,{"Hand tap"},"Interact, wall crawl, cancel"},
    {"Punch",0,1,{"Hand icon"},"Light attack combos"},
    {"Kick",0,1,{"Kick icon"},"Heavy attack combos"},
    {"Web Zip",0,1,{"Lightning"},"Web or feed. Hold ZIP + SWING to zip."},
    {"Web Swing",0,1,{"Web line"},"Swing or shoot web"},
    {"Pause",0,1,{"Pause icon"},"Original game pause menu"},
    {"Map",0,1,{"Map icon"},"In-game city map"},
    {"Center camera",0,1,{"Target icon"},"Reset camera behind Spider-Man"},
    {"Mobile settings",0,1,{"Gear icon"},"Open this touch settings menu"}
};

static MenuRow s_perf_rows[] = {
    {"Frame rate cap", 1, 4, {"20 FPS", "30 FPS", "60 Interp.", "60 Native"}, "30 recommended. Both 60 modes experimental."},
    {"Legacy frame generation", 0, 1, {"Off"}, "Old +10 mode removed; it displayed frames out of order."},
    {"Display sync (VSync)", 1, 2, {"Off", "On"}, "Synchronize frame presentation"},
    {"FPS Counter", 0, 2, {"Hidden", "Visible"}, "On-screen frame rate overlay"},
    {"Pedestrian & Traffic", 4, 6, {"None", "Very Low", "Medium (Vita)", "High", "Full", "Busy (Adaptive)"}, "Busy: next Free Roam entry; falls back under frame pressure."},
    {"Enable Culling", 0, 2, {"Off", "On"}, "Skips hidden and tiny draws for performance."},
    {"Distant characters", 0, 4, {"Full rate", "Past 8 m", "Past 12 m", "Past 20 m"}, "Far characters animate every other tick."},
    {"Smoke & fire detail", 0, 4, {"Full", "Half", "Third", "Quarter"}, "Lowers smoke and fire detail to reduce load."}
};

static MenuRow s_qol_rows[] = {
    {"Skip intro movies", 0, 2, {"Off", "On"}, "Skip the four startup logo movies."}
};

static MenuRow s_system_rows[] = {
    {"Save settings", 0, 1, {"Save"}, "Save current options to settings.ini"},
    {"Reset defaults", 0, 1, {"Reset"}, "Restore original factory defaults"},
    {"Quit Game", 0, 1, {"Exit"}, "Cleanly save and exit the game"}
};

static MenuRow s_debug_rows[] = {
    {"Write session log.txt", 0, 2, {"Off", "On"}, "Also write the log to log.txt in the save folder (slower)"},
    {"Available RAM", 0, 1, {"(reading...)"}, "Free memory on this device, read when the menu opens"}
};

static MenuRow* s_tab_rows[NUM_TABS] = {
    s_graphics_rows, s_controls_rows, s_perf_rows, s_qol_rows, s_system_rows, s_debug_rows
};

static int s_tab_counts[NUM_TABS] = {
    (int)(sizeof(s_graphics_rows)/sizeof(s_graphics_rows[0])),
    (int)(sizeof(s_controls_rows)/sizeof(s_controls_rows[0])),
    (int)(sizeof(s_perf_rows)/sizeof(s_perf_rows[0])),
    (int)(sizeof(s_qol_rows)/sizeof(s_qol_rows[0])),
    (int)(sizeof(s_system_rows)/sizeof(s_system_rows[0])),
    (int)(sizeof(s_debug_rows)/sizeof(s_debug_rows[0]))
};

/* Presentation adapter: graphics internals remain stable for original getters
 * and settings.ini. Only two audited combinations are exposed to mobile. */
static MenuRow s_graphics_preset={"Graphics preset",1,2,{"Balanced","Best mix"},"Balanced prioritizes smoothness. Best mix retains sharper visual detail. Save + restart."};
static int menu_count(int tab){return tab==TAB_GRAPHICS?1:s_tab_counts[tab];}
static MenuRow*menu_rows(int tab){if(tab==TAB_GRAPHICS){s_graphics_preset.cur=s_graphics_rows[MOBILE_RES_ROW].cur!=0;return &s_graphics_preset;}return s_tab_rows[tab];}
static void apply_graphics_preset(int value){
 bool high=value!=0;
 s_graphics_rows[0].cur=high?5:3; /* Max / 150m */
 s_graphics_rows[1].cur=1;       /* original fog */
 s_graphics_rows[2].cur=high?0:1; /* Full / 1024 cap */
 s_graphics_rows[3].cur=high?0:1; /* 100% / 90% */
 s_graphics_rows[4].cur=high?1:0; /* mild FXAA, no experimental effects */
 s_graphics_rows[5].cur=high?1:0;
 s_graphics_rows[6].cur=high?2:1;
 s_graphics_rows[7].cur=s_graphics_rows[8].cur=s_graphics_rows[9].cur=0;
 s_graphics_rows[MOBILE_RES_ROW].cur=high?1:0;
 s_graphics_preset.cur=high;
}
static uint32_t s_status_timer = 0;
static const char* s_status_msg = NULL;

static void refresh_ram_row(void);
int options_menu_is_open(void) { return g_open; }
static _Atomic bool native_controls_request;
void options_menu_open_touch_controls(void){
    atomic_store(&native_controls_request,true);
}
void options_menu_service_native_request(void){
    extern bool usm_pc_options_visual_active(void);
    if(!atomic_exchange(&native_controls_request,false)||g_open||!usm_pc_options_visual_active())return;
    g_tab=TAB_CONTROLS;g_row=0;g_scroll_top=0;menu_confirm=-1;g_open=1;
    usm_pad_menu_set_open(true);refresh_ram_row();
    vlog("[MOBILE MENU] native controls opened\n");
}
void options_menu_toggle(void) {
    g_open = !g_open;
#ifdef USM_UPDATE_ENABLED
    g_graph.page=0;if(g_open){const USMGraph*g=usm_patch_ui_graph();if(graph_native_supported(g))usm_graph_open(g,USM_GRAPH_SETTINGS,&g_graph);}
#endif
    menu_confirm=-1;
    usm_pad_menu_set_open(g_open!=0);
    if(g_open){const USMUIDesign*p=usm_menu_design();if(p){g_tab=p->home;g_row=0;g_scroll_top=0;}refresh_ram_row();}
    vlog("options_menu: toggle called, now g_open = %d\n", g_open);
}

float options_get_density(void) {
    static const float d[] = {0.0f, 0.2f, 0.5f, 0.8f, 1.0f, 1.0f};
    int idx = s_perf_rows[4].cur;
    if (idx < 0 || idx >= 6) idx = 2;
    return d[idx];
}

bool options_crowd_busy(void){return s_perf_rows[4].cur==5;}

void options_menu_cleanup(void) {}  /* nothing to restore: there are no clocks to drive on Android */

static const float kViewDist[] = {80.0f, 100.0f, 120.0f, 150.0f, 200.0f, 1000.0f};

/* the draw distance in view-depth metres; 0 = "Far city fog" Off: no fog and no draw-distance culling (everything the
   game builds is drawn) */
float options_get_view_distance(void) {
    if (s_graphics_rows[1].cur == 0) return 0.0f;
    int idx = s_graphics_rows[0].cur;
    if (idx < 0 || idx >= 6) idx = 5;
    return kViewDist[idx];
}

/* The same value read straight from settings.ini (view_dist / fog), for code that runs before options_menu_init()
   (the registry's Settings\Distance, shims_misc.c). Max when there is no file. */
float options_startup_view_distance(void) {
    int idx = 5, fog = 1, v;
    FILE* f = fopen(USM_DIR "settings.ini", "r");
    if (!f) f = fopen("romfs:/settings.ini", "r");
    if (f) {
        char line[128];
        while (fgets(line, sizeof line, f)) {
            if (sscanf(line, "view_dist=%d", &v) == 1) { if (v >= 0 && v < 6) idx = v; }
            else if (sscanf(line, "fog=%d", &v) == 1) fog = v != 0;
        }
        fclose(f);
    }
    return fog ? kViewDist[idx] : 0.0f;
}

/* a 0/1 key of settings.ini read at startup; -1 when the file or the key is missing (the game keeps its own value) */
int options_startup_flag(const char* key) {
    int res = -1;
    FILE* f = fopen(USM_DIR "settings.ini", "r");
    if (!f) f = fopen("romfs:/settings.ini", "r");
    if (f) {
        char line[128], fmt[32];
        int v;
        snprintf(fmt, sizeof fmt, "%s=%%d", key);
        while (fgets(line, sizeof line, f))
            if (sscanf(line, fmt, &v) == 1) res = v == 1;
        fclose(f);
    }
    return res;
}

/* the texture size cap for gl.c (texture_max.txt overrides it): 0 = full size */
int options_get_tex_cap(void) {
    static const int c[] = {0, 1024, 512, 256};
    int idx = s_graphics_rows[2].cur;
    return idx >= 0 && idx < 4 ? c[idx] : 0;
}

int options_get_aniso(void) {
    static const int a[] = {1, 2, 4, 8, 16};
    int idx = s_graphics_rows[6].cur;
    return idx >= 0 && idx < 5 ? a[idx] : 4;
}

/* "GPU capabilities" straight from settings.ini: the D3D device caps are read when the device is created, before the menu exists */
int options_startup_hq_caps(void) {
    static int hq = -1;
    if (hq < 0) {
        hq = 0;
        FILE* f = fopen(USM_DIR "settings.ini", "r");
        if (!f) f = fopen("romfs:/settings.ini", "r");
        if (f) {
            char line[128];
            int v;
            while (fgets(line, sizeof line, f))
                if (sscanf(line, "hq_caps=%d", &v) == 1) hq = v == 1;
            fclose(f);
        }
    }
    return hq;
}

int options_get_fps_cap(void) {return usm_fps_mode_cap(s_perf_rows[0].cur);}
int options_fps_native(void) {return usm_fps_mode_native(s_perf_rows[0].cur);}
int options_get_frame_gen(void) {return usm_fps_mode_interp(s_perf_rows[0].cur);}

/* "Render scale": percent of the launcher's Internal resolution per side (gl.c resizes the window buffer live) */
int options_get_render_scale(void) {
    static const int pct[] = {100, 90, 80, 70, 60, 50};
    int idx = s_graphics_rows[3].cur;
    return idx >= 0 && idx < 6 ? pct[idx] : 100;
}

int options_get_vsync(void) {
    int idx = s_perf_rows[2].cur;
    return (idx == 1);
}

int options_show_fps(void) {
    int idx = s_perf_rows[3].cur;
    return (idx == 1);
}

int options_get_fxaa(void) {
    return s_graphics_rows[4].cur;
}

int options_get_sharpen(void) {
    return s_graphics_rows[5].cur;
}

int options_get_skip_intro(void) { return s_qol_rows[0].cur == 1; }
int options_get_log(void) { return s_debug_rows[0].cur == 1; }

/* the "Available RAM" row: MemAvailable from /proc/meminfo, read each time the menu opens */
static char s_ram_text[48];
static void refresh_ram_row(void) {
    FILE* f = fopen("/proc/meminfo", "r");
    unsigned long kb = 0;
    if (f) {
        char line[96];
        while (fgets(line, sizeof line, f))
            if (sscanf(line, "MemAvailable: %lu kB", &kb) == 1) break;
        fclose(f);
    }
    if (kb) snprintf(s_ram_text, sizeof s_ram_text, "%lu MB free", kb / 1024);
    else snprintf(s_ram_text, sizeof s_ram_text, "unknown");
    s_debug_rows[1].opts[0] = s_ram_text;
}

int options_get_free_framing(void) {
    if(!atomic_load(&free_framing_choice))return 100; /* explicit local Original always wins */
#ifdef USM_PATCH_CAMERA_FRAMING_AVAILABLE
    int pct=usm_patch_value(USM_PATCH_CAMERA_FRAMING,110);
    return pct>=100&&pct<=112?pct:100;
#else
    return 110;
#endif
}

int options_get_cam_invert_x(void) {
    int idx = s_controls_rows[0].cur;
    return usm_patch_value(USM_PATCH_CAMERA_X,idx==1);
}

int options_get_cam_invert_y(void) {
    int idx = s_controls_rows[1].cur;
    return usm_patch_value(USM_PATCH_CAMERA_Y,idx==1);
}

float options_get_sensitivity(void) {
    static const float s[] = {0.5f, 0.75f, 1.0f, 1.25f, 1.5f};
    int idx = s_controls_rows[2].cur;
    if (idx < 0 || idx >= 5) idx = 2;
    return usm_patch_value(USM_PATCH_CAMERA_GAIN,(int)(s[idx]*100.f))/100.f;
}

int options_get_swap_ab(void) {
    int idx = s_controls_rows[4].cur;
    return (idx == 1);
}

static void reset_defaults(void) {
    s_graphics_rows[0].cur = 5; /* Max (Far City) */
    s_graphics_rows[1].cur = 1; /* On */
    s_graphics_rows[2].cur = 0; /* Full */
    s_graphics_rows[3].cur = 0; /* render scale 100% */
    s_graphics_rows[4].cur = 0; /* FXAA Off */
    s_graphics_rows[5].cur = 0; /* Bilinear */
    s_graphics_rows[6].cur = 2; /* 4x */
    s_graphics_rows[7].cur = 0; /* Safe */
    s_graphics_rows[8].cur = 0; /* shadows: the game's own setting */
    s_graphics_rows[9].cur = 0; /* chrome: the game's own setting */
    for(int k=0;k<3;k++)s_graphics_rows[MOBILE_RES_ROW+k].cur=mobile_default[k];

    s_controls_rows[0].cur = 0; /* Normal */
    s_controls_rows[1].cur = 0; /* Normal */
    s_controls_rows[2].cur = 2; /* 1.0x (Normal) */
    s_controls_rows[3].cur = 1; /* On */
    s_controls_rows[4].cur = 0; /* Off (B: Jump, A: Action) */
    s_controls_rows[FREE_FRAMING_ROW].cur = 1; /* User-requested modest closer Free Roam; Original remains selectable. */
    atomic_store(&free_framing_choice,1);

    s_perf_rows[0].cur = 1; /* stock 30 Hz until native 60 validated */
    s_perf_rows[1].cur = 0; /* Frame Gen Off */
    s_perf_rows[2].cur = 1; /* On (Double buffer) */
    s_perf_rows[3].cur = 0; /* Hidden */
    s_perf_rows[4].cur = 4; /* Full (PC) */
    s_perf_rows[CULL_ROW].cur = 0; /* Culling Off */
    s_perf_rows[ANIM_ROW].cur = 0; /* full animation */
    s_perf_rows[SMOKE_ROW].cur = 0; /* full particles */

    s_qol_rows[0].cur = 0; /* Off */

    s_system_rows[0].cur = 0;
    s_system_rows[1].cur = 0;
    s_system_rows[2].cur = 0;

    s_debug_rows[0].cur = 0; /* Off */
    s_debug_rows[1].cur = 0;
}

/* Keep the last complete options file across termination or disk-full errors.
   Same-directory rename is atomic. Never remove the old file first. */
static int config_commit(FILE*f,const char*tmp,const char*dst){
    int ok=!ferror(f);
    if(fflush(f)!=0)ok=0;
    if(ok){int rc;do{rc=fsync(fileno(f));}while(rc<0&&errno==EINTR);if(rc<0)ok=0;}
    if(fclose(f)!=0)ok=0;
    if(ok&&rename(tmp,dst)==0)return 1;
    remove(tmp);return 0;
}
static int save_settings(void) {
    /* resolution.txt belongs to the launcher (its Internal resolution, with the aspect): the menu used to overwrite it with a
       fixed 16:9 / 4:3 size that the launcher then replaced at the next start, so the row never did anything */
    FILE* f=fopen(USM_DIR "settings.ini.tmp","w");
    if(!f){vlog("options: temporary save failed\n");return 0;}
    fprintf(f, "[graphics]\nview_dist=%d\nfog=%d\ntexq=%d\nrscale=%d\nfxaa=%d\nsharpen=%d\naniso=%d\nhq_caps=%d\nshadows=%d\nchrome=%d\nmobile_resolution=%d\nvisual_preset=%d\ncolor_grade=%d\n\n",
            s_graphics_rows[0].cur, s_graphics_rows[1].cur, s_graphics_rows[2].cur, s_graphics_rows[3].cur,
            s_graphics_rows[4].cur, s_graphics_rows[5].cur, s_graphics_rows[6].cur, s_graphics_rows[7].cur, s_graphics_rows[8].cur,s_graphics_rows[9].cur,
            s_graphics_rows[MOBILE_RES_ROW].cur,s_graphics_rows[MOBILE_STYLE_ROW].cur,s_graphics_rows[MOBILE_GRADE_ROW].cur);
    fprintf(f, "[controls]\ninvert_x=%d\ninvert_y=%d\nsens=%d\nrumble=%d\nswap_ab=%d\nfree_framing=%d\n\n",
            s_controls_rows[0].cur, s_controls_rows[1].cur, s_controls_rows[2].cur, s_controls_rows[3].cur, s_controls_rows[4].cur, s_controls_rows[FREE_FRAMING_ROW].cur);
    fprintf(f, "[performance]\nfps_cap=%d\nframe_gen=%d\nvsync=%d\nshow_fps=%d\ndensity=%d\n\n",
            usm_fps_pref_save(s_perf_rows[0].cur), 0, s_perf_rows[2].cur, s_perf_rows[3].cur, s_perf_rows[4].cur);
    fprintf(f, "[qol]\nskip_intro=%d\n\n",
            s_qol_rows[0].cur);
    fprintf(f, "[debug]\nlog=%d\n",
            s_debug_rows[0].cur);
    if(!config_commit(f,USM_DIR "settings.ini.tmp",USM_DIR "settings.ini")){vlog("options: save failed; prior file kept\n");return 0;}
    fsdevCommitDevice("save");
    vlog("options: settings saved to " USM_DIR "settings.ini\n");return 1;
}

static void load_settings(void) {
    FILE* f = fopen(USM_DIR "settings.ini", "r");
    if (!f) f = fopen("romfs:/settings.ini", "r");
    if (!f) return;
    char line[128];
    while (fgets(line, sizeof line, f)) {
        int v,idx;
        if(parse_mobile_option(line,&idx,&v)){s_graphics_rows[MOBILE_RES_ROW+idx].cur=v;continue;}
        if (sscanf(line, "view_dist=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[0].num_opts) s_graphics_rows[0].cur = v;
        } else if (sscanf(line, "fog=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[1].num_opts) s_graphics_rows[1].cur = v;
        } else if (sscanf(line, "texq=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[2].num_opts) s_graphics_rows[2].cur = v;
        } else if (sscanf(line, "rscale=%d", &v) == 1) {  /* (the old "res=" key was the dead resolution row: ignored) */
            if (v >= 0 && v < s_graphics_rows[3].num_opts) s_graphics_rows[3].cur = v;
        } else if (sscanf(line, "fxaa=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[4].num_opts) s_graphics_rows[4].cur = v;
        } else if (sscanf(line, "sharpen=%d", &v) == 1) {
            if(v>=0&&v<=3)s_graphics_rows[5].cur=v==3?1:v;
        } else if (sscanf(line, "aniso=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[6].num_opts) s_graphics_rows[6].cur = v;
        } else if (sscanf(line, "hq_caps=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[7].num_opts) s_graphics_rows[7].cur = v;
        } else if (sscanf(line, "shadows=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[8].num_opts) s_graphics_rows[8].cur = v;
        } else if (sscanf(line, "chrome=%d", &v) == 1) {
            if (v >= 0 && v < s_graphics_rows[9].num_opts) s_graphics_rows[9].cur = v;
        } else if (sscanf(line, "invert_x=%d", &v) == 1) {
            if (v >= 0 && v < s_controls_rows[0].num_opts) s_controls_rows[0].cur = v;
        } else if (sscanf(line, "invert_y=%d", &v) == 1) {
            if (v >= 0 && v < s_controls_rows[1].num_opts) s_controls_rows[1].cur = v;
        } else if (sscanf(line, "sens=%d", &v) == 1) {
            if (v >= 0 && v < s_controls_rows[2].num_opts) s_controls_rows[2].cur = v;
        } else if (sscanf(line, "rumble=%d", &v) == 1) {
            if (v >= 0 && v < s_controls_rows[3].num_opts) s_controls_rows[3].cur = v;
        } else if (sscanf(line, "swap_ab=%d", &v) == 1) {
            if (v >= 0 && v < s_controls_rows[4].num_opts) s_controls_rows[4].cur = v;
        } else if (sscanf(line, "free_framing=%d", &v) == 1) {
            if(v==0||v==1)s_controls_rows[FREE_FRAMING_ROW].cur=v;
        } else if (sscanf(line, "fps_cap=%d", &v) == 1) {
            if(v>=0&&v<=4)s_perf_rows[0].cur=usm_fps_pref_load(v);
        } else if (sscanf(line, "frame_gen=%d", &v) == 1) {
            s_perf_rows[1].cur=0; /* Legacy out-of-order generation disabled. */
        } else if (sscanf(line, "vsync=%d", &v) == 1) {
            if (v >= 0 && v < s_perf_rows[2].num_opts) s_perf_rows[2].cur = v;
        } else if (sscanf(line, "show_fps=%d", &v) == 1) {
            if (v >= 0 && v < s_perf_rows[3].num_opts) s_perf_rows[3].cur = v;
        } else if (sscanf(line, "density=%d", &v) == 1) {
            if (v >= 0 && v < s_perf_rows[4].num_opts) s_perf_rows[4].cur = v;
        } else if (sscanf(line, "skip_intro=%d", &v) == 1) {
            if (v >= 0 && v < s_qol_rows[0].num_opts) s_qol_rows[0].cur = v;
        } else if (sscanf(line, "log=%d", &v) == 1) {
            if (v >= 0 && v < s_debug_rows[0].num_opts) s_debug_rows[0].cur = v;
        }
    }
    fclose(f);
}

static void init_gui_gl(void);

/* First run (no settings.ini): defaults that fit the GPU gl.c found (0 fast, 1 mid-range, 2 entry level). Pressing "Reset to
   player defaults" or saving settings makes the choice permanent; the menu can raise everything again. */
extern int gl_gpu_tier(void);
extern void usm_log_options_ready(void);
static void apply_gpu_tier_defaults(void) {
    // User chooses any performance tradeoff explicitly. Original assets remain full detail.
    vlog("iOS baseline defaults: full detail, stock 30 Hz; native 60 opt-in until validated.\n");
}

void options_menu_init(void) {
    reset_defaults();
    FILE* ini = fopen(USM_DIR "settings.ini", "r");
    if (!ini) ini = fopen("romfs:/settings.ini", "r");
    if (ini) fclose(ini);
    else apply_gpu_tier_defaults();
    load_settings();
    s_perf_rows[CULL_ROW].cur = cull_enabled();  /* culling.txt is the one source (launcher and menu both write it) */
    {   /* anim_half.txt and smoke.txt are the source too: the row shows the nearest choice and only a change of the row writes */
        float a = anim_half_get();
        int ai = a <= 0.f ? 0 : 1;
        for (int i = 2; i < 4; i++)
            if (fabsf(kAnimM[i] - a) < fabsf(kAnimM[ai] - a)) ai = i;
        int sv = smoke_get();
        s_perf_rows[ANIM_ROW].cur = s_anim_last = ai;
        s_perf_rows[SMOKE_ROW].cur = s_smoke_last = sv > 4 ? 3 : sv - 1;
    }
    usm_log_options_ready();  /* log.txt gets the lines logged so far (GPU, tier, depth bits) if the option is on */
    usm_pad_swap_ab(options_get_swap_ab()!=0);
    usm_pad_set_haptics(s_controls_rows[3].cur!=0);
    atomic_store(&free_framing_choice,s_controls_rows[FREE_FRAMING_ROW].cur);
    init_gui_gl();
}

void options_menu_update(uint64_t kDown, uint64_t kHeld, int32_t lx, int32_t ly) {
    (void)kHeld;
    (void)lx;
    (void)ly;
    if (!g_open) return;

    USMMenuTouch touch;
#ifdef USM_UPDATE_ENABLED
    bool graph_semantic=false;
    if(g_graph.page){
      const USMGraph*g=usm_patch_ui_graph();unsigned action=0;USMGraphEvent e={0};
      u64 back=options_get_swap_ab()?HidNpadButton_A:HidNpadButton_B;
      if(kDown&back){usm_graph_back(g,&g_graph);return;}
      if(!usm_pad_menu_pop(&touch)||touch.scroll||!usm_graph_hit(g,&g_graph,touch.x*1280.f,touch.y*720.f,&e)||!usm_graph_event(g,&g_graph,e,&action))return;
      if(!action)return; /* navigation only; no native side effects */
      if(action<USM_GRAPH_CAMERA_X||action>USM_GRAPH_HAPTICS)return;
      /* Narrow semantic adapter into existing native Controls rows only. */
      g_tab=TAB_CONTROLS;g_row=action==USM_GRAPH_HAPTICS?3:(int)(action-USM_GRAPH_CAMERA_X);
      menu_confirm=-1;kDown=HidNpadButton_Right;graph_semantic=true;
    }
#endif
    // Process a single completed tap or swipe each poll; never send it into the game.
    if (
#ifdef USM_UPDATE_ENABLED
      !graph_semantic&&
#endif
      usm_pad_menu_pop(&touch)) {
        int n=menu_count(g_tab);
        int top=title_scroll_clamp(g_scroll_top,n,USM_MENU_ROWS);
        USMMenuHit hit=usm_menu_hit(touch.x,touch.y,top,n);
        if(touch.scroll){g_scroll_top=title_scroll_clamp(top+touch.scroll,n,USM_MENU_ROWS);if(g_row<g_scroll_top)g_row=g_scroll_top;if(g_row>=g_scroll_top+USM_MENU_ROWS)g_row=g_scroll_top+USM_MENU_ROWS-1;menu_confirm=-1;}
        else if(hit.kind==USM_HIT_CLOSE){options_menu_toggle();return;}
        else if(hit.kind==USM_HIT_TAB){g_tab=hit.index;g_row=0;g_scroll_top=0;menu_confirm=-1;}
        else if(hit.kind==USM_HIT_ROW||hit.kind==USM_HIT_PREV||hit.kind==USM_HIT_NEXT){
            int row=hit.index;
            if(g_row!=row)menu_confirm=-1;
            g_row=row;
            if(hit.kind==USM_HIT_PREV&&g_tab!=TAB_SYSTEM){kDown|=HidNpadButton_Left;}
            else if(hit.kind==USM_HIT_NEXT){
                if(menu_rows(g_tab)[row].num_opts>1||g_tab==TAB_SYSTEM)kDown|=HidNpadButton_Right;
            }
        }
    }

    u64 back_btn = options_get_swap_ab() ? HidNpadButton_A : HidNpadButton_B;
    if (kDown & back_btn) {
        if(usm_ui_back_to_home(usm_menu_design(),(unsigned)g_tab)){g_tab=usm_menu_design()->home;g_row=0;g_scroll_top=0;menu_confirm=-1;return;}
        g_open = 0;
        usm_pad_menu_set_open(false);
        menu_confirm=-1;
        vlog("options_menu: closed by back button\n");
        return;
    }

    if (kDown & (HidNpadButton_L | HidNpadButton_ZL)) {
        g_tab = (int)usm_ui_tab_cycle(usm_menu_design(),(unsigned)g_tab,-1);
        g_row = 0;g_scroll_top=0;
    }
    if (kDown & (HidNpadButton_R | HidNpadButton_ZR)) {
        g_tab = (int)usm_ui_tab_cycle(usm_menu_design(),(unsigned)g_tab,1);
        g_row = 0;g_scroll_top=0;
    }

    int count = menu_count(g_tab);
    if (kDown & (HidNpadButton_Up | HidNpadButton_StickLUp)) {
        g_row = (g_row + count - 1) % count;
    }
    if (kDown & (HidNpadButton_Down | HidNpadButton_StickLDown)) {
        g_row = (g_row + 1) % count;
    }

    g_scroll_top=title_scroll_focus(g_scroll_top,g_row,count,USM_MENU_ROWS);
    MenuRow* r = &menu_rows(g_tab)[g_row];
    if(g_tab!=TAB_SYSTEM||g_row!=menu_confirm||!s_status_timer)menu_confirm=-1;
    if (kDown & (HidNpadButton_Left | HidNpadButton_StickLLeft)) {
        if (r->num_opts > 1) {
            r->cur = (r->cur + r->num_opts - 1) % r->num_opts;
        }
    }
    if (kDown & (HidNpadButton_Right | HidNpadButton_StickLRight | HidNpadButton_A)) {
        if(g_tab==TAB_SYSTEM&&g_row>0&&menu_confirm!=g_row){
            menu_confirm=g_row;s_status_msg="Confirm again to proceed";s_status_timer=120;return;
        }
        menu_confirm=-1;
        if (g_tab == TAB_SYSTEM && g_row == 0) {
            s_status_msg=save_settings()?"Settings saved":"Save failed; previous settings kept";
            s_status_timer = 120;
        } else if (g_tab == TAB_SYSTEM && g_row == 1) {
            reset_defaults();
            s_status_msg=save_settings()?"Defaults saved; reopen to apply":"Defaults in memory only; previous settings kept";
            s_status_timer = 120;
        } else if (g_tab == TAB_SYSTEM && g_row == 2) {
            vlog("options_menu: Quit Game confirmed by user -> exiting\n");
            extern void reg_flush(void);reg_flush();
            options_menu_cleanup();
            svcExitProcess();
        } else if (r->num_opts > 1) {
            r->cur = (r->cur + 1) % r->num_opts;
        }
    }
    if(g_tab==TAB_GRAPHICS&&(kDown&(HidNpadButton_Left|HidNpadButton_StickLLeft|HidNpadButton_Right|HidNpadButton_StickLRight|HidNpadButton_A))){
       apply_graphics_preset(r->cur);s_status_msg="Preset selected - save and restart";s_status_timer=120;
    }
    usm_pad_swap_ab(options_get_swap_ab()!=0);
    usm_pad_set_haptics(s_controls_rows[3].cur!=0);
    atomic_store(&free_framing_choice,s_controls_rows[FREE_FRAMING_ROW].cur);
    /* the Enable Culling row (also after "Reset defaults") goes to culling.txt and the renderer at once */
    if (s_perf_rows[CULL_ROW].cur != cull_enabled()) cull_set(s_perf_rows[CULL_ROW].cur);
    if (s_perf_rows[ANIM_ROW].cur != s_anim_last) s_anim_last = s_perf_rows[ANIM_ROW].cur, anim_half_set(kAnimM[s_anim_last]);
    if (s_perf_rows[SMOKE_ROW].cur != s_smoke_last) s_smoke_last = s_perf_rows[SMOKE_ROW].cur, smoke_set(s_smoke_last + 1);
}

/* Modern Shader-based 2D GUI Renderer */
typedef struct {
    float x, y;
    float u, v;
    float r, g, b, a;
} MenuVert;

static GLuint s_prog = 0;
static GLuint s_vbo = 0;
static GLuint s_vao = 0;
static GLuint s_font_tex = 0;
static GLint s_u_res = -1;
static GLint s_u_tex = -1;
static GLint s_u_mode = -1;

static MenuVert s_verts[4096];
static int s_vert_count = 0;
static float s_char_u0[95], s_char_v0[95], s_char_u1[95], s_char_v1[95];
typedef struct{float w,h,gx,gy,advance;} MenuGlyph;
static MenuGlyph s_glyph[95];
static int s_original_font;
static unsigned font_u16(const unsigned char*p){return (unsigned)p[0]|(unsigned)p[1]<<8;}
static int font_i16(const unsigned char*p){unsigned v=font_u16(p);return v>=32768?(int)v-65536:(int)v;}
#include "native_font_compact.h"
#include "title_theme.h"
#include <fcntl.h>
#include <stdatomic.h>
#include <unistd.h>
#ifdef USM_UPDATE_ENABLED
#include "external_catalog.h"
#endif
static _Atomic bool font_override_fault;
bool usm_ui_font_override_failed(void){return atomic_load(&font_override_fault);}
static unsigned char* font_exact_read(FILE*f,size_t n){
 if(!f)return NULL;unsigned char*data=malloc(n);if(!data){fclose(f);return NULL;}
 bool ok=fread(data,1,n,f)==n&&fgetc(f)==EOF&&!ferror(f);fclose(f);if(!ok){free(data);return NULL;}return data;
}
static int load_native_font(void){
 size_t n=NF_HEADER+1024u*512u*4u;unsigned char*base=font_exact_read(fopen("romfs:/native-original-font.bin","rb"),n);unsigned W,H,S;
 if(!base||!nf_valid(base,n,&W,&H,&S)){free(base);return 0;}
 unsigned char*chosen=base;size_t bytes=n;
#ifdef USM_UPDATE_ENABLED
 const char*font_path="romfs:/Data/packs/DEXUSR_UI_FONT.dat";
 int fd=usm_resource_open(font_path,O_RDONLY);
 if(fd>=0){FILE*f=fdopen(fd,"rb");if(!f)close(fd);size_t high_n=NF_HEADER+2048u*1024u*4u;
  unsigned char*high=NULL;
  if(f){unsigned char header[16];if(fread(header,1,16,f)==16){uint32_t z=nf_u32(header+12);if(z&&z<=NF_MAX_COMPRESSED){unsigned char*compact=malloc(16u+z);if(compact){memcpy(compact,header,16);if(fread(compact+16,1,z,f)==z&&fgetc(f)==EOF&&!ferror(f))high=nf_expand(compact,16u+z);free(compact);}}}fclose(f);}
  if(high&&nf_is_exact_scaled(base,n,high,high_n)){chosen=high;bytes=high_n;}
  else{free(high);atomic_store(&font_override_fault,true);}
 }else if(fd!=-2)atomic_store(&font_override_fault,true);
#endif
 if(!nf_valid(chosen,bytes,&W,&H,&S)){if(chosen!=base)free(chosen);free(base);return 0;}
 glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA,W,H,0,GL_RGBA,GL_UNSIGNED_BYTE,chosen+NF_HEADER);
 GLenum err=glGetError();if(err!=GL_NO_ERROR&&chosen!=base){free(chosen);chosen=base;bytes=n;atomic_store(&font_override_fault,true);(void)nf_valid(chosen,bytes,&W,&H,&S);glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA,W,H,0,GL_RGBA,GL_UNSIGNED_BYTE,chosen+NF_HEADER);err=glGetError();}
 if(err!=GL_NO_ERROR){if(chosen!=base)free(chosen);free(base);return 0;}
 for(unsigned i=0;i<NF_GLYPHS;i++){
  const uint8_t*r=chosen+16+NF_REC*i;unsigned x=nf_u16(r),y=nf_u16(r+2),w=nf_u16(r+4),h=nf_u16(r+6);
  s_char_u0[i]=(float)x/W;s_char_v0[i]=(float)y/H;s_char_u1[i]=(float)(x+w*S)/W;s_char_v1[i]=(float)(y+h*S)/H;
  s_glyph[i]=(MenuGlyph){w,h,nf_i16(r+10),nf_i16(r+12),nf_i16(r+8)};
 }
 vlog("[MOBILE MENU] native font atlas %ux%u scale=%u fault=%d\n",W,H,S,usm_ui_font_override_failed());if(chosen!=base)free(chosen);free(base);return 1;
}

static GLuint compile_shader(GLenum type, const char* src) {
    GLuint s = glCreateShader(type);
    glShaderSource(s, 1, &src, NULL);
    glCompileShader(s);
    GLint ok = 0;
    glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char buf[512];
        glGetShaderInfoLog(s, sizeof buf, NULL, buf);
        vlog("options_menu: shader compile failed: %s\n%s\n", buf, src);
        glDeleteShader(s);
        return 0;
    }
    return s;
}

static void init_gui_gl(void) {
    if (s_prog) return;

    GLint prior_font_binding=0;glGetIntegerv(GL_TEXTURE_BINDING_2D,&prior_font_binding);
    GLenum pre=glGetError();if(pre!=GL_NO_ERROR){vlog("options_menu: pre-existing GL error %x\n",pre);for(int i=0;i<15&&glGetError()!=GL_NO_ERROR;i++){} }
    glGenTextures(1,&s_font_tex);if(!s_font_tex){vlog("options_menu: cannot allocate font texture\n");return;}glBindTexture(GL_TEXTURE_2D,s_font_tex);
    GLenum binderr=glGetError();if(binderr!=GL_NO_ERROR){vlog("options_menu: font texture bind failed %x\n",binderr);glDeleteTextures(1,&s_font_tex);s_font_tex=0;glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);return;}
    s_original_font=load_native_font();
    if(s_original_font)vlog("options_menu: loaded original game glyph atlas\n");
    else {vlog("options_menu: original glyph atlas unavailable, fallback Aileron\n");
    /* Create 256x256 RGBA atlas for Aileron font */
    static uint32_t atlas[256 * 256];
    memset(atlas, 0, sizeof atlas);
    int cx = 0, cy = 0;
    for (int i = 0; i < 95; i++) {
        int w = menu_font_w[i];
        s_glyph[i]=(MenuGlyph){w,MENU_FONT_H,0,0,w+1};
        if (cx + w >= 256) { cx = 0; cy += MENU_FONT_H; }
        s_char_u0[i] = (float)cx / 256.0f;
        s_char_v0[i] = (float)cy / 256.0f;
        s_char_u1[i] = (float)(cx + w) / 256.0f;
        s_char_v1[i] = (float)(cy + MENU_FONT_H) / 256.0f;

        const unsigned char* p = menu_font_px + menu_font_off[i];
        for (int row = 0; row < MENU_FONT_H; row++) {
            for (int col = 0; col < w; col++) {
                uint8_t a = p[row * w + col];
                atlas[(cy + row) * 256 + (cx + col)] = ((uint32_t)a << 24) | 0x00FFFFFFu;
            }
        }
        cx += w;
    }

    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 256, 256, 0, GL_RGBA, GL_UNSIGNED_BYTE, atlas);
        GLenum err=glGetError();if(err!=GL_NO_ERROR){vlog("options_menu: fallback glyph upload failed %x\\n",err);glDeleteTextures(1,&s_font_tex);s_font_tex=0;glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);return;}
    }
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    GLenum texerr=glGetError();if(texerr!=GL_NO_ERROR){vlog("options_menu: font sampling setup failed %x\n",texerr);glDeleteTextures(1,&s_font_tex);s_font_tex=0;glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);return;}
    glBindTexture(GL_TEXTURE_2D,(GLuint)prior_font_binding);

    static const char* vs =
        "#version 300 es\n"
        "layout(location = 0) in vec2 a_pos;\n"
        "layout(location = 1) in vec2 a_uv;\n"
        "layout(location = 2) in vec4 a_col;\n"
        "uniform vec2 u_res;\n"
        "out vec2 v_uv;\n"
        "out vec4 v_col;\n"
        "void main() {\n"
        "    v_uv = a_uv;\n"
        "    v_col = a_col;\n"
        "    gl_Position = vec4(a_pos.x / u_res.x * 2.0 - 1.0, 1.0 - a_pos.y / u_res.y * 2.0, 0.0, 1.0);\n"
        "}\n";

    static const char* fs =
        "#version 300 es\n"
        "precision mediump float;\n"
        "uniform sampler2D u_tex;\n"
        "uniform int u_mode;\n"
        "in vec2 v_uv;\n"
        "in vec4 v_col;\n"
        "out vec4 fragColor;\n"
        "void main() {\n"
        "    if (u_mode == 1) {\n"
        "        fragColor = texture(u_tex, v_uv) * v_col;\n"
        "    } else {\n"
        "        fragColor = v_col;\n"
        "    }\n"
        "}\n";

    GLuint v = compile_shader(GL_VERTEX_SHADER, vs);
    GLuint f = compile_shader(GL_FRAGMENT_SHADER, fs);
    s_prog = glCreateProgram();
    glAttachShader(s_prog, v);
    glAttachShader(s_prog, f);
    glLinkProgram(s_prog);
    glDeleteShader(v);
    glDeleteShader(f);

    s_u_res = glGetUniformLocation(s_prog, "u_res");
    s_u_tex = glGetUniformLocation(s_prog, "u_tex");
    s_u_mode = glGetUniformLocation(s_prog, "u_mode");

    glGenVertexArrays(1, &s_vao);
    glBindVertexArray(s_vao);
    glGenBuffers(1, &s_vbo);
    glBindBuffer(GL_ARRAY_BUFFER, s_vbo);
    glBufferData(GL_ARRAY_BUFFER, sizeof s_verts, NULL, GL_DYNAMIC_DRAW);

    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(MenuVert), (void*)offsetof(MenuVert, x));
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(MenuVert), (void*)offsetof(MenuVert, u));
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(MenuVert), (void*)offsetof(MenuVert, r));

    glBindVertexArray(0);
}

static void flush_verts(int mode) {
    if (s_vert_count == 0) return;
    glBindBuffer(GL_ARRAY_BUFFER, s_vbo);
    glUniform1i(s_u_mode, mode);
    glBufferSubData(GL_ARRAY_BUFFER, 0, s_vert_count * sizeof(MenuVert), s_verts);
    glDrawArrays(GL_TRIANGLES, 0, s_vert_count);
    s_vert_count = 0;
}

static void add_quad(float x0, float y0, float x1, float y1,
                     float u0, float v0, float u1, float v1,
                     float r, float g, float b, float a) {
    if (s_vert_count + 6 > 4096) return;
    MenuVert* v = &s_verts[s_vert_count];
    v[0] = (MenuVert){x0, y0, u0, v0, r, g, b, a};
    v[1] = (MenuVert){x1, y0, u1, v0, r, g, b, a};
    v[2] = (MenuVert){x0, y1, u0, v1, r, g, b, a};
    v[3] = (MenuVert){x1, y0, u1, v0, r, g, b, a};
    v[4] = (MenuVert){x1, y1, u1, v1, r, g, b, a};
    v[5] = (MenuVert){x0, y1, u0, v1, r, g, b, a};
    s_vert_count += 6;
}

static void draw_rect(float x, float y, float w, float h, float r, float g, float b, float a) {
    add_quad(x, y, x + w, y + h, 0, 0, 1, 1, r, g, b, a);
}

/* Original PC options art only; independent render-thread textures.
 * Bounded decode and real alpha bounds avoid stretching transparent padding.
 * Fall back to a clean cold-blue panel if bundled original art cannot load. */
extern unsigned char *stbi_load_from_memory(const unsigned char*,int,int*,int*,int*,int);
extern void stbi_image_free(void*);
typedef struct {GLuint tex;float u0,v0,u1,v1;} OptionsArt;
static OptionsArt menu_art[4];static bool menu_art_tried;
static bool load_menu_art(OptionsArt*out,const char*path,int expected_w,int expected_h,bool trim){
 FILE*f=fopen(path,"rb");if(!f)return false;
 if(fseek(f,0,SEEK_END)){fclose(f);return false;}long n=ftell(f);
 if(n<24||n>1024*1024||fseek(f,0,SEEK_SET)){fclose(f);return false;}
 uint8_t*data=malloc((size_t)n);if(!data||fread(data,1,(size_t)n,f)!=(size_t)n){free(data);fclose(f);return false;}fclose(f);
 static const uint8_t png[8]={137,80,78,71,13,10,26,10};
 if(memcmp(data,png,8)||memcmp(data+12,"IHDR",4)){free(data);return false;}
 uint32_t pw=(uint32_t)data[16]<<24|(uint32_t)data[17]<<16|(uint32_t)data[18]<<8|data[19];
 uint32_t ph=(uint32_t)data[20]<<24|(uint32_t)data[21]<<16|(uint32_t)data[22]<<8|data[23];
 if(pw!=(unsigned)expected_w||ph!=(unsigned)expected_h){free(data);return false;}
 int w=0,h=0,ch=0;uint8_t*rgba=stbi_load_from_memory(data,(int)n,&w,&h,&ch,4);free(data);
 if(!rgba||w!=expected_w||h!=expected_h){stbi_image_free(rgba);return false;}
 int l=0,r=w,t=0,b=h;
 if(trim){l=w;r=0;t=h;b=0;for(int y=0;y<h;y++)for(int x=0;x<w;x++)if(rgba[4*((size_t)y*w+x)+3]>4){if(x<l)l=x;if(x+1>r)r=x+1;if(y<t)t=y;if(y+1>b)b=y+1;}if(l>=r||t>=b){stbi_image_free(rgba);return false;}}
 GLint prior=0;glGetIntegerv(GL_TEXTURE_BINDING_2D,&prior);GLuint tex=0;glGenTextures(1,&tex);if(!tex){stbi_image_free(rgba);return false;}glBindTexture(GL_TEXTURE_2D,tex);
 glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA,w,h,0,GL_RGBA,GL_UNSIGNED_BYTE,rgba);stbi_image_free(rgba);
 glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_S,GL_CLAMP_TO_EDGE);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_T,GL_CLAMP_TO_EDGE);
 GLenum err=glGetError();glBindTexture(GL_TEXTURE_2D,(GLuint)prior);if(err!=GL_NO_ERROR){glDeleteTextures(1,&tex);return false;}
 *out=(OptionsArt){tex,(float)l/w,(float)t/h,(float)r/w,(float)b/h};return true;
}
static void init_menu_art(void){
 if(menu_art_tried)return;menu_art_tried=true;
 bool a=load_menu_art(&menu_art[0],"romfs:/Data/packs/optionsback.dat",641,481,false);
 bool b=load_menu_art(&menu_art[1],"romfs:/Data/packs/gradient.dat",256,256,false);
 bool c=load_menu_art(&menu_art[2],"romfs:/Data/packs/select_btn.dat",600,145,true);
 bool d=load_menu_art(&menu_art[3],"romfs:/Data/packs/titlebar.dat",500,23,true);
 vlog("[MOBILE MENU] original options art background=%d speedline=%d selection=%d titlebar=%d\n",a,b,c,d);
}
static bool draw_menu_art(unsigned i,float x,float y,float w,float h,float a){
 if(i>=4||!menu_art[i].tex)return false;OptionsArt*p=&menu_art[i];
 flush_verts(0);glBindTexture(GL_TEXTURE_2D,p->tex);add_quad(x,y,x+w,y+h,p->u0,p->v0,p->u1,p->v1,1,1,1,a);flush_verts(1);glBindTexture(GL_TEXTURE_2D,s_font_tex);return true;
}
/* 3x3 mesh with interpolated transparent boundary: one original texture,
 * no artificial border or box, no blur of fonts/buttons. */
static bool draw_menu_art_soft(unsigned i,float x,float y,float w,float h,float edge){
 if(i>=4||!menu_art[i].tex||w<edge*2||h<edge*2)return false;OptionsArt*p=&menu_art[i];
 float xx[4]={0,edge,w-edge,w},yy[4]={0,edge,h-edge,h};
 flush_verts(0);glBindTexture(GL_TEXTURE_2D,p->tex);
 for(int j=0;j<3;j++)for(int k=0;k<3;k++){
  if(s_vert_count+6>4096)continue;MenuVert v[4];int vx[4]={k,k+1,k,k+1},vy[4]={j,j,j+1,j+1};
  for(int z=0;z<4;z++){int a=vx[z],b=vy[z];float u=xx[a]/w,t=yy[b]/h;v[z]=(MenuVert){x+xx[a],y+yy[b],p->u0+(p->u1-p->u0)*u,p->v0+(p->v1-p->v0)*t,1,1,1,(a==0||a==3||b==0||b==3)?0:1};}
  int ix[6]={0,1,2,1,3,2};for(int z=0;z<6;z++)s_verts[s_vert_count++]=v[ix[z]];
 }
 flush_verts(1);glBindTexture(GL_TEXTURE_2D,s_font_tex);return true;
}
static int glyph_index(unsigned char c){return c>=32&&c<=126?c-32:0;}
static float text_advance(const char*s){float w=0;for(;*s;s++)w+=s_glyph[glyph_index((unsigned char)*s)].advance;return w;}
static void text_bounds(const char*s,float*left,float*right,float*top,float*bottom){
    float pen=0;int seen=0;*left=*right=*top=*bottom=0;
    for(;*s;s++){int i=glyph_index((unsigned char)*s);MenuGlyph g=s_glyph[i];
        if(i&&g.w&&g.h){float lo=pen+g.gx,hi=lo+g.w;
            if(!seen||lo<*left)*left=lo;if(!seen||hi>*right)*right=hi;
            if(!seen||g.gy<*top)*top=g.gy;if(!seen||g.gy+g.h>*bottom)*bottom=g.gy+g.h;seen=1;
        }pen+=g.advance;
    }
}
static void draw_text(float x,float y,float scale,const char*str,float r,float g,float b,float a){
    if(!str)return;float pen=x;for(;*str;str++){
       int i=glyph_index((unsigned char)*str);MenuGlyph m=s_glyph[i];
       if(i&&m.w&&m.h)add_quad(pen+m.gx*scale,y+m.gy*scale,pen+(m.gx+m.w)*scale,y+(m.gy+m.h)*scale,s_char_u0[i],s_char_v0[i],s_char_u1[i],s_char_v1[i],r,g,b,a);
       pen+=m.advance*scale;
    }
}
/* Fit both dimensions and center real glyph bearings, not the advance box. */
static void draw_text_box(float x,float y,float w,float h,float scale,const char*str,int center,float r,float g,float b,float a){
    float l,rt,t,bt;text_bounds(str,&l,&rt,&t,&bt);
    float tw=rt-l,th=bt-t;if(tw<=0||th<=0)return;
    if(tw*scale>w)scale=w/tw;if(th*scale>h)scale=h/th;
    draw_text(x+(center?(w-tw*scale)*.5f:0)-l*scale,y+(h-th*scale)*.5f-t*scale,scale,str,r,g,b,a);
}
static void draw_text_fit(float x,float y,float scale,float width,const char*str,float r,float g,float b,float a){draw_text_box(x,y,width,58,scale,str,0,r,g,b,a);}
static void draw_help_wrapped(const char*text){
    const float scale=s_original_font?1.95f:2.1f,maxw=900;char line[160];unsigned used=0,row=0;
    for(const char*p=text;*p&&row<2;){
        while(*p==' ')p++;if(!*p)break;const char*q=p;while(*q&&*q!=' ')q++;
        unsigned n=(unsigned)(q-p);if(n>sizeof line-2)n=sizeof line-2;
        char word[160];memcpy(word,p,n);word[n]=0;
        if(used&&(text_advance(line)+s_glyph[0].advance+text_advance(word))*scale>maxw-24){
            draw_text_box(94,540+row*42,maxw,42,scale,line,0,.98f,.95f,.89f,1);row++;used=0;continue;
        }
        if(used+n+2>=sizeof line)break;
        if(used)line[used++]=' ';memcpy(line+used,word,n+1);used+=n;p=q;
    }
    if(row<2&&used)draw_text_box(94,540+row*42,maxw,42,scale,line,0,.98f,.95f,.89f,1);
}
static void cleanup_gui_gl_state(void) {
    glViewport(0,0,g_screen_w,g_screen_h);
    glDisable(GL_BLEND);
    glEnable(GL_DEPTH_TEST);
    glUseProgram(0);
    glBindBuffer(GL_ARRAY_BUFFER, 0);
    gl_bind_main_vao();
}

#include "frame_metrics.h"
extern USMFrameReport usm_ios_perf_get(void);
extern bool usm_free_title_visible(void);extern void usm_free_title_art_ready(bool);extern bool usm_free_viewport(int*);
extern bool usm_pc_options_visual_active(void);
#ifdef USM_UPDATE_ENABLED
static unsigned graph_locale(void){switch(g_lang_letter){case 'I':case 'i':return 1;case 'F':case 'f':return 2;case 'G':case 'g':case 'D':case 'd':return 3;case 'S':case 's':return 4;default:return 0;}}
static bool graph_native_draw(void){
 const USMGraph*g=usm_patch_ui_graph();const USMGraphPage*p=usm_graph_page(g,g_graph.page);if(!p||p->surface!=USM_GRAPH_SETTINGS)return false;
 draw_rect(32,12,1216,696,.025f,.02f,.025f,.95f);
 for(unsigned i=0;i<p->count;i++){const USMGraphNode*n=&g->node[p->first+i];if(n->kind==USM_GRAPH_BUTTON)draw_rect(n->x,n->y,n->w,n->h,n->style==1?.12f:.33f,n->style==1?.26f:.065f,n->style==1?.38f:.055f,.98f);}
 flush_verts(0);
 for(unsigned i=0;i<p->count;i++){
   const USMGraphNode*n=&g->node[p->first+i];char text[USM_GRAPH_MAX_TEXT+1],line[USM_GRAPH_MAX_TEXT+24];usm_graph_label(n,graph_locale(),text);
   switch(n->action){case USM_GRAPH_CAMERA_X:snprintf(line,sizeof line,"%s [%s]",text,options_get_cam_invert_x()?"ON":"OFF");break;
    case USM_GRAPH_CAMERA_Y:snprintf(line,sizeof line,"%s [%s]",text,options_get_cam_invert_y()?"ON":"OFF");break;
    case USM_GRAPH_HAPTICS:snprintf(line,sizeof line,"%s [%s]",text,s_controls_rows[3].cur?"ON":"OFF");break;
    default:snprintf(line,sizeof line,"%s",text);break;}
   float left=n->x+12,width=n->w-24;
   if(n->asset>=1&&n->asset<=4){const char*const glyph[]={"","<",">","+","*"};draw_text_box(n->x+8,n->y+8,80,n->h-16,3.0f,glyph[n->asset],1,1,.80f,.45f,1);left+=86;width-=86;}
   draw_text_box(left,n->y+8,width,n->h-16,3.0f*n->font/100.f,line,1,1,.95f,.84f,1);
 }
 flush_verts(1);return true;
}
#endif
void options_menu_render(uint32_t screen_w,uint32_t screen_h){
    const bool show_pc_back=!g_open&&usm_pc_options_visual_active();
    extern bool usm_title_visual_visible(void);
    const bool free_available=usm_free_title_visible();
    const bool show_free=!g_open&&usm_title_visual_visible();
    if(!show_free)usm_free_title_art_ready(false);
    extern int duo_labels(char [3][32],float [3][2]);
    char dn[3][32];float at[3][2];int labels=g_open||show_free||show_pc_back?0:duo_labels(dn,at);
    extern bool dr_obj_text(char*);extern bool dr_obj_enabled(void);
    char objective[160];bool objectiveVisible=!g_open&&!show_free&&!show_pc_back&&usm_free_mode_active()&&usm_pad_context_mode()==USM_TOUCH_WORLD&&dr_obj_text(objective);
    if(!g_open&&!options_show_fps()&&!show_free&&!show_pc_back&&!labels&&!objectiveVisible)return;

    init_gui_gl();
    if(!s_prog||!s_font_tex){usm_free_title_art_ready(false);return;}

    glBindVertexArray(s_vao);
    glBindBuffer(GL_ARRAY_BUFFER, s_vbo);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(MenuVert), (void*)offsetof(MenuVert, x));
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(MenuVert), (void*)offsetof(MenuVert, u));
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(MenuVert), (void*)offsetof(MenuVert, r));

    int vw=g_screen_w,vh=g_screen_h;
    if(g_open){if((uint64_t)vw*9>(uint64_t)vh*16)vw=vh*16/9;else vh=vw*9/16;}
    glViewport((g_screen_w-vw)/2,(g_screen_h-vh)/2,vw,vh);
    glDisable(GL_DEPTH_TEST);
    glDisable(GL_CULL_FACE);
    glDisable(GL_SCISSOR_TEST);
    glDisable(GL_STENCIL_TEST);  /* the last game draw may have left the stencil test on or a colour mask set: the overlay would vanish */
    glColorMask(1, 1, 1, 1);
    glEnable(GL_BLEND);
    glBlendFuncSeparate(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    glBlendEquation(GL_FUNC_ADD);

    glUseProgram(s_prog);
    screen_w=(uint32_t)USM_MENU_WIDTH; screen_h=(uint32_t)USM_MENU_HEIGHT;
    glUniform2f(s_u_res, (float)screen_w, (float)screen_h);
    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, s_font_tex);
    glUniform1i(s_u_tex, 0);

    if(show_pc_back&&s_original_font){
        /* The guest already draws the red footer. The left 42..314 / 418..470
           cell is intentionally blank in original Audio and Video. */
        glViewport(0,0,g_screen_w,g_screen_h);
        draw_text_box(100,635,500,60,2.95f,"BACK",1,1,.95f,.84f,1);
        flush_verts(1);cleanup_gui_gl_state();return;
    }

    /* Extra, original-title-only action; use the owner's genuine glyph atlas.
       Logical 640x480 button transformed exactly into the game's letterbox. */
    if(show_free){int vp[4];if(s_original_font&&usm_free_viewport(vp)){
        glViewport(vp[0],vp[1],vp[2],vp[3]);
        extern int duo_page(void);int page=duo_page();
        /* Original native text rows remain native, only new rows/subpages
           use the same genuine original glyph atlas. No detached box. */
        extern bool usm_title_label_read(unsigned,char*,bool*,bool*);
        extern void usm_title_gradient_custom(bool);
        bool complete=true;int selected_slot=-1;
        if(page==TITLE_MAIN)for(unsigned row=0;row<6;row++){
          int slot=title_original_slot(row);if(slot<0||row==4)continue;char label[64];bool disabled,selected;
          if(!usm_title_label_read(row,label,&disabled,&selected)){complete=false;continue;}if(selected)selected_slot=slot;
        }
        init_menu_art();bool custom=complete&&menu_art[1].tex&&menu_art[2].tex;USMTitleTheme theme=tt_active();float title_font=2.7f*theme.font_percent/100.f,disabled_level=theme.disabled_percent/100.f;
        /* The same original speedline/gradient art, now edge-feathered. Draw
           only if all actual localized labels are available, else native
           background/text and selection remain untouched. */
        if(custom){float x=(TITLE_LEFT-8.f)*2.f,y=(TITLE_TOP-9.f)*1.5f;
          float w=(TITLE_RIGHT-TITLE_LEFT+13.f)*2.f,h=(TITLE_H*TITLE_ROWS+16.f)*1.5f;
          const float border=theme.border;
          if(theme.mode)(void)draw_menu_art_soft(1,x,y,w,h,18.f);
          else{(void)draw_menu_art(1,x,y,w,h,1.f);
           if(border>0){draw_rect(x,y,w,border,0,0,0,1);draw_rect(x,y+h-border,w,border,0,0,0,1);
           draw_rect(x,y,border,h,0,0,0,1);draw_rect(x+w-border,y,border,h,0,0,0,1);flush_verts(0);}}

          if(selected_slot>=0&&page==TITLE_MAIN){float cy=title_slot_center(selected_slot)*1.5f;(void)draw_menu_art(2,(TITLE_LEFT+3.f)*2.f,cy-43.f,(TITLE_RIGHT-TITLE_LEFT-6.f)*2.f,86.f,1.f);}
        }
        usm_title_gradient_custom(custom);
        if(page==TITLE_MAIN)for(unsigned row=0;row<6;row++){
          int slot=title_original_slot(row);if(slot<0||row==4)continue;char label[64];bool disabled,selected;
          if(!usm_title_label_read(row,label,&disabled,&selected))continue;
          float y=title_slot_center(slot)*1.5f;
          draw_text_box((TITLE_LEFT+18.f)*2.f,y-40.f,(TITLE_RIGHT-TITLE_LEFT-28.f)*2.f,80.f,title_font,label,0,disabled?disabled_level:1.f,disabled?disabled_level:selected?.92f:.63f,disabled?disabled_level:selected?.58f:.21f,1.f);
        }
        static const char*main_extra[3]={"FREE ROAM","DUO","OPTIONS"};
        static const char*duo_extra[3]={"HOST","JOIN","BACK"};
        static const char*opt_extra[3]={"OPTIONS","GAME CREDITS","BACK"};
        for(int i=0;i<3;i++){
          int slot=page?i+1:i+TITLE_FREE;
          const char*label=page==TITLE_DUO_PAGE?duo_extra[i]:page==TITLE_OPTIONS_PAGE?opt_extra[i]:main_extra[i];
          if(!page&&i<2&&dr_obj_enabled())label=i?"DUO + TASK":"FREE ROAM + TASK";
          float y=title_slot_center(slot)*1.5f;float alpha=(!free_available&&((!page&&i==0)||(page==TITLE_DUO_PAGE&&i<2)))?.45f:1.f;
          draw_text_box((TITLE_LEFT+18.f)*2.f,y-40.f,(TITLE_RIGHT-TITLE_LEFT-28.f)*2.f,80.f,title_font,label,0,.98f,.56f,.16f,alpha);
        }
        flush_verts(1);
        usm_free_title_art_ready(true);cleanup_gui_gl_state();return;
    }usm_free_title_art_ready(false);}
    if(objectiveVisible){
     draw_rect(380,84,520,48,.025f,.02f,.025f,.82f);flush_verts(0);
     draw_text_box(388,86,504,44,s_original_font?1.8f:1.55f,objective,1,1,.91f,.74f,1);flush_verts(1);
    }
    if(labels&&s_original_font){
     for(int k=0;k<3;k++)if(labels&(1<<k)){
      float x=at[k][0]*1280,y=at[k][1]*720-24;
      if(!k&&((labels&3)==3)&&fabsf(at[0][0]-at[1][0])<.16f&&fabsf(at[0][1]-at[1][1])<.07f)y+=44;
      if(k==2)for(int j=0;j<2;j++)if((labels&(1<<j))&&fabsf(at[k][0]-at[j][0])<.16f&&fabsf(at[k][1]-at[j][1])<.07f)y-=44;
      float w=fminf(210,48+strlen(dn[k])*18);x=fmaxf(w*.5f,fminf(x,1280-w*.5f));
      draw_rect(x-w/2,y-20,w,40,.025,.015,.018,.76);flush_verts(0);
      draw_text_box(x-w/2+4,y-18,w-8,36,1.56f,dn[k],1,1,k?.76:1,k?.4:1,1);flush_verts(1);
     }
     if(!options_show_fps()){cleanup_gui_gl_state();return;}
    }
    /* FPS Counter overlay if enabled */
    if (options_show_fps() && !g_open) {
        char fps_str[64];USMFrameReport fps=usm_ios_perf_get();
        if(fps.present_fps>0)snprintf(fps_str,sizeof fps_str,"REAL %.0f  DISPLAY %.0f",fps.real_fps,fps.present_fps);
        else snprintf(fps_str,sizeof fps_str,"MEASURING FPS...");
        float x=12,y=12;
        draw_text_box(x,y,260,26,s_original_font?1.12f:1.45f,fps_str,0,.98f,.95f,.82f,.86f);
        flush_verts(1);
        cleanup_gui_gl_state();
        return;
    }

    if (!g_open) {
        cleanup_gui_gl_state();
        return;
    }

    /* Opaque full-screen mobile options backdrop prevents guest labels
       bleeding through the touch-only page. Text canvas remains aspect-correct. */
    glViewport(0,0,g_screen_w,g_screen_h);
    init_menu_art();
    draw_rect(0,0,screen_w,screen_h,.28f,.33f,.39f,1.f);flush_verts(0);
    (void)draw_menu_art(0,0,0,screen_w,screen_h,1.f);
    glViewport((g_screen_w-vw)/2,(g_screen_h-vh)/2,vw,vh);
#ifdef USM_UPDATE_ENABLED
    if(g_graph.page&&graph_native_draw()){cleanup_gui_gl_state();return;}
#endif
    /* Solid shapes pass (mode = 0) */
    /* Dark semi-transparent backdrop */
    const USMUIDesign*design=usm_menu_design();unsigned theme=design?design->theme:0;float font_scale=usm_menu_geometry().font;
    if(!draw_menu_art_soft(1,46,3,screen_w-92,screen_h-10,15.f))draw_rect(60,8,screen_w-120,screen_h-24,.24f,.30f,.39f,.9f);

    /* Tab header bar */
    if(!draw_menu_art(3,60.f,USM_MENU_TAB_TOP,screen_w-120.f,USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP,1.f))
       draw_rect(60.f,USM_MENU_TAB_TOP,screen_w-120.f,USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP,.40f,.07f,.06f,1.f);

    /* Active tab highlight */
    float tab_spacing = (screen_w - 160.0f) / VISIBLE_TABS;
    float tab_x = 80.0f + usm_ui_tab_pos(usm_menu_design(),g_tab) * tab_spacing;
    /* One uninterrupted red header. Active label + single thin underline only. */
    draw_rect(tab_x+24,USM_MENU_TAB_BOTTOM-9,tab_spacing-54,3.f,.99f,.87f,.52f,1.f);

    /* Active row highlight with vertical scrolling */
    int count = menu_count(g_tab);
    int max_vis = USM_MENU_ROWS;
    int scroll_top = title_scroll_clamp(g_scroll_top,count,max_vis);
    int end_vis = scroll_top + max_vis;
    if (end_vis > count) end_vis = count;

    float row_y = USM_MENU_ROW_TOP + (g_row - scroll_top)*USM_MENU_ROW_HEIGHT;
    if(g_row>=scroll_top&&g_row<end_vis)
      if(!draw_menu_art(2,USM_MENU_ROW_LEFT,row_y+3,USM_MENU_ROW_RIGHT-USM_MENU_ROW_LEFT,USM_MENU_ROW_HEIGHT-6,1.f))
       draw_rect(USM_MENU_ROW_LEFT,row_y+3,USM_MENU_ROW_RIGHT-USM_MENU_ROW_LEFT,USM_MENU_ROW_HEIGHT-6,.37f,.07f,.06f,1.f);
    if(count>max_vis){
      float track=USM_MENU_ROW_HEIGHT*max_vis;
      draw_rect(USM_MENU_ROW_RIGHT+7,USM_MENU_ROW_TOP,5,track,.45f,.32f,.29f,.65f);
      draw_rect(USM_MENU_ROW_RIGHT+7,USM_MENU_ROW_TOP+track*scroll_top/count,5,track*max_vis/count,.92f,.65f,.4f,1);
    }

    for(int r=scroll_top;r<end_vis;r++){
        float y=USM_MENU_ROW_TOP+(r-scroll_top)*USM_MENU_ROW_HEIGHT;
        if(r+1<end_vis)draw_rect(USM_MENU_ROW_LEFT+20,y+USM_MENU_ROW_HEIGHT-1,USM_MENU_ROW_RIGHT-USM_MENU_ROW_LEFT-40,1.3f,.12f,.18f,.25f,.46f);
    }
    /* Bottom help box */
    draw_rect(75,530,940,2,.22f,.28f,.35f,.86f);
    if(!draw_menu_art(2,USM_MENU_CLOSE_LEFT,USM_MENU_CLOSE_TOP,USM_MENU_CLOSE_WIDTH,USM_MENU_CLOSE_HEIGHT,1.f))
       draw_rect(USM_MENU_CLOSE_LEFT,USM_MENU_CLOSE_TOP,USM_MENU_CLOSE_WIDTH,USM_MENU_CLOSE_HEIGHT,.55f,.08f,.1f,1.f);
    flush_verts(0);

    /* Text pass (mode = 1) */
    /* Draw tab titles */
    for (int t = 0; t < VISIBLE_TABS; t++) {
        float tx=80+t*tab_spacing;int actual=(int)usm_ui_tab_at(design,t);
        draw_text_box(tx+8,USM_MENU_TAB_TOP+8,tab_spacing-16,USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP-16,font_scale*(s_original_font?2.9f:2.45f),kTabNames[actual],1,actual==g_tab?1:.77f,actual==g_tab?.99f:.65f,actual==g_tab?.93f:.56f,1);
    }

    /* Draw visible rows in the current tab */
    MenuRow* rows = menu_rows(g_tab);
    for (int r = scroll_top; r < end_vis; r++) {
        float ry=USM_MENU_ROW_TOP+(r-scroll_top)*USM_MENU_ROW_HEIGHT;
        int active = (r == g_row);
        float cr = active ? 1.0f : 0.82f;
        float cg = active ? 1.0f : 0.85f;
        float cb = active ? 1.0f : 0.90f;

        draw_text_box(USM_MENU_ROW_LEFT+21,ry+8,USM_MENU_VALUE_LEFT-USM_MENU_ROW_LEFT-45,USM_MENU_ROW_HEIGHT-16,font_scale*(s_original_font?3.2f:2.5f),rows[r].name,0,active?1:.98f,active?.96f:.81f,active?.88f:.56f,1);

        /* Value / choice */
        int cur_val = rows[r].cur;
        if (cur_val >= 0 && cur_val < rows[r].num_opts) {
            char val_buf[64];
            if (rows[r].num_opts > 1) {
                snprintf(val_buf, sizeof val_buf, "%s", rows[r].opts[cur_val]);
            } else {
                snprintf(val_buf, sizeof val_buf, "%s", rows[r].opts[cur_val]);
            }
            float vr = active ? 0.35f : 0.70f;
            float vg = active ? 0.85f : 0.75f;
            float vb = active ? 1.00f : 0.85f;
            draw_text_box(USM_MENU_PREV_RIGHT+8,ry+8,USM_MENU_NEXT_LEFT-USM_MENU_PREV_RIGHT-16,USM_MENU_ROW_HEIGHT-16,font_scale*(s_original_font?3.1f:2.4f),val_buf,1,1,.95f,.84f,1);
            if(rows[r].num_opts>1&&g_tab!=TAB_SYSTEM)draw_text_box(USM_MENU_VALUE_LEFT+4,ry+4,USM_MENU_PREV_RIGHT-USM_MENU_VALUE_LEFT-8,USM_MENU_ROW_HEIGHT-8,3.0f*font_scale,"<",1,1,.78f,.4f,1);
            if(rows[r].num_opts>1||g_tab==TAB_SYSTEM)draw_text_box(USM_MENU_NEXT_LEFT+4,ry+4,USM_MENU_ROW_RIGHT-USM_MENU_NEXT_LEFT-8,USM_MENU_ROW_HEIGHT-8,3.0f*font_scale,">",1,1,.78f,.4f,1);
        }
    }

    /* Scroll position is shown as readable text in the footer, not tiny arrows. */

    /* Help text */
    if (g_row >= 0 && g_row < count && rows[g_row].help) {
        draw_help_wrapped(rows[g_row].help);
    }

    /* Status message OR footer hint; never draw both on the same frame. */
    bool showing_status=s_status_timer>0&&s_status_msg;
    if(showing_status){
        s_status_timer--;
        draw_text_box(94,648,900,42,s_original_font?2.35f:2.35f,s_status_msg,0,1,.8f,.42f,1);
    }

    /* Controller guide footer */
    if(!showing_status){char hint[96];if(count>USM_MENU_ROWS)snprintf(hint,sizeof hint,"%d-%d / %d  -  Swipe",scroll_top+1,end_vis,count);else snprintf(hint,sizeof hint,"Tap a choice");draw_text_box(94,648,900,42,s_original_font?2.35f:2.35f,hint,0,.98f,.88f,.7f,1);}

    draw_text_box(USM_MENU_CLOSE_LEFT+10,USM_MENU_CLOSE_TOP+8,USM_MENU_CLOSE_WIDTH-20,USM_MENU_CLOSE_HEIGHT-16,font_scale*(s_original_font?3.1f:2.5f),"Close",1,1,.95f,.82f,1);
    flush_verts(1);

    cleanup_gui_gl_state();
}
