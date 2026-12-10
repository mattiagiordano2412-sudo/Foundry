#!/usr/bin/env bash
set -euo pipefail
pack=$(realpath -e "$1")
dir=$(cd -- "$(dirname -- "$0")" && pwd)
selector=$2
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
play() {
    local name=$1 script=$2
    shift 2
    mkdir -p "$tmp/$name"/{data,cache,config}
    XDG_DATA_HOME="$tmp/$name/data" XDG_CACHE_HOME="$tmp/$name/cache" XDG_CONFIG_HOME="$tmp/$name/config" \
      godot --headless --fixed-fps 60 --main-pack "$pack" --script "$dir/tests/$script.gd" -- --island-mobile "$@" 2>&1 | tee "$tmp/$name.log"
    if grep -qE '^(FAIL|SCRIPT ERROR|ERROR:)' "$tmp/$name.log"; then return 1; fi
}
case "$selector" in
  roof) play roof playthrough --roof;;
  miss) play miss playthrough --miss;;
  reload) play ground playthrough --save; play ground playthrough --resume; play ground playthrough --complete;;
  jam-reload) play jam playthrough --save-before; play jam playthrough --resume-before;;
  life) play duke lifecycle; play swan lifecycle --swan;;
  fresh) play fresh fresh;;
  *) printf "Suite non valida: %s\n" "$selector" >&2; exit 2;;
esac
