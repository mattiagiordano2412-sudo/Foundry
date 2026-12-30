#pragma once
#ifndef USM_TITLE_THEME_H_DEFINED
#define USM_TITLE_THEME_H_DEFINED
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
/* TTH1: bound visual-only native title renderer fields; no navigation/asset paths. */
#define USM_PATCH_TITLE_THEME_ID 20u
#define USM_TITLE_THEME_BYTES 16u
typedef struct{uint16_t border,mode,font_percent,disabled_percent;} USMTitleTheme;
static inline unsigned tt_u16(const uint8_t*p){return p[0]|(unsigned)p[1]<<8;}
static inline bool tt_valid(const USMTitleTheme*t){return t&&t->border<=12&&t->mode<=1&&t->font_percent>=80&&t->font_percent<=115&&t->disabled_percent>=65&&t->disabled_percent<=95;}
static inline USMTitleTheme tt_stock(void){return(USMTitleTheme){6,0,100,80};}
static inline bool tt_decode(const uint8_t*b,size_t n,USMTitleTheme*out){if(!out)return false;memset(out,0,sizeof *out);if(!b||n!=USM_TITLE_THEME_BYTES||memcmp(b,"TTH1",4)||tt_u16(b+4)!=1||tt_u16(b+6))return false;USMTitleTheme x={tt_u16(b+8),tt_u16(b+10),tt_u16(b+12),tt_u16(b+14)};if(!tt_valid(&x))return false;*out=x;return true;}
const USMTitleTheme*usm_patch_title_theme(void);
static inline USMTitleTheme tt_active(void){
#ifdef USM_UPDATE_ENABLED
const USMTitleTheme*t=usm_patch_title_theme();if(tt_valid(t))return *t;
#endif
return tt_stock();}

#endif /* USM_TITLE_THEME_H_DEFINED */
