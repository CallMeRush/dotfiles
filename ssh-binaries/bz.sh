#!/bin/bash
tmux set -g @profile-accent "${TMUX_BZ:-blue}"
ssh a84426610@192.168.100.246
tmux set -g @profile-accent "${TMUX_BASE:-colour13}"

