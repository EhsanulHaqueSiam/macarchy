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
  for t in anomalyco/tap smudge/smudge asmvik/formulae; do
    brew tap "$t" >/dev/null 2>&1 || true
    brew trust --tap "$t" >/dev/null 2>&1 || true
  done
  brew bundle --file="$REPO/Brewfile"
else
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

say "Linking configs (GNU stow)"
mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/Library/Application Support/Spaceman"
PKGS="spaceman skhd bin zsh ghostty"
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

say "Window helper (close, quit, native fullscreen, minimize)"
make -C "$REPO" window

say "macOS defaults"
"$REPO/macos-defaults.sh"

say "Services"
skhd --install-service 2>/dev/null || true
skhd --start-service   2>/dev/null || skhd --restart-service 2>/dev/null || true
# Spaceman's first launch runs its setup tour; tiling starts once it is done.
open -a Spaceman 2>/dev/null || true
open -a Vorssaint 2>/dev/null || true
sleep 3

say "Health check"
"$HOME/.local/bin/omarchy-mac-doctor" || true

cat <<'NOTE'

Grant these by hand (macOS will not let a script do it):
  System Settings > Privacy & Security > Accessibility   -> Spaceman, skhd
      (macOS 27.0-27.2 names this list "Device Control and Data Access",
       27.3+ "System & App Protection Override")
  System Settings > Privacy & Security > Input Monitoring -> skhd
  Spaceman's setup tour: Skip (or Arrange & start), and Launch at login

PC keyboard? Put SUPER on the Win key:   omarchy-mac-keyboard-super
Then re-run:                             omarchy-mac-doctor
Keybindings cheat sheet:                 Option+K
NOTE
