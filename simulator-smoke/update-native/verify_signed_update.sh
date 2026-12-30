#!/usr/bin/env bash
# Host source-only tests on the effective generated R11 updater (after adaptation & overlays).
# No external connection, real game files, production key or native executable required.
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "${1:-$script_dir/../..}" && pwd)"
cd "$root"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
upd="$root/port-runtime/update-native"
logic="$root/port-runtime/integration/r10-logic"
test="$root/simulator-smoke/update-native"
[[ -f "$upd/usm_update.c" && -f "$upd/control_policy.h" && -f "$upd/title_theme.h" ]] || {
    echo 'Generate the effective R11 source tree before running this test.' >&2; exit 1;
}
cc=(${CC:-cc})
flags=(-std=c11 -D_GNU_SOURCE -DUSM_CORE_SOURCE_TEST_EMPTY=1 -DUSM_CORE_LEGACY_ENABLE=0 -DUSM_CORE_SWING_ENABLE=0 -DUSM_CORE_MATH_ENABLE=0 -ffunction-sections -fdata-sections -I"$upd" -I"$logic" -I"$root/upstream/src/recomp")
# Compiler/linker flags below target Linux host QA (GNU section GC and OpenSSL libcrypto).
# The explicit empty core fixture cannot enable any native runtime contract.
"${cc[@]}" "${flags[@]}" -Wl,--gc-sections "$test/test_shard_url.c" "$upd/shard_url.c" -o "$work/shard"
"$work/shard"
"${cc[@]}" "${flags[@]}" -Wl,--gc-sections "$test/test_open_regular.c" -o "$work/regular"
"$work/regular"
src=(usm_update update_store dispatch_build_id external_catalog shard_manifest script_record script_guard content_overlay core_aggregate dispatch_vm)
files=()
for f in "${src[@]}"; do files+=("$upd/$f.c"); done
"${cc[@]}" "${flags[@]}" -Wl,--gc-sections "$root/simulator-smoke/core-fixtures/test_signed_update.c" "$root/simulator-smoke/core-fixtures/source_test_empty.c" "${files[@]}" -lcrypto -lm -o "$work/signed"
"$work/signed" "$work"
