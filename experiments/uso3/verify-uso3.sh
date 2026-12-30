#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
libs=()
if [[ "$(uname -s)" != Darwin ]]; then libs+=(-lcrypto); fi
"${CC:-cc}" -std=c11 -O2 -Wall -Wextra -Werror -pedantic -Wno-deprecated-declarations uso3_wire.c test_uso3_loopback.c "${libs[@]}" -o "$tmp/uso3"
"$tmp/uso3"
