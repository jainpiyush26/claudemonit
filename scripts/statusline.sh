#!/bin/sh
# Claude Code status line hook for claudemonit. Saves the JSON Claude Code sends
# so the app can read it, and prints nothing.
dir="$HOME/Library/Application Support/claudemonit"
mkdir -p "$dir" || exit 0
umask 077
input=$(cat)

save() {
  printf '%s' "$input" >"$dir/$1.$$" && mv -f "$dir/$1.$$" "$dir/$1"
}

save session.json
# Limits are absent before a session's first reply; keep the last known ones.
case $input in
*'"rate_limits"'*) save limits.json ;;
esac
exit 0
