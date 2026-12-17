#!/bin/bash
set -euo pipefail

ssh_options=(
    -o HostKeyAlias=bz-reverse-client
    -o HostKeyAlgorithms=ssh-ed25519
    -p 2222
)

if (( $# <= 1 )); then
    exec ssh "${ssh_options[@]}" root@127.0.0.1 "$@"
fi

# SSH sends one command string. Quote each word for the remote shell.
remote_command=
for arg in "$@"; do
    remote_command+=" '${arg//\'/\'\\\'\'}'"
done

exec ssh "${ssh_options[@]}" root@127.0.0.1 "$remote_command"
