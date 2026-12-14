#!/bin/bash
tmux set -g @profile-accent "${TMUX_GZ:-green}"
case $1 in
    a2)
        ssh gz-a2
        ;;
    a3)
        ssh gz-a3
        ;;
    161)
        ssh gz-161
        ;;
    171)
        ssh gz-171
        ;;
    pod)
        ssh gz-pod
        ;;
    *)
        echo "Remote not recognised."
        ;;
esac
tmux set -g @profile-accent "${TMUX_BASE:-colour13}"

