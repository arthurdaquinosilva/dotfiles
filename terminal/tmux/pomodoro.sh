#!/usr/bin/env bash
# Pomodoro timer for the tmux status bar.
#
# Usage: pomodoro.sh <command> [client]
#   status    print the status bar segment (nothing when idle)
#   toggle    start, pause or resume; also accepts the "break"/"start" prompts
#   start     start a work timer
#   restart   restart the current work timer
#   skip      end the current timer early
#   cancel    stop and reset the interval count
#   menu      choose the times step by step
#   custom    type the times
#
# `status` runs every second, so it only reads two files and calls `date`.
# It never writes: a finished timer is simply one whose end time has passed.

SELF="$(cd "${BASH_SOURCE[0]%/*}" && pwd)/${BASH_SOURCE[0]##*/}"

# "work break intervals long_break" (minutes, except intervals)
SETTINGS="$HOME/.config/pomodoro/settings"
# "phase end left count": phase is work|break; end is an epoch time;
# left is the remaining seconds while paused, or "-" while running
STATE_DIR="${POMODORO_STATE_DIR:-/tmp/pomodoro-$UID}"
STATE="$STATE_DIR/state"

RED="#[fg=#f7768e]" GREEN="#[fg=#9ece6a]" YELLOW="#[fg=#e0af68]"

# ============================================================================
# STATE
# ============================================================================

work=25 break=5 intervals=4 long_break=25
[ -r "$SETTINGS" ] && read -r work break intervals long_break <"$SETTINGS"

phase=idle end=0 left=- count=0
[ -r "$STATE" ] && read -r phase end left count <"$STATE"

now=0
[ "$phase" = idle ] && [ "${1:-status}" = status ] || now=$(date +%s)

save_settings() {
  mkdir -p "${SETTINGS%/*}"
  echo "$work $break $intervals $long_break" >"$SETTINGS"
}

# Written through a rename so `status` never sees a half-written file
save_state() {
  mkdir -p "$STATE_DIR"
  echo "$phase $end $left $count" >"$STATE.$$" && mv -f "$STATE.$$" "$STATE"
}

is_paused() { [ "$left" != - ]; }
is_finished() { ! is_paused && [ "$now" -ge "$end" ]; }

# ============================================================================
# COMMANDS
# ============================================================================

# run <phase> <minutes>
run() {
  phase="$1" end=$((now + $2 * 60)) left=-
  save_state
}

start_work() {
  # Starting over an unfinished work timer replaces it instead of counting twice
  if [ "$phase" != work ] || is_finished; then
    [ "$count" -ge "$intervals" ] && count=0
    count=$((count + 1))
  fi
  run work "$work"
}

# shellcheck disable=SC2104 # "break" is an argument here, not the keyword
start_break() {
  if [ "$count" -ge "$intervals" ]; then
    run break "$long_break"
  else
    run break "$break"
  fi
}

toggle() {
  if [ "$phase" = idle ]; then
    start_work
  elif is_paused; then
    end=$((now + left)) left=-
    save_state
  elif ! is_finished; then
    left=$((end - now))
    save_state
  elif [ "$phase" = work ]; then
    start_break
  else
    start_work
  fi
}

restart() {
  [ "$count" -gt 0 ] || count=1
  run work "$work"
}

skip() {
  [ "$phase" = idle ] && return
  end="$now" left=-
  save_state
}

status() {
  local color label seconds
  [ "$phase" = idle ] && return

  if is_finished; then
    # Prompt for what comes next
    if [ "$phase" = work ]; then printf 'break'; else printf 'start'; fi
  else
    if is_paused; then
      color="$YELLOW" label=PAUSE seconds="$left"
    else
      seconds=$((end - now))
      if [ "$phase" = work ]; then color="$RED" label=POMO; else color="$GREEN" label=DONE; fi
    fi
    printf '%s⏲ %s: %02d:%02d' "$color" "$label" $((seconds / 60)) $((seconds % 60))
  fi
  printf ' [%s/%s]' "$count" "$intervals"
}

# ============================================================================
# SETUP MENU
# ============================================================================
# display-menu does not wait for a choice, so each item opens the next step.

# show_menu <title> <display-menu items...>
show_menu() {
  local title="$1"
  shift
  tmux display-menu -c "$client" -x R -y S -T " $title " "$@"
}

# choose <title> <setting> <unit> <next step> <choices...>
choose() {
  local title="$1" setting="$2" unit="$3" next="$4" n
  shift 4
  local current="${!setting}"
  local items=("$current $unit (current)" "" "run-shell \"'$SELF' menu '$client' $next\"" "")
  for n in "$@"; do
    items+=("$n $unit" "" "run-shell \"'$SELF' menu '$client' $next $setting $n\"")
  done
  show_menu "$title" "${items[@]}"
}

# menu [step] [setting value]: save the previous choice, then show the step
menu() {
  case "$2" in
    work | break | intervals | long_break)
      printf -v "$2" '%s' "$3"
      save_settings
      ;;
  esac

  case "${1:-work}" in
    work) choose "Pomodoro" work minutes break 15 20 25 30 40 50 ;;
    break) choose "Break" break minutes intervals 5 10 15 20 30 ;;
    intervals) choose "Intervals" intervals intervals long_break 2 3 4 5 6 ;;
    long_break) choose "Long break" long_break minutes confirm 5 10 15 20 30 ;;
    confirm) show_menu "Start Pomodoro?" "Yes" "" "run-shell \"'$SELF' start\"" "No" "" "" ;;
  esac
}

custom() {
  tmux command-prompt -t "$client" \
    -I "$work,$break,$intervals,$long_break" \
    -p "Pomodoro (mins):,Break (mins):,Intervals:,Long break (mins):" \
    "run-shell \"'$SELF' set '$client' '%1' '%2' '%3' '%4'\""
}

# set_all <work> <break> <intervals> <long_break>
set_all() {
  local n
  for n in "$1" "$2" "$3" "$4"; do
    if ! [[ "$n" =~ ^[1-9][0-9]{0,2}$ ]]; then
      tmux display-message -c "$client" "Pomodoro: times must be whole numbers from 1 to 999"
      return
    fi
  done
  work="$1" break="$2" intervals="$3" long_break="$4"
  save_settings
  menu confirm
}

# ============================================================================

command="${1:-status}"
client="$2"
shift 2 2>/dev/null || shift $#

case "$command" in
  status) status; exit ;;
  toggle) toggle ;;
  start) start_work ;;
  restart) restart ;;
  skip) skip ;;
  cancel) rm -f "$STATE" ;;
  menu) menu "$@" ;;
  custom) custom ;;
  set) set_all "$@" ;;
  *) echo "pomodoro.sh: unknown command: $command" >&2; exit 1 ;;
esac
[ -n "$TMUX" ] && tmux refresh-client -S 2>/dev/null
exit 0
