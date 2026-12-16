#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C TZ=UTC

mint=$'\e[1;36m'
blue=$'\e[34m'
reset=$'\e[0m'
started=$BASH_MONOSECONDS
printf -v run 'Run %08x' "$SRANDOM"

if [[ -n ${TMUX:-} ]]; then
  tmux set-option -t '=monitor:' status off
fi
trap 'printf "\e[0m\e[?7h\e[?25h"' EXIT
trap 'exit 0' HUP INT TERM
printf '\e[?25l\e[?7l'

# Paint one frame in place, clearing only the unused ends of lines.
row() {
  local text
  (( y < height )) || return 0
  # Each caller supplies a literal format; process names are data arguments.
  # shellcheck disable=SC2059
  printf -v text "$@"
  frame+=$'\e['"$((++y));1H$indent$text"$'\e[0m\e[K'
}

process_row() {
  local name_width=$((mid - ${#3} - 1)) right=$((width - mid)) age=''
  if (( width >= 48 )); then
    printf -v age '%*s' "$((right / 2))" "$4"
    right=$((right - right / 2))
  fi
  row '%s%-*.*s %s%s%*s' "$1" "$name_width" "$name_width" "$2" "$3" "$age" "$right" "$5"
}

while :; do
  height=${LINES:-24}
  width=$((${COLUMNS:-80} - 4))
  indent='  '
  if (( width < 30 )); then width=30; indent=' '; fi
  if (( width > 68 )); then width=68; fi
  mid=$((width / 2 + 2))
  if (( mid < 19 )); then mid=19; fi
  frame='' y=0

  printf -v clock '%(%T)T UTC' -1
  if (( height >= 16 )); then row ''; fi
  row '%sContainer monitor%s%*s' "$mint" "$reset" "$((width - 17))" "$clock"
  row '%s%s%*s' "$run" "$mint" "$((width - ${#run}))" "Elapsed $((BASH_MONOSECONDS - started))s"

  # Only use a private, non-root cgroup v2 mount, never host totals.
  memory=n/a tasks=n/a cpu=n/a
  cg=/sys/fs/cgroup
  read -r group 2>/dev/null < /proc/self/cgroup || group=''
  if [[ -r $cg/cgroup.type && $group == '0::/' ]]; then
    if read -r bytes 2>/dev/null < "$cg/memory.current"; then
      printf -v memory '%.1f MB' "${bytes}e-6"
    fi
    read -r tasks 2>/dev/null < "$cg/pids.current" || tasks=n/a
    if read -r key usec 2>/dev/null < "$cg/cpu.stat" && [[ $key == usage_usec ]]; then
      printf -v cpu '%.2fs' "${usec}e-6"
    fi
  fi
  row ''
  row '%s%-*s%5s%*s' "$blue" "$((mid - 5))" MEMORY TASKS "$((width - mid))" 'CPU TIME'
  row '%-*s%8s%*s' "$((mid - 8))" "$memory" "$tasks" "$((width - mid))" "$cpu"

  count=$((height - y - 4))
  if (( count > 0 )); then
    if (( count > 6 )); then count=6; fi
    row ''
    process_row "$blue" PROCESS PID AGE 'RSS MB'
    # Exclude the sampler itself. comm contains names, not command arguments.
    while read -r pid kb age name; do
      if [[ -n $group ]]; then
        read -r process_group 2>/dev/null < "/proc/$pid/cgroup" || continue
        [[ $process_group == "$group" ]] || continue
      fi
      printf -v rss '%.1f' "$((kb * 1024))e-6"
      process_row '' "${name//[^[:print:]]/?}" "$pid" "${age}s" "$rss"
      (( --count )) || break
    done < <(exec ps -ww --deselect -p "$BASHPID" -o pid=,rss=,etimes=,comm= --sort=-rss)
  fi

  row ''
  if (( width >= 42 )); then
    row 'Close this tab and return to the same run.'
  else
    row 'Close tab. Return to this run.'
  fi
  printf '%s\e[J' "$frame"
  sleep 1
done
