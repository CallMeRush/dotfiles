#!/bin/sh
set -eu

cd "$(dirname -- "$0")"

if ! command -v shc >/dev/null 2>&1; then
    printf '%s\n' 'Install shc before building the SSH shortcuts.' >&2
    exit 1
fi

mkdir -p bin
shc -vrf bz.sh -o bin/bz
shc -vrf gz.sh -o bin/gz
shc -vrf tunnel-gz.sh -o bin/tunnel-gz
shc -vrf a5.sh -o bin/a5

shc -vrf reverse-bz-from-bz.sh -o bin/reverse-bz-from-bz
shc -vrf reverse-bz-from-gz -o bin/reverse-bz-from-gz
