#!/usr/bin/env bash
# Apple SDK ABI metadata only. Public source archives + synthetic probes, no
# original game, generated AOT, SDK headers/binaries or signing credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 2 ]] || { echo "usage: $0 PUBLIC_ARCHIVE_DIR OUTPUT_DIR" >&2; exit 2; }
input=$(cd "$1" && pwd)
mkdir -p "$2"; out=$(cd "$2" && pwd)
[[ ! -e "$out/sdk-abi.json" && ! -e "$out/stubs" ]] || { echo "Choose clean metadata output" >&2; exit 2; }
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
sdk_ver=$(xcrun --sdk iphoneos --show-sdk-version)
xcodebuild -version > "$out/xcode-version.txt"
printf '%s\n' "$sdk_ver" > "$out/sdk-version.txt"
archives=("$input/device/libusm_public_runtime.a" "$input/device/libusm_duo_runtime.a" "$input/device/libduo_transport.a" "$input/ffbink/libffbink_ios.a" "$input/coop4/libusm_coop4_experimental.a")
for a in "${archives[@]}"; do [[ -s "$a" ]] || { echo "Missing required public archive: $(basename "$a")" >&2; exit 2; }; done
xcrun nm -u "${archives[@]}" > "$out/public-undefined.txt"
# Standard C/ABI helpers used by translated AOT may not be referenced by the
# public runtime archives. Request these exact names from the real SDK, not
# assumptions about signatures, install names or export presence.
cat > "$out/aot-standard-requested.txt" <<'LIST'
_setjmp
_longjmp
__setjmp
__longjmp
_sigsetjmp
_siglongjmp
_memcpy
_memmove
_memset
_memcmp
_bzero
_abort
_malloc
_calloc
_realloc
_free
_strlen
_strcmp
_strncmp
_strcpy
_strncpy
_snprintf
_floor
_floorf
_ceil
_ceilf
_fmod
_fmodf
_fmin
_fminf
_fmax
_fmaxf
_pow
_powf
_sqrt
_sqrtf
_sin
_sinf
_cos
_cosf
_tan
_tanf
_atan2
_atan2f
_log
_logf
_log2
_log2f
_exp
_expf
_exp2
_exp2f
_fabs
_fabsf
_lrint
_lrintf
_round
_roundf
___atomic_exchange
___atomic_load
___atomic_store
___atomic_compare_exchange
___atomic_is_lock_free
___stack_chk_fail
___stack_chk_guard
___error
_objc_msgSend
dyld_stub_binder
LIST
cat > "$out/public-probe.m" <<'OBJC'
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/EAGL.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <Security/Security.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <setjmp.h>
#include <string.h>
#include <math.h>
static jmp_buf env;
volatile double input=2.0;
volatile int escape_test=0;
extern void sdk_generic_exchange(size_t, volatile void*, void*, void*, int)
    __asm("___atomic_exchange");
int main(void) {
 @autoreleasepool {
  if(setjmp(env)) return 0;
  if(escape_test) {
   volatile int target=0; int replacement=1, old=0;
   sdk_generic_exchange(sizeof target,&target,&replacement,&old,5);
   longjmp(env,1);
  }
  char src[8]="probe",dst[8]; memcpy(dst,src,8);
  NSString *s=[[NSString alloc] initWithUTF8String:dst];
  UIColor *c=[UIColor whiteColor];
  CGColorRef cg=c.CGColor;
  if(!cg||!s.length)return 3;
  return (int)sqrt(input);
 }
}
OBJC
frameworks=(UIKit Foundation CoreFoundation CoreGraphics QuartzCore OpenGLES AudioToolbox AVFoundation AVFAudio CoreAudio CoreMedia CoreVideo Metal GameController Security UniformTypeIdentifiers Accelerate ImageIO)
fw=()
for f in "${frameworks[@]}"; do fw+=(-framework "$f"); done
# Official Apple compiler and linker against *real* SDK. Do not execute probe.
xcrun --sdk iphoneos clang -target arm64-apple-ios18.0 -isysroot "$sdk" -O0 -fno-builtin -fobjc-arc -c "$out/public-probe.m" -o "$out/public-probe.o"
xcrun --sdk iphoneos ld -arch arm64 -platform_version ios 18.0 "$sdk_ver" -syslibroot "$sdk" -L "$sdk/usr/lib" -F "$sdk/System/Library/Frameworks" -e _main -lSystem -lobjc -lz "${fw[@]}" "$out/public-probe.o" -o "$out/official-sdk-probe"
xcrun nm -u "$out/public-probe.o" > "$out/probe-undefined.txt"
xcrun otool -L "$out/official-sdk-probe" > "$out/official-probe-install-names.txt"
xcrun otool -l "$out/official-sdk-probe" > "$out/official-probe-load-commands.txt"
python3 simulator-smoke/sdk_abi.py extract --sdk "$sdk" --nm "$out/public-undefined.txt" --nm "$out/aot-standard-requested.txt" --nm "$out/probe-undefined.txt" --full-library /usr/lib/system/libcompiler_rt.dylib --out "$out/sdk-abi.json"
python3 simulator-smoke/sdk_abi.py emit --metadata "$out/sdk-abi.json" --out "$out/stubs"
# The previous same-run SDK catalog is a secondary coverage oracle, not the
# source of stub metadata. Fail if known public exports were lost in extraction.
python3 - "$input/device/apple_api_symbols.json" "$out/sdk-abi.json" <<'PYTHON'
import json,sys
catalog=json.load(open(sys.argv[1]));abi=json.load(open(sys.argv[2]))
known=set().union(*(set(v) for v in catalog.values()))
missing=known.intersection(abi['unmatched_required'])
if missing:raise SystemExit('Known SDK exports missing from ABI extraction: '+', '.join(sorted(missing)))
PYTHON
# Same public probe, same Apple linker, selected ABI metadata stubs only.
# No compiler fallback, dynamic lookup or unresolved symbols allowed.
xcrun --sdk iphoneos ld -arch arm64 -platform_version ios 18.0 "$sdk_ver" -syslibroot "$out/stubs" -L "$out/stubs/usr/lib" -F "$out/stubs/System/Library/Frameworks" -e _main -lSystem -lobjc -lz "${fw[@]}" "$out/public-probe.o" -o "$out/metadata-sdk-probe"
xcrun otool -L "$out/metadata-sdk-probe" > "$out/metadata-probe-install-names.txt"
xcrun otool -l "$out/metadata-sdk-probe" > "$out/metadata-probe-load-commands.txt"
# The real SDK and metadata-only subset must produce identical dylib install
# names/current/compatibility versions for the same synthetic linker inputs.
python3 - "$out/official-probe-install-names.txt" "$out/metadata-probe-install-names.txt" <<'PYTHON'
import sys
def deps(path):
 return {line.strip() for line in open(path).read().splitlines()[1:] if line.strip()}
a,b=map(deps,sys.argv[1:])
if a!=b:raise SystemExit('SDK dependency ABI mismatch: '+str(sorted(a^b)))
PYTHON
# Artifact only JSON ABI metadata and textual audit; never emit SDK files,
# public probe object/executable, or original SDK content.
printf 'PASS Apple real SDK link and exact target metadata stub link of synthetic public probe. No device/game execution.\n' > "$out/validation.txt"
cat "$out/validation.txt"
