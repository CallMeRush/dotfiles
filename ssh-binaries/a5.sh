#!/bin/bash
tmux set -g @profile-accent "${TMUX_BZ:-blue}"
ssh bz -t 'docker exec -it univpn-a5-a84426610 vpn-ssh'
tmux set -g @profile-accent "${TMUX_BASE:-colour13}"

