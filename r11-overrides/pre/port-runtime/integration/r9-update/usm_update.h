#pragma once
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#include "layout_profile.h"
#include "control_policy.h"
#include "title_theme.h"
#include "patch_module.h"
#include "content_overlay.h"
#include "core_aggregate.h"
#include "shader_patch.h"
#include "ui_design.h"
#include "ui_graph.h"
#include "duo_rules_record.h"
#include "external_catalog.h"
/* 64 MiB retained for legacy callers. Enable only with mapped store + fd staging
 * and platform digest verification that never copies the full envelope. */
#if defined(USM_STREAM_LARGE_PACKS) && USM_STREAM_LARGE_PACKS
#define USM_UPDATE_MAX_BYTES (256u*1024u*1024u)
#else
#define USM_UPDATE_MAX_BYTES (64u*1024u*1024u)
#endif
#define USM_UPDATE_MAX_FILES 32u
#define USM_UPDATE_ABI 9u
#define USM_UPDATE_SIG_BYTES 256u
#define USM_PATCH_CAMERA_FRAMING_AVAILABLE 1
#define USM_PATCH_SWING_STEER_ID 19u
#ifndef USM_SWING_STEER_PATCH_ENABLE
#define USM_SWING_STEER_PATCH_ENABLE 0
#endif
typedef bool (*USMUpdateVerify)(const uint8_t*,size_t,const uint8_t*,size_t,void*);
typedef struct {uint32_t hash;const uint8_t*dds;size_t length;} USMUpdateItem;
typedef enum { USM_PATCH_CAMERA_GAIN=1, USM_PATCH_CAMERA_X=2, USM_PATCH_CAMERA_Y=3, USM_PATCH_TOUCH_OPACITY=4, USM_PATCH_COLOR_GRADE=5, USM_PATCH_TOUCH_POLICY=6, USM_PATCH_CAMERA_FRAMING=7, USM_PATCH_MAX=7 } USMPatchSetting;
typedef struct {uint32_t mask;int32_t value[USM_PATCH_MAX+1];} USMPatchSettings;
typedef struct {uint32_t version,count;USMPatchSettings settings;bool layout_present;USMLayoutProfile layout;bool control_present;USMControlPolicy control;USMPatchModule module;USMContentView content;USMScriptSet scripts;DispatchSet guest_dispatch;MathSet guest_math;bool core_present;USMShaderView shader;bool ui_design_present;USMUIDesign ui_design;bool graph_present;USMGraph graph;USMDuoRuleRecord duo_rules;USMReleaseManifest shards;USMUpdateItem item[USM_UPDATE_MAX_FILES];bool title_theme_present;USMTitleTheme title_theme;uint32_t swing_steer_percent;} USMUpdateView;
/* Fixed canonical envelope signed over every byte through final DDS. Signature callback must
 * use pinned release RSA-2048/SHA256 public key, and fail closed if unavailable. */
bool usm_update_parse(const uint8_t*,size_t,uint32_t minimum_version,USMUpdateVerify,void*,USMUpdateView*);

/* Fixed integer typed values only. Caller fallback remains platform default. */
int32_t usm_patch_value(USMPatchSetting,int32_t fallback);

unsigned usm_patch_swing_steer_percent(void);
