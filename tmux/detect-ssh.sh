if ! command_in_pane=$(tmux display-message -p -t "$1" '#{pane_current_command}'); then
    exit 0
fi

case "$command_in_pane" in
    bz*) color=colour117 ;;
    gz*) color=colour120 ;;
    *) color=colour218 ;;
esac

tmux set -g status-style "bg=$color,fg=colour235"
