#!/usr/bin/env bash
# The macOS settings this rig depends on. Safe to re-run.
set -euo pipefail

# --- window-manager snappiness -------------------------------------------
# One macOS Space spanning the displays: Spaceman's workspaces replace Spaces.
defaults write com.apple.spaces spans-displays -bool true
# The visible lag when Spaceman retiles.
defaults write -g NSAutomaticWindowAnimationsEnabled -bool false
defaults write -g NSWindowResizeTime -float 0.001
defaults write com.apple.dock expose-animation-duration -float 0.1
defaults write com.apple.dock workspaces-swoosh-animation-off -bool true
# Reduce motion stays off: it also turns off animations on websites.
# Ctrl+Cmd+drag anywhere on a window to move it - Hyprland's SUPER+drag analog.
defaults write -g NSWindowShouldDragOnGesture -bool true
# Spaceman drags and resizes tiles itself. Easy Move+Resize fights it over tiled
# windows, so a leftover copy is stopped and dropped from login items below.

# macOS's own tiling (Sequoia+) fights Spaceman: dragging to an edge snaps the
# window, and holding Option while dragging (Option is SUPER here) does too.
defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
# Clicking the wallpaper (a gap between tiles) would shove every window aside.
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false

# --- menu bar -------------------------------------------------------------
# The macOS menu bar is the top bar, with Spaceman's workspace item in it.
# `defaults` alone needs a logout on macOS 26+, so also poke the live System
# Events property (omarchy-mac-bar, SUPER+SHIFT+SPACE, toggles it).
defaults write -g _HIHideMenuBar -bool false
osascript -e 'tell application "System Events" to tell dock preferences to set autohide menu bar to false' >/dev/null 2>&1 || true
# Three-finger horizontal swipes step Spaceman's workspaces; macOS's full-screen
# app swipe on the same fingers would fire too, so it moves to four.
defaults write com.apple.AppleMultitouchTrackpad TrackpadThreeFingerHorizSwipeGesture -int 0
defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad TrackpadThreeFingerHorizSwipeGesture -int 0
defaults write com.apple.AppleMultitouchTrackpad TrackpadFourFingerHorizSwipeGesture -int 2
defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad TrackpadFourFingerHorizSwipeGesture -int 2

# --- text editing, Omarchy style ------------------------------------------
# ⌥ is SUPER, so ⌥←/→ (macOS word jump) belong to the window manager. Give the
# Linux keys their Linux meaning instead: ⌃←/→ word, ⌃⌫/⌃⌦ delete word,
# Home/End line, ⌃Home/⌃End document, ⇧ to select. Cocoa and Electron/Chrome
# text fields read this; newly launched apps pick it up. Copied, not stowed:
# sandboxed apps cannot follow a symlink out of ~/Library.
mkdir -p "$HOME/Library/KeyBindings"
cat > "$HOME/Library/KeyBindings/DefaultKeyBinding.dict" <<'DICT'
{
  "^\UF702"  = "moveWordLeft:";
  "^\UF703"  = "moveWordRight:";
  "^$\UF702" = "moveWordLeftAndModifySelection:";
  "^$\UF703" = "moveWordRightAndModifySelection:";
  "^\U007F"  = "deleteWordBackward:";
  "^\UF728"  = "deleteWordForward:";
  "\UF729"   = "moveToBeginningOfLine:";
  "\UF72B"   = "moveToEndOfLine:";
  "$\UF729"  = "moveToBeginningOfLineAndModifySelection:";
  "$\UF72B"  = "moveToEndOfLineAndModifySelection:";
  "^\UF729"  = "moveToBeginningOfDocument:";
  "^\UF72B"  = "moveToEndOfDocument:";
  "^$\UF729" = "moveToBeginningOfDocumentAndModifySelection:";
  "^$\UF72B" = "moveToEndOfDocumentAndModifySelection:";
}
DICT
# ⌃←/→ (and ⇧) switch macOS Spaces by default, which this rig never uses.
# Free them so the word jumps above reach apps. 79-82 = move left/right a space.
for id in 79 80 81 82; do
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add $id '{ enabled = 0; }'
done
# macOS's own ⌘⇧3 / ⌘⇧4 screenshots (and their ⌃ clipboard variants) swallow
# T3 Code's ⌘⇧3 / ⌘⇧4. Screenshots here are Omarchy's PrtSc and ⌥⌃⌘C; ⌘⇧5 stays.
# 28-31 = ⌘⇧3, ⌃⌘⇧3, ⌘⇧4, ⌃⌘⇧4.
for id in 28 29 30 31; do
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add $id '{ enabled = 0; }'
done
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true

# --- Vorssaint: the per-app volume mixer only --------------------------------
# Omarchy's audio panel mixes per app; macOS cannot. Vorssaint (Brewfile) can,
# but it ships ~80 features, most on by default, and several fight this rig:
# window snapping, its app switcher, focus follows mouse, a Super key, a Dynamic
# Island over the bar. Before its FIRST launch, switch every feature off except
# the mixer and skip its setup wizard; later choices in its Features hub are
# kept. Reach it through the menu bar. The feature ids are its
# AppFeature enum (Sources/Vorssaint/Core/FeatureCatalog.swift).
VS=com.vorssaint.utils
if [ -d /Applications/Vorssaint.app ] && ! defaults read "$VS" hasOnboarded >/dev/null 2>&1; then
  for f in \
  switcher dockPreview dockClick windowMaximizer windowLayout autoQuit \
  spacesOrder scrollInverter scrollHorizontal focusFollowsMouse \
  smoothScroll linearScroll mouseAcceleration mouseNavigation \
  mouseButtonShortcuts middleClick mouseClickDebounce keyboardDebounce \
  textSnippets superKey quitWindowProtection clipboardHistory pastePlain \
  finderCutPaste finderRename shelf urlCleaner diskImageInstaller mixer \
  soundOutputSwitcher audioPriority micMute musicBlock keepAwake brightness \
  extraBrightness bluetoothSleep quickLauncher quickToggles colorPicker \
  screenOCR cleaningMode mediaTools cleaner uninstaller homebrew appUpdates \
  screenshot cameraPreview radialMenu scratchpad commandBar screenRecorder \
  wallpaper killProcess portManager notch notchCalendar notchNotifications \
  notchGestures notchTimer notchAccessories notchLyrics notchQueue \
  notchLiveEqualizer notchDownloads notchAgents notchWatch notchMascot \
  monitorCPU monitorGPU monitorMemory monitorNetwork monitorDisk \
  monitorPower connectedDevices fanControl
  do defaults write "$VS" "featureAvailable.$f" -bool false; done
  defaults write "$VS" featureAvailable.mixer -bool true
  defaults write "$VS" launchAtLoginWanted -bool true
  defaults write "$VS" hasOnboarded -bool true
  # Its What's New window pitches the Dynamic Island; mark this version as seen.
  defaults write "$VS" lastUpdateIntroVersion "$(defaults read /Applications/Vorssaint.app/Contents/Info CFBundleShortVersionString)"
fi

# --- startup ----------------------------------------------------------------
# Ghostty runs hidden from login so the ⌥` quick terminal (Quake console) works before any window.
osascript -e 'tell application "System Events" to if not (exists login item "Ghostty") then make login item at end with properties {path:"/Applications/Ghostty.app", hidden:true}' >/dev/null 2>&1 || true
osascript -e 'tell application "System Events" to if exists login item "Easy Move+Resize" then delete login item "Easy Move+Resize"' >/dev/null 2>&1 || true
pkill -f 'Easy Move\+Resize.app' 2>/dev/null || true
# Boot back up after a power cut (an office Mac reached over Tailscale).
sudo -n pmset -a autorestart 1 2>/dev/null || echo "  skipped pmset autorestart (needs sudo)"

# --- screenshots ----------------------------------------------------------
# ⌘⇧3/4/5 and Screenshot.app land next to F13's, not on the Desktop.
mkdir -p "$HOME/Pictures/Screenshots"
defaults write com.apple.screencapture location -string "$HOME/Pictures/Screenshots"

# --- default terminal -----------------------------------------------------
# macOS has no "default terminal" setting; the closest thing is owning the
# shell-script file types (double-click in Finder, `open foo.command`). ⌥Return
# and omarchy-mac-run already launch Ghostty directly.
for ext in sh tool zsh bash; do duti -s com.mitchellh.ghostty .$ext all; done
duti -s com.mitchellh.ghostty com.apple.terminal.shell-script all   # .command only takes the UTI

killall Dock >/dev/null 2>&1 || true
killall SystemUIServer >/dev/null 2>&1 || true
echo "macOS defaults applied."
