# Omarchy on macOS. `.stowrc` points stow at ./stow -> $HOME, so the stow
# targets below need no flags.
PKGS := spaceman skhd bin zsh ghostty

.PHONY: help install link relink unlink window brew trust defaults services doctor verify parity keys dump docs
.DEFAULT_GOAL := help

help:            ## show this help
	@grep -hE '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*##/\t/' | column -t -s "$$(printf '\t')"

install:         ## full setup: brew, link, macOS defaults, services
	@./install.sh

link:            ## symlink the configs into $HOME
	@stow $(PKGS) && echo "linked: $(PKGS)"

relink:          ## re-link after adding or renaming files
	@stow -R $(PKGS) && echo "relinked: $(PKGS)"

unlink:          ## remove the symlinks; the configs stay here in the repo
	@stow -D $(PKGS) && echo "unlinked: $(PKGS)"

window:          ## build omarchy-mac-window (close, quit, native fullscreen, minimize) into ~/.local/bin
	@swiftc -O src/omarchy-mac-window.swift -o $(HOME)/.local/bin/omarchy-mac-window && echo "built omarchy-mac-window"

brew:            ## install the Brewfile
	@brew bundle --file=Brewfile

trust:           ## trust the third-party taps (brew refuses to load them otherwise)
	@for t in anomalyco/tap smudge/smudge asmvik/formulae; do \
		brew tap $$t >/dev/null 2>&1 || true; brew trust --tap $$t || true; done

defaults:        ## apply the macOS settings this rig depends on
	@./macos-defaults.sh

services:        ## retile with Spaceman, restart skhd
	@macarchy reload

doctor:          ## health check
	@macarchy doctor

verify:          ## functional regression suite
	@macarchy verify

parity:          ## score against stock Omarchy (upstream): bindings, bar, look and feel
	@macarchy parity

keys:            ## print the keybinding cheat sheet
	@omarchy-mac-keys-gen

docs:            ## capture screenshots + demo gif (run ON the Mac, not over ssh)
	@./scripts/capture-docs.sh

dump:            ## refresh Brewfile.full from this machine
	@brew bundle dump --file=Brewfile.full --force && echo "Brewfile.full updated"
