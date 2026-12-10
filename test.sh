#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "$0")" && pwd)
pack=$(realpath -e -- "${1:?Indica il PCK originale della build 163}")
python3 "$project_dir/preflight/preflight.py" "$pack"
profile=$(mktemp -d)
trap 'rm -rf -- "$profile"' EXIT

play() {
    local name=$1
    shift
    XDG_DATA_HOME="$profile/$name/data" \
      XDG_CACHE_HOME="$profile/$name/cache" \
      XDG_CONFIG_HOME="$profile/$name/config" \
      "${GODOT:-godot}" --headless --fixed-fps 60 --main-pack "$pack" \
      --script "$project_dir/tests/playthrough.gd" -- --island-mobile --empty "$@" 2>&1 |
      tee "$profile/last.log"
    if rg -q '^(FAIL|SCRIPT ERROR)' "$profile/last.log"; then
        return 1
    fi
}

play roof --roof
play missed --miss
play ground --save
play ground --resume
play ground --complete
