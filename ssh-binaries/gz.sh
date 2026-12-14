#!/bin/bash
tmux set -g @profile-accent "${TMUX_GZ:-green}"
ssh gz
tmux set -g @profile-accent "${TMUX_BASE:-colour13}"

