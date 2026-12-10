#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
    printf 'Uso: %s /percorso/Unhinged-163-runtime-Godot.pck [opzioni Godot]\n' "$0" >&2
    exit 2
fi
project_dir=$(cd -- "$(dirname -- "$0")" && pwd)
pack=$(realpath -e -- "$1")
shift
expected=11a179fdc78e5d274ffeb5ec5a0c316a4d5277e10330a9f08a0d0bd1daef3262
if ! printf '%s  %s\n' "$expected" "$pack" | sha256sum --status -c -; then
    printf 'Il PCK non corrisponde alla build 163 originale.\n' >&2
    exit 1
fi
exec "${GODOT:-godot}" "$@" --main-pack "$pack" --script "$project_dir/launch.gd" -- --island-mobile --empty
