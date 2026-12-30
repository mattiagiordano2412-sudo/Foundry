#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
libs=(-lm)
if [[ "$(uname -s)" != Darwin ]]; then libs+=(-lcrypto);fi
cc -std=c11 -Wall -Wextra -Werror -Wno-deprecated-declarations uso2_wire.c test_uso2.c "${libs[@]}" -o "$tmp/wire"
"$tmp/wire" "$tmp/wire.bin"
cc -std=c11 -Wall -Wextra -Werror -Wno-deprecated-declarations uso2_wire.c uso2_relay.c test_relay.c "${libs[@]}" -o "$tmp/relay"
"$tmp/relay"
cc -std=c11 -Wall -Wextra -Werror -Wno-deprecated-declarations uso2_wire.c pose_packet.c ../palette_math.c ../pose_extract.c test_pose_packet.c "${libs[@]}" -o "$tmp/pose"
"$tmp/pose"
PYTHONPATH=.. python3 - "$tmp/wire.bin" <<'PY'
from online_ref import Frame,Pose,encode,decode
from pathlib import Path
import sys
key=bytes(range(32));room=b'1'*16;p=Pose(0,7.5,0,0,0,0,1,0,0,1,(0,8,20),(0,0,0))
f=Frame(2,1,room,0xffffffff,42,p,1,2,'Player 2')
data=Path(sys.argv[1]).read_bytes()
assert data==encode(f,key) and decode(data,key,room)==f
print('native wire byte-for-byte identical Python reference incl HMAC PASS')
PY
if [[ "$(uname -s)" == Darwin ]] && xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1; then
 sdk=$(xcrun --sdk iphoneos --show-sdk-path)
 for f in uso2_wire.c uso2_relay.c pose_packet.c lan.c pairing.c duo_link.c duo_config.c ../palette_math.c ../pose_extract.c; do
  xcrun --sdk iphoneos clang -target arm64-apple-ios18.0 -isysroot "$sdk" -std=c11 -D_DARWIN_C_SOURCE -Wall -Wextra -Werror -Wno-deprecated-declarations -c "$f" -o "$tmp/$(basename "$f").o"
 done
 xcrun --sdk iphoneos clang -target arm64-apple-ios18.0 -isysroot "$sdk" -fobjc-arc -D_DARWIN_C_SOURCE -Werror -Wno-deprecated-declarations -c USMDuoLobby.m -o "$tmp/lobby.o"
 echo 'Actual Apple iPhone SDK native online source and lobby compiled; no game/network execution claim'
fi

cc -std=c11 -Wall -Wextra -Werror -Wno-deprecated-declarations lan.c uso2_wire.c test_lan.c "${libs[@]}" -o "$tmp/lan"
"$tmp/lan"
cc -std=c11 -Wall -Wextra -Werror palette_math.c pose_extract.c test_playout_dex.c -lm -o "$tmp/playout"
"$tmp/playout"
cc -std=c11 -O1 -Wall -Wextra -Werror -Wno-unused-function -Wno-deprecated-declarations uso2_wire.c palette_math.c pose_extract.c test_peer_pose_bank.c "${libs[@]}" -o "$tmp/peer-bank"
"$tmp/peer-bank"

cc -std=c11 -D_POSIX_C_SOURCE=200809L -Wall -Wextra -Werror -Wno-deprecated-declarations pairing.c test_pairing.c "${libs[@]}" -o "$tmp/pairing"
"$tmp/pairing"

cc -std=c11 -D_POSIX_C_SOURCE=200809L -Wall -Wextra -Werror -Wno-deprecated-declarations duo_config.c pairing.c uso2_wire.c test_config.c -pthread "${libs[@]}" -o "$tmp/config"
"$tmp/config"

# Differential byte-exact jitter replay: same clock, cached transforms vs original.
cc -std=c11 -O2 -ffp-contract=off -Wall -Wextra -Werror -DSANS_SERVO test_exact.c pose_extract.c palette_math.c -lm -o "$tmp/pose-base"
cc -std=c11 -O2 -ffp-contract=off -Wall -Wextra -Werror test_exact.c pose_extract.c palette_math.c -lm -o "$tmp/pose-cached"
"$tmp/pose-base" > "$tmp/pose-base.txt"
"$tmp/pose-cached" > "$tmp/pose-cached.txt"
cmp "$tmp/pose-base.txt" "$tmp/pose-cached.txt"
cat "$tmp/pose-cached.txt"
