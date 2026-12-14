#!/bin/bash
tmux set -g status-style "bg=$TMUX_BZ,fg=black"
ssh bz -t 'docker exec -it univpn-a5-a84426610 vpn-ssh'
tmux set -g status-style "bg=$TMUX_BASE,fg=black"

