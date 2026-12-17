# macarchy

An [Omarchy](https://omarchy.org)-flavoured macOS desktop: Hyprland's window management, keybindings and bar, rebuilt with AeroSpace, skhd, SketchyBar and JankyBorders.

This is not Omarchy running on macOS, and it is not affiliated with the Omarchy project. It recreates Omarchy's look, feel and keymap out of native macOS tools.

`macarchy parity` scores it against the current upstream Omarchy: every default binding, bar widget and look-and-feel setting. On 2026-10-21 that was 222 of the 230 that apply to a Mac (96%); the rest are listed with reasons in `omarchy-parity.tsv`.

<!-- gallery -->
## Looks like

![The bar](docs/bar.png)

Workspace switching, split flipping and grouping:

![demo](docs/demo.gif)

| Three columns | After OPT+J | After OPT+CMD+Left | Accordion |
| --- | --- | --- | --- |
| ![Three columns](docs/tiling-three-columns.png) | ![After OPT+J](docs/tiling-vertical-split.png) | ![After OPT+CMD+Left](docs/tiling-mixed-split.png) | ![Accordion](docs/tiling-accordion.png) |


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

That installs Homebrew if missing, runs the `Brewfile`, links every config with GNU stow, applies the macOS defaults, starts the four services and runs the health check.

`install.sh` taps and `brew trust`s the third-party taps first (AeroSpace, SketchyBar, borders, skhd, nightlight, AutoRaise);
Homebrew refuses to load their formulae otherwise and `brew bundle` fails.

Three things macOS will not let a script do:

- **Privacy & Security > Accessibility** (macOS 27 titles it "Device Control and Data Access"): AeroSpace, borders, AutoRaise
- **Privacy & Security > Input Monitoring**: skhd
- **Control Center > Menu Bar Only > Automatically hide and show the menu bar**: Always

Then `omarchy-mac-doctor` should print `all good`.

### Updating

```sh
git pull && ./install.sh
```

Configs are symlinks, so a pull changes them at once. `install.sh` does the rest
and is safe to re-run: new Brewfile entries, the AutoRaise focus-first build
(`brew bundle` alone keeps an older build), the float helper, macOS defaults,
service restarts, then the health check. A real file where a link should go,
such as your own `~/.zshrc` or a link some tool rewrote in place, is moved to
`<name>.pre-macarchy.<stamp>` instead of aborting the run.

AutoRaise keeps its Accessibility grant across upgrades. Brew's binary is ad-hoc
signed under a versioned path, so macOS would treat every build as a new app;
`omarchy-mac-autoraise` copies each build to `~/.local/libexec/macarchy`, signs
it with a local certificate and runs it from its own LaunchAgent
(`macarchy.autoraise`) instead of `brew services`. Grant it once. The doctor
checks the build, the copy and the grant.

## Layout

GNU stow packages, one per tool. `.stowrc` points stow at `stow/` with `$HOME` as
the target, so `stow sketchybar` from the repo root needs no flags.

```
macarchy/
├── Makefile              make help / link / doctor / keys / dump
├── install.sh            brew + trust + stow + defaults + services
├── macos-defaults.sh     the macOS settings the rig depends on
├── Brewfile              what this rig needs
├── Brewfile.full         full dump of the machine, for a rebuild
├── .stowrc               --dir=stow --target=~
└── stow/
    ├── aerospace/  .aerospace.toml
    ├── skhd/       .config/skhd/skhdrc
    ├── sketchybar/ .config/sketchybar/{sketchybarrc,theme.sh,plugins/*.sh}
    ├── borders/    .config/borders/bordersrc
    ├── autoraise/  .config/AutoRaise/config
    ├── ghostty/    .config/ghostty/{config,themes/last-horizon}
    └── bin/        .local/bin/omarchy-mac-*        (40 helpers)
src/omarchy-mac-float.swift   resizes floating windows; `make float` builds it into ~/.local/bin
src/omarchy-mac-mouse.swift   ⌥-drag, ⌥-right-drag, ⌥-scroll; `make mouse`
src/omarchy-mac-retile.swift  tiles main windows AeroSpace takes for dialogs; `make retile`
```

Everything in `$HOME` is a symlink back into this repo, so editing a config in
place is editing the repo. `make relink` after adding a file, `make unlink` to
back the symlinks out without losing anything.

## How it fits together

| piece | owns |
| --- | --- |
| **AeroSpace** | tiling, focus, workspaces. Native commands only; the one spawn is the float-resize helper chained after `resize` |
| **skhd** | anything that launches a program, plus key synthesis (⌥C/⌥V/⌥X/⌥A) |
| **SketchyBar** | the top bar |
| **JankyBorders** | the active-window border |
| **AutoRaise** | focus follows mouse without raising, so floating windows stay on top as on Hyprland. Runs as a signed copy (`omarchy-mac-autoraise`) |
| **omarchy-mac-mouse** | Hyprland's SUPER+mouse. `⌥`-drag lifts a tile out of the layout; a GPU-drawn ghost in the border colour follows the pointer and fills the half the tile will take, and the window moves once, on drop; `⌥`-right-drag moves the split edge nearest the grab. Floating windows move and resize. `⌥`-scroll switches workspace, `⌥⌘`-scroll cycles the group. Floating windows stay above tiles: when a tile is clicked over them they come straight back on top while the tile keeps the keyboard. Built from `src/`, started by AeroSpace on its Accessibility grant |
| **omarchy-mac-retile** | AeroSpace floats any window without a fullscreen button, so on macOS 27 Notes, Maps, Music and TV opened as small floats. It tiles a float that is really a main window (standard, minimizable, zoomable, resizable) and leaves dialogs, Settings and fixed-size windows floating |
| **Vorssaint** | per-app volume mixer only (`⌥⌃A`, Omarchy's audio panel); `macos-defaults.sh` switches its other features off before first launch |

`~/.aerospace.toml` and `~/.config/skhd/skhdrc` are **strictly disjoint**. A chord bound in both fires twice, so `omarchy-mac-doctor` diffs the two files and fails if they intersect.

## Bindings

`⌥K` opens a searchable cheat sheet generated live from the two config files, so it can never drift. The essentials:

| | |
| --- | --- |
| `⌥1`..`⌥0` | workspace 1-10 |
| `⌥⇧1`..`⌥⇧0` | move window to workspace |
| `⌥⇧⌘1`..`⌥⇧⌘0` | move window there silently |
| `⌥←→↑↓` | focus window |
| `⌥⇧←→↑↓` | swap window |
| `⌥⌘←→↑↓` | stack with that neighbour (this is how you build mixed horizontal/vertical splits) |
| `⌥J` | flip the split horizontal/vertical |
| `⌥W` / `⌥Q` | close window |
| `⌥F` / `⌥⌃F` | fullscreen / tiled fullscreen |
| `⌥T` / `⌥O` | float toggle / pop out |
| `⌥G` / `⌥P` | group (accordion) / tabbed vs stacked |
| `⌥-` `⌥=` | resize, tiled or floating (add `⌘` for fine, `⌃` for coarse) |
| `⌥`-drag / `⌥`-right-drag | move / resize a floating window |
| `⌥Tab` / `⌥⇧Tab` | next / previous workspace |
| `Alt+Tab` | cycle windows (Omarchy's ALT+TAB; it replaces the macOS app switcher) |
| `` ⌥` `` | scratchpad (`⌥S` is the Ghostty quick terminal) |
| `⌥⌃⌘F` | full screen desktop: bar and gaps away together |
| `⌥Return` | terminal: a new window in the one running Ghostty (the first use asks to let skhd control Ghostty) |
| `⌥Space` | launcher |
| `⌥⇧Space` | swap the bar for the real macOS menu bar |
| `⌥⌘M` | the focused app's File/Edit/View menus |

## Window opening

New windows nest the way Hyprland's dwindle does, rather than becoming another
equal column. Measured on 1920x1080:

```
1 window    1900x1033
2 windows    945x1033   945x1033
3 windows    945x1033   945x512    945x512
4 windows    945x1033   945x511    468x511   468x511
```

`omarchy-mac-dwindle` runs from `on-window-detected` and pulls each new window
into a container with its neighbour. The opposite-orientation normalization
flips that container to the other axis for free, which is what makes the spiral.
It needs no window geometry, which matters because AeroSpace exposes none: the
parent's layout already says which side the new window landed on. Floating apps
skip it, because AeroSpace stops at the first matching `on-window-detected` rule.

Remove the last `on-window-detected` entry in `~/.aerospace.toml` to get plain
sibling columns back.

## Floating windows

Dialogs, popups, settings windows and the apps in the `on-window-detected` float
rules (Finder, System Settings, Tinycast, picture-in-picture, mpv, ...) open
floating. `⌥T` toggles any window. Floating windows take no tile, so a new window
opening behind a dialog still lands where dwindle would put it.

- **Stay on top**: AutoRaise focuses the window under the pointer without
  raising it, so a dialog stays visible while you read the window behind it.
  It needs the `--with-dexperimental_focus_first` build the Brewfile asks for.
- **Resize from the keyboard**: AeroSpace's `resize` refuses floating windows,
  so every `⌥-`/`⌥=` chord also runs `omarchy-mac-float`, which resizes a
  floating window (width without `⇧`, height with it) and leaves tiles alone.
- **Mouse**: `⌥`-drag anywhere in a floating window moves it, `⌥`-right-drag
  resizes it from the nearest edge or corner. Tiles use AeroSpace's own mouse
  support: drag the title bar to rearrange, drag the gap between two tiles to
  resize them.

## The bar

Omarchy's widget set, in Omarchy's order:

```
 1 2 3 4 5                      indicators  clock  updates        app tray  bluetooth  wifi  audio  display  power
```

Workspaces follow Omarchy's own rules: 1-5 always shown, plus any occupied one up to 10, the focused one drawn as a dot rather than its number, empty ones at half opacity.

Audio, wifi and bluetooth are interactive, standing in for Omarchy's popout panels:

| | left click | right click | scroll |
| --- | --- | --- | --- |
| audio | mute | output device picker | volume |
| wifi | known networks, Wi-Fi power | Network settings | |
| bluetooth | power, connect/disconnect | Bluetooth settings | |

The app tray shows one icon per third-party menu bar status item (Apple's own
are skipped; the bar has its own controls). Clicking one opens that app's real
menu. On macOS 27 status items live in MenuBarAgent, which SketchyBar's
built-in aliases cannot discover, and `_HIHideMenuBar` keeps them off screen,
so `omarchy-mac-tray` reads them over Accessibility, shows the app's icon, and
a click AXPresses the native item. It builds a small Swift helper on bar
reload and rescans every 30 seconds and on wake or display changes. It runs as
a SketchyBar child, using SketchyBar's grant: enable **sketchybar** in System
Settings → Privacy & Security → **Device Control and Data Access** (called
Accessibility on older macOS; macOS asks for your password), then restart
SketchyBar. The grant is keyed to brew's Cellar path, so a sketchybar upgrade
needs it again.

Errors go to `~/.local/state/sketchybar/tray/error.log`. Without the grant
the tray stays empty and the rest of the bar keeps working.

Colours come from the active Omarchy theme (`omarchy-mac-colors` reads its `colors.toml`), so `⌥⇧⌃Space` restyles the bar and the window borders together.

## Other screens

Most of it adapts on its own:

- the bar draws on every display (`display=all`) and the workspace pills read
  `--monitor all`
- `outer.top` is per-monitor, so a built-in MacBook display reserves extra room
  for the notch strip while externals get bar height + gap
- `bordersrc` sets `hidpi` from whether the display is retina
- `make docs` reads the screen width at capture time

Two things to tune by hand if your display differs:

- **Notched MacBook**: the built-in gap is 46. If the bar still collides with the
  notch, raise that number in `[gaps] outer.top`, and consider sketchybar's
  `notch_width` to split the bar around it.
- **Bar height**: `sketchybarrc` uses 26 to match Omarchy. If you change it,
  change `BAR` in `omarchy-mac-gaps` and the `outer.top` numbers to match, or
  windows will slide under the bar.

## Reaching the macOS menu bar

SketchyBar sits at CG level 25, above the menu bar's 24, so the auto-hide reveal is behind it. Menus drop *downward* though, so only the strip of titles is ever hidden.

- `⌘⇧/` Help-menu search finds and runs any menu item
- `⌥⌘M` picks the menu and item through the accessibility API
- `⌥⇧Space` swaps the bar out for the real menu bar

## Deliberate divergences

- Next monitor is `⌃⌘Tab`. Omarchy's `CTRL+ALT+TAB` is the same physical chord as former-workspace.
- Close-all is `⌃⌘⌫`. The Mac key labelled "delete" is backspace.
- `⌥P` has no macOS analog for pseudotile, so it toggles tabbed vs stacked instead.
- `⌥O` floats but cannot pin.
- `⌥`-drag and `⌥`-right-drag work on floating windows only; a tile snaps back. Drag a tile's title bar or edge instead.
- Clicking a tiled window raises it above a floating one. Hyprland keeps floats on top always; macOS has no way to pin a window without disabling SIP.
- `⌥⌃X` is Mission Control. Omarchy's dictation toggle has no macOS CLI.
- `PRINT` is `F13`.
- Moving an existing window *into* a workspace leaves it as a plain sibling rather than folding it into the spiral; AeroSpace has no callback for a moved window, only a new one. `⌥⌘arrow` nests it, `⌥b` rebalances.
- `⌥⌃,` (silence notifications) needs a one-time Shortcut, because macOS has no CLI for Focus: in Shortcuts.app make one named `Toggle Do Not Disturb` with a single Set Focus > Do Not Disturb > Toggle action. Until then the chord tells you so.

## Text editing

`⌥←/→` is macOS's word jump, but `⌥` is SUPER here, so the window manager has it. `macos-defaults.sh` gives the Linux keys their Linux meaning instead, as on Omarchy:

| | |
| --- | --- |
| `⌃←` `⌃→` | word left / right (add `⇧` to select) |
| `⌃⌫` `⌃⌦` | delete word back / forward |
| `Home` `End` | line start / end (add `⇧` to select) |
| `⌃Home` `⌃End` | document start / end |

That covers Cocoa and Electron/Chrome text fields (T3 Code, Slack, VS Code), once each app is relaunched. `⌃←/→` used to switch macOS Spaces, which AeroSpace never uses, so those system shortcuts are off. zsh gets the same keys plus Omarchy's bash habits: emacs line editing (zsh would otherwise pick vi mode from `EDITOR=nvim`), Up/Down searching history for what is typed, case-insensitive Tab completion.

## Apps that bind ⌥ chords

Any app shortcut that collides with an Omarchy chord loses to the window manager, as it would to Hyprland. T3 Code is the exception that matters, so skhd passes its chords through inside T3 only:

| chord | in T3 Code | everywhere else |
| --- | --- | --- |
| `⌘⌥⏎` | send in background | Tmux |
| `⌘⌥⇧A` | cycle appearance | Grok |
| `⌘⌥B` | right panel | (AeroSpace extra removed) |
| `⌥↑` | edit queued message | focus window above |

AeroSpace cannot pass a chord through per app, so a collision with an AeroSpace binding is settled by moving or dropping the binding, not by an exception.

## Not reproducible on macOS

Window transparency (`⌥⌫`), single-window square aspect, the webcam overlay, laptop-display toggles, scroll-to-switch-workspace, true tabbed groups, Hyprland animations, and F9 push-to-talk dictation (skhd has no key-release event).

## Testing against Omarchy

Two commands, both exit non-zero on a regression:

- `macarchy parity` is the static half. It reads Omarchy's own defaults (a sparse
  clone of the upstream repo cached in `~/.cache/macarchy/omarchy`, or
  `--omarchy /usr/share/omarchy` on an Omarchy machine) by running its Lua config
  against stand-ins, and checks every binding, bar widget and look-and-feel value
  against this Mac. A binding counts when the same chord does the same job here,
  or when `omarchy-parity.tsv` says where it went and why (moved, native to
  macOS, impossible, not applicable). Anything else fails: **missing**, a listed
  replacement that no longer exists (**broken**), or a chord Omarchy has given a
  new job (**conflict**). `--json` for the full table.
- `macarchy verify --windows` is the live half: real key presses and pointer
  moves on throwaway windows for tiling, focus, popups, floating windows,
  ⌥-drag, focus without raise, text keys, the clipboard and the audio mixer.

## Screenshots

`make docs` captures the bar, the tiling behaviour and a demo GIF into `docs/`,
then inserts the gallery into this README.

It has to run on the Mac itself. macOS gates screen capture behind a Screen
Recording grant that cannot be given to an ssh session from the command line, so
`screencapture` over ssh only ever returns "could not create image from display".

## For agents

`macarchy` is the single entry point, and [AGENTS.md](AGENTS.md) is the contract:
the ownership rule, the traps, and how to verify a change.

```sh
macarchy help              # every subcommand
macarchy doctor            # services, configs, disjointness, macOS settings
macarchy verify            # functional regression suite, non-zero exit on failure
macarchy verify --windows  # ...plus the real bindings on throwaway windows (~20s, unlocked screen)
macarchy bindings --json   # all 186 bindings from both configs, machine readable
macarchy keys              # human cheat sheet, generated from the live configs
macarchy reload            # restart all four services
```

## Startup

At login: AeroSpace (its own login item), skhd, SketchyBar, borders and AutoRaise
(launchd agents; AutoRaise's is `macarchy.autoraise`, not brew's), the mouse helper (started by AeroSpace) and Ghostty (login item, hidden with no window), so `⌥S` and `⌥Return` work
before anything is opened. `omarchy-mac-doctor` runs 25s after login and posts a
notification if anything is off. `macos-defaults.sh` also sets `pmset autorestart`
so a power cut does not leave the Mac off.

A locked screen is fine for remote work: iOS Simulators and Android emulators boot,
stream and take input through T3 Code's device hub while locked. Only the window
manager waits, since macOS hides windows from AeroSpace until unlock.

## Troubleshooting

`omarchy-mac-doctor` checks all four services, both configs, that they stay disjoint, that AeroSpace callbacks get `USER` (without it SketchyBar stops repainting), that `bordersrc` actually invokes borders, and the macOS settings the rig depends on.
