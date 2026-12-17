#!/usr/bin/env bash
# Omarchy on macOS - one-command setup.
#   ./install.sh            everything
#   ./install.sh --no-brew  skip the Brewfile (fast re-link)
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
say(){ printf '\n\033[1m==> %s\033[0m\n' "$*"; }

[ "$(uname -s)" = Darwin ] || { echo "macOS only." >&2; exit 1; }

if [ "${1:-}" != "--no-brew" ]; then
  say "Homebrew"
  command -v brew >/dev/null 2>&1 || \
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  eval "$(/opt/homebrew/bin/brew shellenv)"
  say "Packages"
  # Homebrew will not load third-party tap formulae until they are trusted, and
  # `brew bundle` fails outright without it. Tap and trust first.
  for t in felixkratz/formulae nikitabobko/tap smudge/smudge asmvik/formulae dimentium/autoraise; do
    brew tap "$t" >/dev/null 2>&1 || true
    brew trust --tap "$t" >/dev/null 2>&1 || true
  done
  brew bundle --file="$REPO/Brewfile"
  # brew bundle skips an installed formula even when it was built without the
  # options the Brewfile asks for, so an older install keeps an AutoRaise with
  # no focus-first, which the AutoRaise config turns into no focus at all.
  /usr/bin/grep -q -- --with-dexperimental_focus_first "$(brew --prefix)/opt/autoraise/INSTALL_RECEIPT.json" 2>/dev/null ||
    brew reinstall dimentium/autoraise/autoraise --with-dexperimental_focus_first
else
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

say "Linking configs (GNU stow)"
mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/state/sketchybar"
PKGS="aerospace skhd sketchybar borders bin zsh autoraise ghostty"
# stow aborts the whole run on a real file where a link should go: a fresh
# Mac's own ~/.zshrc, or a link some tool rewrote in place (sed -i does that).
# Move those aside instead. A path that already resolves into the repo (a link,
# or a file inside a linked directory) is left alone.
for pkg in $PKGS; do
  (cd "$REPO/stow/$pkg" && find . -type f | sed 's|^\./||') | while read -r f; do
    t="$HOME/$f"
    { [ -e "$t" ] || [ -L "$t" ]; } || continue
    [ "$(realpath "$t" 2>/dev/null)" = "$(realpath "$REPO/stow/$pkg/$f")" ] && continue
    b="$t.pre-macarchy.$(date +%Y%m%d%H%M%S)"   # stamped: a later run never overwrites it
    mv "$t" "$b" && echo "  moved aside: ~/$f -> ${b/#$HOME/~} (merge it back by hand if needed)"
  done
done
(cd "$REPO" && stow --restow $PKGS)  # .stowrc sets --dir/--target

say "Float helper (AeroSpace cannot resize floating windows)"
make -C "$REPO" float
say "Mouse helper (⌥-drag and ⌥-right-drag, tiled windows included)"
make -C "$REPO" mouse
say "Retile helper (main windows AeroSpace takes for dialogs)"
make -C "$REPO" retile

say "macOS defaults"
"$REPO/macos-defaults.sh"

say "Theme colours (bar + borders)"
"$HOME/.local/bin/omarchy-mac-colors" || echo "  (no active omarchy theme yet - skipped)"

say "Services"
skhd --install-service 2>/dev/null || true
skhd --start-service   2>/dev/null || skhd --restart-service 2>/dev/null || true
brew services start sketchybar >/dev/null 2>&1 || brew services restart sketchybar >/dev/null 2>&1 || true
brew services start borders    >/dev/null 2>&1 || brew services restart borders    >/dev/null 2>&1 || true
# Not brew services: see omarchy-mac-autoraise for why AutoRaise runs a signed copy.
"$HOME/.local/bin/omarchy-mac-autoraise" restart || true
open -a AeroSpace 2>/dev/null || true
open -a Vorssaint 2>/dev/null || true
sleep 3

say "Health check"
"$HOME/.local/bin/omarchy-mac-doctor" || true

cat <<'NOTE'

Grant these by hand (macOS will not let a script do it):
  System Settings > Privacy & Security > Accessibility   -> AeroSpace, borders, AutoRaise
  System Settings > Privacy & Security > Input Monitoring -> skhd
  Control Center  > Menu Bar Only > Automatically hide and show the menu bar -> Always

PC keyboard? Put SUPER on the Win key:   omarchy-mac-keyboard-super
Then re-run:                             omarchy-mac-doctor
Keybindings cheat sheet:                 Option+K
NOTE
