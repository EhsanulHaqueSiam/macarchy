# macarchy

An [Omarchy](https://omarchy.org)-flavoured macOS desktop: Hyprland's window management and keybindings, rebuilt with [Spaceman](https://anoma.ly/spaceman/) and skhd.

This is not Omarchy running on macOS, and it is not affiliated with the Omarchy project. It recreates Omarchy's feel and keymap out of native macOS tools.

`macarchy parity` scores it against the current upstream Omarchy: every default binding, bar widget and look-and-feel setting. On 2026-12-18 that was 185 of the 209 that apply to a Mac (88%); the rest are listed with reasons in `omarchy-parity.tsv`, or are new upstream bindings not handled yet.

## The key model

| Omarchy | here | why |
| --- | --- | --- |
| `SUPER` | `Option` (⌥) | on a PC keyboard, put it on the Win key with `omarchy-mac-keyboard-super` |
| `ALT` (Hyprland's secondary) | `Command` (⌘) | |
| `CTRL` | `Control` (⌃) | |

So Omarchy's `SUPER + SHIFT + ALT + F` is `⌥⇧⌘F`.

## Install

```sh
git clone https://github.com/EhsanulHaqueSiam/macarchy.git
cd macarchy
./install.sh
```

That installs Homebrew if missing, runs the `Brewfile`, links every config with GNU stow, applies the macOS defaults, starts skhd, opens Spaceman and runs the health check.

`install.sh` taps and `brew trust`s the third-party taps first (Spaceman, skhd, nightlight); Homebrew refuses to load their formulae otherwise. Spaceman comes from `anomalyco/tap/spaceman`. The bare `spaceman` cask is a different app that installs to the same `/Applications/Spaceman.app`.

Things macOS will not let a script do:

- **Privacy & Security > Accessibility** (macOS 27.0-27.2 call it "Device Control and Data Access", 27.3+ "System & App Protection Override"): Spaceman, skhd
- **Privacy & Security > Input Monitoring**: skhd
- **Spaceman's setup tour**: `Skip` (tile in place) or `Arrange & start`, and `Launch at login`

Then `omarchy-mac-doctor` should print `all good`.

### Updating

```sh
git pull && ./install.sh
```

Configs are symlinks, so a pull changes them at once, and Spaceman reloads its config on save. `install.sh` is safe to re-run. A real file where a link should go, such as your own `~/.zshrc`, is moved to `<name>.pre-macarchy.<stamp>` instead of aborting the run. Spaceman updates itself from its menu bar item.

## Layout

GNU stow packages, one per tool. `.stowrc` points stow at `stow/` with `$HOME` as the target.

```
macarchy/
├── Makefile              make help / link / doctor / keys / dump
├── install.sh            brew + trust + stow + defaults + services
├── macos-defaults.sh     the macOS settings the rig depends on
├── Brewfile              what this rig needs
├── Brewfile.full         full dump of the machine, for a rebuild
├── .stowrc               --dir=stow --target=~
└── stow/
    ├── spaceman/   Library/Application Support/Spaceman/config.toml
    ├── skhd/       .config/skhd/skhdrc
    ├── zsh/        .zshrc, .zshenv, .config/zsh/omarchy.zsh
    └── bin/        .local/bin/omarchy-mac-*
src/omarchy-mac-window.swift   close, quit, native fullscreen, minimize; `make window`
```

Everything in `$HOME` is a symlink back into this repo, so editing a config in place is editing the repo. `make relink` after adding a file, `make unlink` to back the symlinks out.

## How it fits together

| piece | owns |
| --- | --- |
| **Spaceman** | tiling (dwindle), workspaces 1-10, focus, floating, Fullscreen Layout, the scratchpad, focus follows mouse, the focus ring, dragging and resizing tiles with the mouse, three-finger workspace swipes, the workspace HUD and its menu bar item |
| **skhd** | anything that launches a program, key synthesis (⌥C/⌥V/⌥X/⌥A), and the few window actions Spaceman has no command for (close, quit, native fullscreen, minimize), which run `omarchy-mac-window` |
| **macOS menu bar** | the top bar: clock, Wi-Fi, Bluetooth, sound, battery and Spaceman's workspace item |
| **Vorssaint** | per-app volume mixer only (`⌥⌃A`, Omarchy's audio panel); `macos-defaults.sh` switches its other features off before first launch |

Spaceman's `config.toml` and `~/.config/skhd/skhdrc` are **strictly disjoint**. skhd's event tap sees every key first, so a chord bound in both never reaches Spaceman. `omarchy-mac-doctor` fails if they intersect.

Spaceman's own default shortcuts (`⌥H/J/K/L`, `⌥/`, `⌥⇧F` ...) are off (`[shortcuts] defaults = false`); every Spaceman chord is the Omarchy one, listed in `config.toml`.

## Bindings

`⌥K` opens a searchable cheat sheet generated live from the two config files, so it can never drift. The essentials:

| | |
| --- | --- |
| `⌥1`..`⌥0` | workspace 1-10 |
| `⌥⇧1`..`⌥⇧0` | move window to workspace, and follow |
| `⌥⇧⌘1`..`⌥⇧⌘0` | move window there silently |
| `⌥←→↑↓` | focus window (crosses displays at the edge) |
| `⌥⇧←→↑↓` | move window (nests it beside its neighbour, or onto the next display) |
| `⌥J` / `⌥L` | flip the split horizontal/vertical |
| `⌥W` / `⌥Q` | close window / close and quit the app with its last window |
| `⌥F` | Fullscreen Layout: every tile full size, focused one in front |
| `⌥⌘F` | macOS native fullscreen |
| `⌥T` / `⌥O` | float toggle / float and pin on every workspace |
| `⌥G` | group: the stacked Fullscreen Layout, cycled with `⌥⌘Tab` |
| `⌥-` `⌥=` | shrink / grow the focused tile |
| `⌥B` | balance sizes |
| `⌥Tab` / `⌥⇧Tab` | next / previous workspace |
| `⌥⌃Tab` | former workspace |
| `Alt+Tab` | cycle windows (Omarchy's ALT+TAB; it replaces the macOS app switcher) |
| `⌥S` / `⌥⌘S` | show the scratchpad / send a window there |
| `` ⌥` `` | Quake console: Rex's Quick Terminal (set the shortcut in Rex's Settings) |
| `⌥⌃⌘F` | full screen desktop: menu bar and gaps away together |
| `⌥Return` | terminal |
| `⌥Space` | launcher |
| `⌥⇧Space` | hide / show the menu bar |
| `⌥⌘M` | the focused app's File/Edit/View menus |

With the mouse, drag a tile by its title bar onto another tile to swap them or near its edge to split beside it, and drag the gap between two tiles to resize them. A three-finger horizontal swipe steps through the occupied workspaces.

## Window opening

New windows nest the way Hyprland's dwindle does: the first fills the display, each next one splits the focused tile along its longer side. That is Spaceman's `layout = "dwindle"`; `"columns"` gives plain equal siblings.

## Floating windows

Dialogs, popups, settings windows, non-resizable windows, Spaceman's built-in list of utilities and the apps in the `[[rules]]` float list (Activity Monitor, Simulator, Screen Sharing, Tinycast, LocalSend, mpv, qemu) open floating. `⌥T` toggles any window. Floating windows take no tile. Picture in Picture is always on top and Spaceman leaves it alone.

## The top bar

The macOS menu bar, with SketchyBar gone. Spaceman's item in it shows each display's workspace and layout, and lists every workspace with its apps when clicked. While switching, a small HUD at the bottom of each display shows the workspaces as numbers with their apps' icons.

Mapping Omarchy's bar widgets: workspaces = Spaceman's item and HUD, clock, Wi-Fi, Bluetooth, sound and battery = the macOS menu bar's own items, the Omarchy menu = `⌥Space`, weather and world clock = chords.

## Other screens

Workspaces 1-5 sit on the main display and 6-10 on the secondary, so `⌥6` on a two-display desk lands on the second screen. `⌥⇧⌘←/→` moves the focused workspace to the other display. Pin a workspace to a display with `[[workspaces]] monitor = "..."` in `config.toml` (`spaceman displays` lists the names).

## Deliberate divergences

- Next monitor is `⌃⌘Tab`. Omarchy's `CTRL+ALT+TAB` is the same physical chord as former-workspace.
- Close-all is `⌃⌘⌫`. The Mac key labelled "delete" is backspace.
- Omarchy's groups have no macOS analog. `⌥G` stacks every tile in Fullscreen Layout instead, and `⌥⌘arrow` nests a tile beside its neighbour.
- `⌥P` (pseudo-tile) and the group-window chords `⌥⌘1`-`⌥⌘5` have no Spaceman equivalent.
- Resize chords all step 50pt at the focused tile's own split: `⇧`, `⌘` and `⌃` variants do the same as plain `⌥-`/`⌥=`.
- `⌥`-drag is gone: drag a tile by its title bar instead.
- Omarchy's agents panel (`⌥⌃X`) and agent workspace (`⌥U`) bring up T3 Code, where the agents run. Omarchy's voice agent (`⌥D`) and dictation have no macOS build.
- Mac extras on chords Omarchy leaves free: `⌥⌃⌘X` Mission Control, `⌥⌃⌘N` Night Shift.
- `PRINT` is `F13`.
- `⌥⌃⌘,` (silence notifications) needs a one-time Shortcut, because macOS has no CLI for Focus: in Shortcuts.app make one named `Toggle Do Not Disturb` with a single Set Focus > Do Not Disturb > Toggle action. Until then the chord tells you so.

## Text editing

`⌥←/→` is macOS's word jump, but `⌥` is SUPER here, so the window manager has it. `macos-defaults.sh` gives the Linux keys their Linux meaning instead, as on Omarchy:

| | |
| --- | --- |
| `⌃←` `⌃→` | word left / right (add `⇧` to select) |
| `⌃⌫` `⌃⌦` | delete word back / forward |
| `Home` `End` | line start / end (add `⇧` to select) |
| `⌃Home` `⌃End` | document start / end |

That covers Cocoa and Electron/Chrome text fields (T3 Code, Slack, VS Code), once each app is relaunched. `⌃←/→` used to switch macOS Spaces, which this rig never uses, so those system shortcuts are off. zsh gets the same keys plus Omarchy's bash habits: emacs line editing, Up/Down searching history for what is typed, case-insensitive Tab completion.

## Apps that bind ⌥ chords

Any app shortcut that collides with an Omarchy chord loses to the window manager, as it would to Hyprland. T3 Code is the exception that matters, so skhd passes its chords through inside T3 only:

| chord | in T3 Code | everywhere else |
| --- | --- | --- |
| `⌘⌥⏎` | send in background | Tmux |
| `⌘⌥⇧A` | cycle appearance | Grok |
| `⌥↑` | edit queued message | focus window above |

Spaceman cannot pass a chord through per app, so a chord that needs an exception lives in skhd, calling `spaceman ctl` (`⌥↑` is the example).

## Not reproducible on macOS

Window transparency (`⌥⌫`), single-window square aspect, the webcam overlay, laptop-display toggles, pseudo-tiling, true tabbed groups, Hyprland animations, and F9 push-to-talk dictation (skhd has no key-release event).

## Testing against Omarchy

Two commands, both exit non-zero on a regression:

- `macarchy parity` is the static half. It reads Omarchy's own defaults (a sparse clone of the upstream repo cached in `~/.cache/macarchy/omarchy`, or `--omarchy /usr/share/omarchy` on an Omarchy machine) by running its Lua config against stand-ins, and checks every binding, bar widget and look-and-feel value against this Mac. A binding counts when the same chord does the same job here, or when `omarchy-parity.tsv` says where it went and why. Anything else fails: **missing**, a listed replacement that no longer exists (**broken**), or a chord Omarchy has given a new job (**conflict**). `--json` for the full table.
- `macarchy verify --windows` is the live half: real key presses and pointer moves on throwaway windows for tiling, focus, popups, floating windows, the scratchpad, focus follows mouse, closing, text keys, the clipboard and the audio mixer.

## Screenshots

`make docs` captures the menu bar, the tiling behaviour and a demo GIF into `docs/`, then inserts the gallery into this README. It has to run on the Mac itself: macOS gates screen capture behind a Screen Recording grant that an ssh session cannot get.

## For agents

`macarchy` is the single entry point, and [AGENTS.md](AGENTS.md) is the contract: the ownership rule, the traps, and how to verify a change.

```sh
macarchy help              # every subcommand
macarchy doctor            # services, configs, disjointness, macOS settings
macarchy verify            # functional regression suite, non-zero exit on failure
macarchy verify --windows  # ...plus the real bindings on throwaway windows (~30s, unlocked screen)
macarchy bindings --json   # every binding from both configs, machine readable
macarchy keys              # human cheat sheet, generated from the live configs
macarchy reload            # retile, restart skhd
```

## Startup

At login: skhd (launchd agent), Tinycast (launcher and clipboard) and Vorssaint (menu bar). Spaceman starts at login only if you turn that on in its setup tour; on a Mac you rarely sit at, open it when you need tiling, since skhd's window chords need it running. Rex opens on the first `⌥Return`. `omarchy-mac-doctor` runs 25s after login and posts a notification if anything is off. `macos-defaults.sh` also sets `pmset autorestart` so a power cut does not leave the Mac off.

A locked screen is fine for remote work: iOS Simulators and Android emulators boot, stream and take input through T3 Code's device hub while locked. Only the window manager waits, since macOS hides windows from Accessibility until unlock.

## Troubleshooting

`omarchy-mac-doctor` checks Spaceman (installed, tiling, config valid and linked), that no other window manager runs beside it, skhd, that the two configs stay disjoint, and the macOS settings the rig depends on. Beyond that:

- `spaceman ctl status` and `spaceman doctor` (Spaceman's own arrangement journal)
- windows off screen after a crash: reopen Spaceman and let it restore them. Keep `~/Library/Application Support/Spaceman/parked-windows.json` until it has.
- `spaceman ctl pause` restores every window and stops tiling; `spaceman ctl resume` starts it again
