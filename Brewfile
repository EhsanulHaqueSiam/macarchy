# Everything the Omarchy-on-macOS rig needs. `Brewfile.full` is a dump of the
# whole machine if you are rebuilding it rather than just installing this.
tap "anomalyco/tap"
tap "smudge/smudge"
tap "asmvik/formulae"   # skhd moved here from koekeishiya

# window manager (tiling, workspaces, focus follows mouse, focus ring, scratchpad)
# and hotkeys. NEVER the bare "spaceman" cask: a different app, same .app name.
cask "anomalyco/tap/spaceman"
brew "asmvik/formulae/skhd"
cask "vorssaint"                       # volume mixer + app/Homebrew update checks (macos-defaults.sh turns the rest off)
cask "tinycast"                        # launcher + clipboard history (skhd opens it by tinycast:// links)

# used by the bar and the bindings
brew "switchaudio-osx"   # audio output switching
brew "smudge/smudge/nightlight"  # night shift toggle + indicator
brew "jq"                # macarchy doctor, verify
brew "lua"               # macarchy parity reads Omarchy's own config by running it
brew "stow"              # this repo's installer
brew "displayplacer"     # omarchy-mac-scale
brew "ffmpeg"            # omarchy-mac-transcode
brew "imagemagick"       # omarchy-mac-transcode
brew "fzf"               # omarchy-mac-keys

# TUIs the bindings launch. The terminal is Rex (superlogical.com), which is not
# in Homebrew: install it by hand; omarchy-mac-run drives its CLI.
brew "btop"
brew "lazydocker"
brew "lazygit"
brew "neovim"
brew "tmux"

# omarchy.zsh shell defaults
brew "zoxide"
brew "starship"
brew "eza"
brew "bat"

# terminal fonts
cask "font-jetbrains-mono-nerd-font"
cask "font-symbols-only-nerd-font"
