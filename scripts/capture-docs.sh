#!/usr/bin/env bash
# Generate the screenshots and GIFs in docs/, then add the gallery to README.md.
#
# RUN THIS ON THE MAC ITSELF, in your own GUI session:
#     make docs        (or)   ./scripts/capture-docs.sh
#
# It cannot run over ssh. macOS gates screen capture behind a Screen Recording
# grant, and that cannot be given to sshd from the command line, so screencapture
# just fails with "could not create image from display".
#
# It opens throwaway Rex windows on an empty workspace, captures the bar and
# the tiling behaviour, records a short clip of workspace switching and split
# flipping, converts it to a GIF, then closes what it opened.
set -uo pipefail
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$REPO/docs"; mkdir -p "$OUT"
SM=/opt/homebrew/bin/spaceman
SC=/usr/sbin/screencapture

bounds=$(osascript -e 'tell application "Finder" to get bounds of window of desktop')
W=$(printf '%s' "$bounds" | awk -F', ' '{print $3}')
echo "display width ${W}"

# Only ever touch EMPTY workspaces. The demo recording must not pan across
# real windows: these images are meant to be publishable.
EMPTY=""
for c in 8 9 7 6 5 4; do
  "$HOME/.local/bin/macarchy" ws-empty "$c" && EMPTY="$EMPTY $c"
done
set -- $EMPTY
WS="${1:-}"
[ -z "$WS" ] && { echo "no empty workspace free; close something and retry" >&2; exit 1; }
TOUR="$WS ${2:-$WS} ${3:-$WS}"
echo "demo workspace $WS; tour across$EMPTY (all empty, so nothing of yours is filmed)"

shot(){ sleep 1.2; $SC -x -o "$OUT/$1.png"; echo "  $1.png"; }
crop(){ sleep 1.2; $SC -x -R"$2" "$OUT/$1.png"; echo "  $1.png"; }
# A Spaceman command, as its chord would run it.
fire(){ $SM ctl $1 >/dev/null 2>&1; sleep 1.2; }

$SM ctl switch "$WS"; sleep 1
for i in 1 2 3; do "$HOME/.local/bin/omarchy-mac-run"; sleep 2.5; done
$SM ctl switch "$WS"; sleep 2

echo "stills:"
crop bar "0,0,${W},30"
shot tiling-dwindle
fire layout;                    shot tiling-vertical-split
fire layout
fire "move-direction left";     shot tiling-mixed-split
fire balance
fire fullscreen;                shot tiling-fullscreen-layout
fire fullscreen

echo "recording:"
rm -f /tmp/macarchy-demo.mov
$SC -v -V 16 -x -C /tmp/macarchy-demo.mov &
REC=$!
sleep 2
# Workspace hops stay inside the empty set, then layout work on the demo one.
for w in $TOUR; do fire "switch $w"; done
fire "switch $WS"
for b in layout layout "move-direction left" balance fullscreen fullscreen; do fire "$b"; done
wait $REC 2>/dev/null

echo "gif:"
ffmpeg -y -i /tmp/macarchy-demo.mov \
  -vf "fps=10,scale=900:-2:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse" \
  "$OUT/demo.gif" >/dev/null 2>&1 && echo "  demo.gif ($(du -h "$OUT/demo.gif" | cut -f1))"
rm -f /tmp/macarchy-demo.mov

echo "cleanup:"
# The demo terminals are the focused window each time round; ⌥W's helper closes it.
for _ in 1 2 3; do "$HOME/.local/bin/omarchy-mac-window" close 2>/dev/null; sleep 0.6; done
$SM ctl switch 1 >/dev/null 2>&1
echo "  done"

# Only add the gallery once the images exist, so the published README never
# shows broken image links.
/usr/bin/python3 "$REPO/scripts/_gallery.py" "$REPO"

echo
echo "Now commit them:"
echo "  cd $REPO && git add -A && git commit -m 'Add screenshots and demo gif' && git push"
