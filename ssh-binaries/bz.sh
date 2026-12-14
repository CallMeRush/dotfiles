#!/bin/bash
tmux set -g @profile-accent "${TMUX_BZ:-blue}"
ssh bz
tmux set -g @profile-accent "${TMUX_BASE:-colour13}"

