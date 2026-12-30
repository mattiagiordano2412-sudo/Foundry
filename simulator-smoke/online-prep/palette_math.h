#pragma once
#include <stdbool.h>
#include <stddef.h>
#define USM_PALETTE_MAX_BONES 128
/* Original row-vector affine matrices, translation indices 12..14.
 * Actual D3D skinning invBind * boneWorld * inverse(nodeWorld) * nodeWorld*VP.
 * Convert world bone to root-relative, then reconstruct with interpolated peer
 * root. These helpers alone do not render or prove remap/skin compatibility. */
bool usm_palette_relative(const float root[16],const float (*world)[16],size_t n,float (*relative)[16]);
bool usm_palette_world(const float root[16],const float (*relative)[16],size_t n,float (*world)[16]);
/* Optional rigid local palette: 14 bytes/bone, 924 bytes for observed classic
rig. Big-endian signed16 quaternion + translation 1/4096, reject unsupported
scale/shear/range and use exact float fallback. No partial output. */
bool usm_palette_rigid_encode(const float (*relative)[16],size_t n,unsigned char*out,size_t bytes);
bool usm_palette_rigid_decode(const unsigned char*in,size_t bytes,size_t n,float (*relative)[16]);
