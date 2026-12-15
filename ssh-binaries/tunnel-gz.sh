#!/bin/bash
# Reverse tunnels for the remote NPU fleet.
#
# Each tunnel asks $IP_BZ to listen on LOCAL_PORT and forwards what arrives
# there, through the machine running this script, to IP_GZ:REMOTE_PORT. So the
# boxes become `ssh -p <LOCAL_PORT> <user>@localhost` on the consuming side.
#
# USAGE
#   tunnel-gz                      interactive target selector
#   tunnel.sh list                 active tunnels, one per line
#   tunnel.sh kill [name|group]    kill all tunnels, or just those
#   tunnel.sh <name>               start one tunnel  (a2, a3, 161, 171, pod, a5-54-87, ...)
#   tunnel.sh a5                   start ALL 16 A5 tunnels at once
#   tunnel.sh all                  start every tunnel in the table

HUAWEI_ID=a84426610

IP_BZ=192.168.100.246


# Seconds between launches. Opening the A5 group fires 16 handshakes at the
# SAME sshd on $IP_BZ; arriving together they trip its MaxStartups limit and the
# overflow is dropped before key exchange ("kex_exchange_identification:
# Connection reset by peer"). Spacing them out costs a few seconds and removes
# the failure entirely.
STAGGER=${STAGGER:-0.5}


# name        ip              local_port  remote_port  user-on-$IP_BZ
TUNNELS=(
    "a2        71.14.10.104    12002   22      $HUAWEI_ID"
    "a3        80.48.17.194    12003   22      $HUAWEI_ID"
    "a3-new    80.48.17.185    12013   22      $HUAWEI_ID"
    "a3-secret 61.47.17.187    12033   22      $HUAWEI_ID"
    "161       141.61.33.161   12161   22      $HUAWEI_ID"
    "171       141.61.33.171   12171   22      $HUAWEI_ID"
    "pod       141.61.48.253   12253   10080   $HUAWEI_ID"
    "gz-a5     80.48.17.175    12005   22      $HUAWEI_ID"

    # A5 fleet. Port = 13500 + last octet (141.61.54.x) or 13900 + last octet
    # (141.61.95.x), so the port names the box and nothing collides with the
    # 12xxx ports above.
    "a5-54-87  141.61.54.87    13587   22      $HUAWEI_ID"
    "a5-54-91  141.61.54.91    13591   22      $HUAWEI_ID"
    "a5-54-95  141.61.54.95    13595   22      $HUAWEI_ID"

    "a5-54-99  141.61.54.99    13599   22      $HUAWEI_ID"
    "a5-54-127 141.61.54.127   13627   22      $HUAWEI_ID"
    "a5-54-131 141.61.54.131   13631   22      $HUAWEI_ID"
    "a5-54-135 141.61.54.135   13635   22      $HUAWEI_ID"
    "a5-54-139 141.61.54.139   13639   22      $HUAWEI_ID"
    "a5-95-18  141.61.95.18    13918   22      $HUAWEI_ID"
    "a5-95-22  141.61.95.22    13922   22      $HUAWEI_ID"
    "a5-95-26  141.61.95.26    13926   22      $HUAWEI_ID"

    "a5-95-30  141.61.95.30    13930   22      $HUAWEI_ID"
    "a5-95-58  141.61.95.58    13958   22      $HUAWEI_ID"
    "a5-95-62  141.61.95.62    13962   22      $HUAWEI_ID"
    "a5-95-66  141.61.95.66    13966   22      $HUAWEI_ID"
    "a5-95-70  141.61.95.70    13970   22      $HUAWEI_ID"
)

# ---------------------------------------------------------------- table access

# All names, or only those matching a prefix group ("a5" -> every a5-* name).
tunnel_names() {
    local want="${1:-}" entry name
    for entry in "${TUNNELS[@]}"; do
        read -r name _ <<<"$entry"
        case "$want" in
            ""|all)  echo "$name" ;;
            "$name") echo "$name" ;;
            *)       [[ $name == "$want"-* ]] && echo "$name" ;;
        esac
    done
}

# Echo "ip local_port remote_port user" for a name, or fail.
tunnel_fields() {
    local entry name ip lport rport user
    for entry in "${TUNNELS[@]}"; do
        read -r name ip lport rport user <<<"$entry"
        [[ $name == "$1" ]] && { echo "$ip $lport $rport $user"; return 0; }
    done

    return 1
}

# Name of whichever tunnel owns a local port (for `list` / `kill` output).

name_for_port() {
    local entry name ip lport
    for entry in "${TUNNELS[@]}"; do
        read -r name ip lport _ <<<"$entry"
        [[ $lport == "$1" ]] && { echo "$name"; return 0; }
    done
    echo "?"
}


# "pid local_port" per live tunnel to $IP_BZ, read back from the -R argument
# itself rather than a hardcoded port list — so a new table row needs no edit here.
active_tunnels() {
    ps -C ssh -o pid=,args= 2>/dev/null | grep -- "@$IP_BZ" | sed -nE 's/^ *([0-9]+).* -R +([0-9]+):[0-9.]+:[0-9]+.*/\1 \2/p'

}


# ------------------------------------------------------------------- actions

start_tunnel() {
    local name="$1" ip lport rport user
    read -r ip lport rport user <<<"$(tunnel_fields "$name")" || {
        echo "  $name: not in the table" >&2; return 1
    }

    if active_tunnels | awk '{print $2}' | grep -qx "$lport"; then
        echo "  $name (port $lport): already up, skipped"

        return 0
    fi

    # Built as an array on ONE logical line: backslash continuations are the
    # thing that breaks when this script is copied or pasted by hand (a space
    # after a backslash makes `ssh` run with no arguments and the option lines

    # run as commands).
    # ExitOnForwardFailure makes a taken port a failure instead of a tunnel
    # that is up but forwards nothing.
    local opts=(-o BatchMode=yes -o ConnectTimeout=20 -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=3)
    ssh "${opts[@]}" -N -R "$lport:$ip:$rport" "$user@$IP_BZ" &
    echo "  $name: localhost:$lport -> $ip:$rport (pid $!)"
}

do_list() {
    local pid port found=0
    echo "Active tunnels:"
    while read -r pid port; do
        [[ -n $pid ]] || continue
        printf '  %-10s port %-6s pid %s\n' "$(name_for_port "$port")" "$port" "$pid"
        found=1
    done < <(active_tunnels)
    [[ $found == 1 ]] || echo "  (none)"
}

do_kill() {
    local want="${1:-all}" pid port pids=() names=()

    local -a wanted
    mapfile -t wanted < <(tunnel_names "$want")
    if [[ $want != all && ${#wanted[@]} -eq 0 ]]; then
        echo "Nothing matches '$want'." >&2; exit 1
    fi

    while read -r pid port; do
        [[ -n $pid ]] || continue
        local name; name="$(name_for_port "$port")"
        if [[ $want == all ]] || printf '%s\n' "${wanted[@]}" | grep -qx "$name"; then
            pids+=("$pid"); names+=("$name:$port")
        fi
    done < <(active_tunnels)

    if [[ ${#pids[@]} -eq 0 ]]; then
        echo "No matching tunnels to kill."; return 0
    fi
    echo "Killing: ${names[*]}"
    kill -9 "${pids[@]}"
}


# ---------------------------------------------------------------------- main

interactive_menu() (
    local page=0 rows cols per_page last first end i row key report terminal_mode input='' notice=''
    local LC_ALL=C
    local name ip lport rport user pid port selected status color
    local -A active

    if [[ ! -t 0 || ! -t 1 ]]; then
        echo "Usage: $0 {list|kill [name]|<name>|a5|all}" >&2
        return 1
    fi

    terminal_mode=$(stty -g) || return 1
    trap 'printf "\033[?1006l\033[?1000l\033[?1049l"; stty "$terminal_mode"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP
    stty -echo -icanon min 1 time 0 || return 1
    printf '\033[?1049h\033[?1000h\033[?1006h'

    while :; do
        read -r rows cols < <(stty size)
        per_page=$((rows > 6 ? rows - 6 : 1))
        last=$(( (${#TUNNELS[@]} - 1) / per_page ))
        ((page > last)) && page=$last
        first=$((page * per_page))
        end=$((first + per_page))
        ((end > ${#TUNNELS[@]})) && end=${#TUNNELS[@]}

        active=()
        while read -r pid port; do
            [[ -n $port ]] && active[$port]=1
        done < <(active_tunnels)

        printf '\033[H\033[2JReverse tunnels (%s/%s)\n' "$((page + 1))" "$((last + 1))"
        printf '%-3s %-12s %-15s %-11s %-6s %s\n' ID NAME 'TARGET IP' 'TARGET PORT' LISTEN STATE
        for ((i = first; i < end; i++)); do
            read -r name ip lport rport user <<<"${TUNNELS[i]}"
            status=off
            color=31
            if [[ ${active[$lport]:-} ]]; then
                status=on
                color=32
            fi
            printf '%-3s  \033[%sm%-10s\033[0m  %-15s %-11s  \033[%sm%-4s\033[0m  %s\n' \
                "$((i + 1))" "$color" "$name" "$ip" "$rport" "$color" "$lport" "$status"
        done
        printf '\nClick a row or enter its ID. [n] Next [p] Prev [r] Refresh [q] Quit\n'
        printf '%.*s\nID: %s' "$((cols - 1))" "$notice" "$input"

        selected=-1
        IFS= read -rsn1 key || return 0
        case "$key" in
            q) return 0 ;;
            n) ((page < last)) && ((page += 1)) ;;
            p) ((page > 0)) && ((page -= 1)) ;;
            r) notice='' ;;
            [0-9]) ((${#input} < 3)) && input+="$key"; continue ;;
            $'\177'|$'\b') input=${input%?}; continue ;;
            '') [[ -n $input ]] && selected=$((10#$input - 1)) ;;
            $'\033')
                IFS= read -rn1 -t 1 key && [[ $key == '[' ]] || continue
                report=''
                while IFS= read -rn1 -t 1 key; do
                    report+="$key"
                    [[ $key == [[:alpha:]~] || ${#report} -ge 30 ]] && break
                done
                if [[ $report == M ]]; then
                    # Legacy X10 mouse reports put three bytes after CSI M.
                    IFS= read -rN3 -t 1 report || continue
                    [[ ${report:0:1} == ' ' ]] || continue
                    printf -v row '%d' "'${report:2:1}"
                    row=$((row - 32))
                elif [[ $report =~ ^\<0\;[0-9]+\;([0-9]+)M$ ]]; then
                    row=$((10#${BASH_REMATCH[1]}))
                else
                    continue
                fi
                ((row >= 3 && row < 3 + end - first)) && selected=$((first + row - 3))
                ;;
        esac
        input=''
        if ((selected >= 0 && selected < ${#TUNNELS[@]})); then
            read -r name ip lport rport user <<<"${TUNNELS[selected]}"
            if [[ ${active[$lport]:-} ]]; then
                do_kill "$name"
            else
                start_tunnel "$name"
                sleep 1
            fi
            if active_tunnels | awk '{print $2}' | grep -qx "$lport"; then
                notice="$name is on."
            else
                notice="$name is off."
            fi
        fi
    done
)

case "${1:-}" in
    list)        do_list ;;

    kill)        do_kill "${2:-all}" ;;
    "")          interactive_menu ;;
    *)
        mapfile -t targets < <(tunnel_names "$1")
        if [[ ${#targets[@]} -eq 0 ]]; then
            echo "Remote '$1' not recognised, no tunnel created." >&2
            echo "Known: $(tunnel_names all | tr '\n' ' ')" >&2
            exit 1
        fi
        echo "Starting ${#targets[@]} tunnel(s):"
        first=1
        for t in "${targets[@]}"; do
            [[ $first == 1 ]] || sleep "$STAGGER"
            first=0
            start_tunnel "$t"
        done
        # Give ssh a moment to fail on a refused forward, then show the truth.
        sleep 3
        echo
        do_list
        ;;
esac

