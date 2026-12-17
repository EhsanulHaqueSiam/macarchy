#!/usr/bin/env bash
source "$HOME/.config/sketchybar/theme.sh"
# Omarchy's system-update counter: brew + App Store + mise, summed.
# NO_AUTO_UPDATE keeps brew off the network; mise reads its remote-version cache.
# sketchybar's children inherit SIGCHLD ignored, which crashes brew ("exitstatus for
# nil") and counted 0. Bash cannot reset an inherited ignore, so perl does it.
brew() { HOMEBREW_NO_AUTO_UPDATE=1 perl -e '$SIG{CHLD}="DEFAULT"; exec @ARGV' brew "$@" 2>/dev/null; }
# Pinned formulae are skipped by the click's `brew upgrade`, so counting them
# left a number the click could never clear.
b=$(brew outdated --quiet | /usr/bin/grep -vxF -f <(brew list --pinned) | /usr/bin/grep -c .)
a=$(mas outdated 2>/dev/null | /usr/bin/grep -c .)
m=$(mise outdated --json 2>/dev/null | jq 'length' 2>/dev/null)
n=$(( ${b:-0} + ${a:-0} + ${m:-0} ))
if [ "$n" -gt 0 ]; then
  sketchybar --set "$NAME" drawing=on label="$n"
else
  sketchybar --set "$NAME" drawing=off
fi
