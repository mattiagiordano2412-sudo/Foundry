#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
net="../../simulator-smoke/online-prep/native-wire"
libs=(-lm)
if [[ "$(uname -s)" != Darwin ]]; then libs+=(-lcrypto); fi
flags=(-std=c11 -O2 -Wall -Wextra -Werror -pedantic -Wno-deprecated-declarations -I"$net" -I.)
cc="${CC:-cc}"
"$cc" "${flags[@]}" "$net/uso2_wire.c" uso4_wire.c test_uso4_loopback.c "${libs[@]}" -o "$tmp/uso4"
"$tmp/uso4"
"$cc" "${flags[@]}" "$net/uso2_wire.c" uso4_wire.c uso4_rig.c "$net/palette_math.c" "$net/pose_extract.c" test_uso4_rig.c "${libs[@]}" -o "$tmp/rig"
"$tmp/rig"
"$cc" "${flags[@]}" shared_objective.c test_shared_objective.c -o "$tmp/objective"
"$tmp/objective"
"$cc" "${flags[@]}" "$net/uso2_wire.c" uso4_wire.c shared_objective.c test_authority_integration.c "${libs[@]}" -o "$tmp/authority"
"$tmp/authority"
"$cc" "${flags[@]}" "$net/uso2_wire.c" uso4_wire.c uso4_rig.c "$net/palette_math.c" "$net/pose_extract.c" shared_objective.c coop_session.c coop_render_bridge.c test_coop_session.c "${libs[@]}" -o "$tmp/session"
"$tmp/session"
"$cc" "${flags[@]}" "$net/uso2_wire.c" uso4_wire.c uso4_rig.c "$net/palette_math.c" "$net/pose_extract.c" "$net/test_peer_pose_uso4_adapter.c" "${libs[@]}" -o "$tmp/peer"
"$tmp/peer"
