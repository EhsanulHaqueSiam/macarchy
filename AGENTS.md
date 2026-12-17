# Working on macarchy

Read this before changing anything. It is written for coding agents but the
traps are real for humans too; most cost hours to find.

## One command

```sh
macarchy help       # every subcommand
macarchy doctor     # health: services, both configs, disjointness, macOS settings
macarchy verify     # functional regression suite, non-zero exit on failure
macarchy verify --windows   # plus live window and desktop checks (~45s; skips on a locked screen)
macarchy parity     # score against upstream Omarchy: bindings, bar, look and feel; exits 1 on gaps
macarchy bindings --json   # every binding from both configs, machine readable
macarchy keys       # the human cheat sheet, generated from the live configs
macarchy reload     # restart aerospace, skhd, sketchybar, borders
```

Always finish a change with `macarchy verify`. It exercises the real bindings
through `aerospace trigger-binding`, so it catches "the file says so but nothing
is registered".

## The one rule

`~/.aerospace.toml` and `~/.config/skhd/skhdrc` are **strictly disjoint**:

- **AeroSpace** binds only native AeroSpace commands. No process spawn, except
  the resize chords, which chain `omarchy-mac-float` after `resize` (see Traps).
- **skhd** binds anything that runs a program, plus key synthesis.

A chord bound in both fires twice. `macarchy doctor` diffs the two files and
fails if they intersect. Never add a chord to one without checking the other.

## Layout

Every config in `$HOME` is a GNU stow symlink into this repo, so editing
`~/.aerospace.toml` edits `stow/aerospace/.aerospace.toml`. After adding or
renaming a file run `macarchy relink`. Before moving the repo run
`macarchy unlink`, or you leave 51 dangling symlinks behind.

## Traps

**AeroSpace callbacks need `USER`.** With `inherit-env-vars = false` a callback
gets only what `[exec.env-vars]` lists. `sketchybar --trigger` aborts with
`'env USER' not set!`, exits 1, and AeroSpace swallows it. The symptom is
maddeningly specific: switching to a workspace that *has* windows repaints fine
(`on-focus-changed` covers it) while switching to an *empty* one does nothing.
Debug callbacks with `env -i PATH=... /bin/bash -c '<the command>'` and read
stderr; AeroSpace never shows it. `aerospace list-exec-env-vars` prints what
callbacks actually receive.

**`bordersrc` must end by invoking `borders`.** JankyBorders execs that file when
started with no arguments. A file that never calls `borders` leaves it running on
stock defaults while `pgrep borders` looks perfectly healthy.

**Window opening is dwindled by `omarchy-mac-dwindle`**, wired as the LAST
`on-window-detected` entry. AeroSpace stops at the first matching rule, so
floating apps never reach it. That entry needs an explicit `if = 'true'`:
omitting `if` is a hard error, and AeroSpace rejects the WHOLE config on one
error while silently keeping the old one, so always check `aerospace
reload-config` output rather than assuming a change took.

**`exec-and-forget` is only legal as a whole command.** `test ... && exec-and-forget x`
is a config error (AeroSpace's shell refuses it). To run a helper after a native
command, bind an array: `['resize smart -100', 'exec-and-forget ...']`. An array
is a sequence, so the helper runs whatever `resize` returned; that is why
`omarchy-mac-float` checks for a floating window itself. Bare `$` in an `if`
regex is also an error: quote it, `"test %{window-title} ~= '^x$'"`.

**Callbacks name their window.** `on-window-detected` hands the new window over as
`AEROSPACE_WINDOW_ID`, and commands like `join-with` act on it. Never read
`--focused` there: a popup or background window is detected without taking
focus. `omarchy-mac-dwindle` reads the id, and counts only tiled windows.

**`split` is a no-op** while `enable-normalization-flatten-containers = true`.
AeroSpace says so itself. Use `join-with`, which is what `⌥⌘arrow` is bound to.

**⌥-drag is `omarchy-mac-mouse`, not a drag app.** AeroSpace follows a mouse move
of a tiled window only while `NSEvent.pressedMouseButtons == 1`, and any ⌥-drag
tool must swallow the click, so with Easy Move+Resize every tile snapped straight
back mid-drag. The helper drives AeroSpace instead: lift = `layout floating`, drop
= focus the tile under the pointer, `layout tiling` (lands after the focused tile),
`join-with` and `swap` toward the pointer's side. It runs as AeroSpace's child to
use its Accessibility grant. While a tile is dragged the real window is parked
off-screen and a Core Animation ghost (`Ghost`, an accessory-app window AeroSpace
ignores) stands in; `dropSlot` must keep the same rule as `finish()` or the
preview lies about where the tile lands. After `make mouse`, `pkill -x omarchy-mac-mouse` and
switch workspace, and `exec-on-workspace-change` starts the new build. Started from
a shell it exits with "no Accessibility grant". Keep Easy Move+Resize off; doctor
flags it.

**Floats over tiles is the helper's job, and macOS 27 makes it fiddly.** AXRaise
on a background app's window returns success and moves nothing; the SkyLight
`_SLPSSetFrontProcessWithOptions(kCPSUserGenerated)` activates the app but no
longer raises the window. What works: activate the float's app, then AXRaise
it, then focus the tile without raising (kCPSNoWindows + yabai's make-key
records). The click's own raise lands up to ~300 ms after the activation and the
mouse-up can raise again, so `raiseFloats` polls for it and re-checks twice.

**A helper started from an AeroSpace callback inherits `AEROSPACE_WINDOW_ID`**
(and `AEROSPACE_FOCUSED_WORKSPACE`, ...), and the `aerospace` CLI takes it as the
target of every command it runs. `omarchy-mac-mouse` clears them at start: with a
stale id, `workspace prev` stepped relative to whatever window launched it. Any
long-running helper started that way must do the same. `workspace next|prev`
also needs `--no-stdin` outside a terminal.

**AeroSpace floats every window without an enabled fullscreen button**, taking it
for a dialog. On macOS 27 Notes, Maps, Music and TV expose none, so
`omarchy-mac-dwindle` runs `omarchy-mac-retile` first, which tiles a float that
is a standard, minimizable, zoomable, resizable window. Check a window's traits
with an AX dump run through AeroSpace (a shell has no Accessibility here).

**Never run brew's AutoRaise binary.** macOS keys a bare binary's Accessibility
grant on its real path and its signature; brew's is ad-hoc signed (cdhash) under
`Cellar/autoraise/<version>`, so every upgrade or reinstall loses the grant while
the old row still shows ON. `omarchy-mac-autoraise` copies each build to
`~/.local/libexec/macarchy/AutoRaise`, signs it with the local certificate in
`~/Library/Keychains/macarchy-signing.keychain-db` (identifier `macarchy.autoraise`)
and runs it from the `macarchy.autoraise` LaunchAgent; a different binary signed
the same way at that path was verified to keep the grant. If a grant does go
stale, toggling changes nothing: remove the row with `-`, restart, switch the new
row on, restart again. Keep the `--with-dexperimental_focus_first` build:
`delay=0 focusDelay=1` (focus without raising) does not exist without it, and
raising buries every floating window. AutoRaise's start-up prompt has a Deny
button that switches the grant off; answer it with Open System Settings.

**In-place editors break stow links.** `sed -i` and installers that rewrite
`~/.zshrc` replace the symlink with a real file, and then `stow` aborts the whole
install. `install.sh` moves such files to `*.pre-macarchy.<stamp>` first; copy
anything worth keeping into `stow/` before re-running it.

**A stale bar-hidden state file re-hides the bar on every reload.**
`bar-toggle.sh` persists to `~/.local/state/sketchybar/hidden` and sketchybarrc
replays it. Diagnose with `sketchybar --query <item> | jq .bounding_rects`: a
hidden bar parks items at origin `-9999,-9999`.

**A locked screen hides every window from AeroSpace.** Window tests on a locked
Mac fail in confusing ways (new windows never tile, `focus` finds nothing), so
check `ioreg -n Root -d1 -a | plutil -extract IOConsoleUsers.0.CGSSessionScreenIsLocked raw -o - -`
first; `verify --windows` does. Over ssh the accessibility API (System Events)
reports zero windows for every app even when unlocked: read geometry from
CoreGraphics instead (the `frame` helper in `macarchy`).

**Terminals open in Rex, through its CLI.** `omarchy-mac-run` calls `rex run`, which
talks to the Rex server over its socket. Don't drive a terminal over AppleScript:
macOS needs an Automation grant per calling app (skhd and sketchybar separately), and
an unanswered grant prompt hangs the call with no error. That is how the bar's update
click broke under Ghostty. Ghostty stays only for the ⌥S quick terminal; never go
back to `open -na Ghostty`, every call started a Ghostty that outlived its window.

**Non-interactive ssh reads only `~/.zshenv`.** Tool environment that scripts
and agents need (Android SDK, `JAVA_HOME`, PATH) lives there, not in `.zshrc`.
T3 Code's device hub runs `avdmanager`/`emulator`/`adb` over plain ssh; with
them in `.zshrc` it reported `Failed to run avdmanager list avd`. After moving
env, kill the hub (`pkill -f expo-device-hub`) so T3 restarts it with the new one.

**Never restart skhd over ssh while the Mac is locked.** skhd aborts at start
when secure input is held (`secure keyboard entry is enabled by ... 'loginwindow'`),
so a restart from a locked or signed-out console takes the launcher half down until
someone unlocks. launchd retries every ~10s, so it heals itself on unlock. The same
lock makes `skhd -k` a no-op, so chords cannot be tested headlessly then; run the
script a binding calls instead. Check with `ioreg -l -w0 | grep SecureInputPID`.

**Per-app exceptions live in skhd blocks**, never AeroSpace (it has none):

```
alt + cmd - return [
  "t3 code (nightly)" ~
  * : ~/.local/bin/omarchy-mac-tmux  # Tmux
]
```

`~` passes the chord through to that app; names are the lowercased process
name. Keep `chord [`, `]` and `* : cmd  # desc` on their own lines: the doctor,
`macarchy bindings` and the ⌥K generator read the chord from `chord [` and the
command and description from the `*` line.

**skhd 0.3.9** has no `.shell` directive (it errors and ignores the rest of the
file) and no key-release event, so push-to-talk style bindings are impossible.
Errors go to `/tmp/skhd_$USER.err.log`; skhd exits 0 regardless.

**Do not run the pickers over ssh.** `omarchy-mac-menu-bar`, the wifi and
bluetooth bar clicks, and `omarchy-mac-transcode` open a blocking
`osascript choose from list`. Pass arguments instead, or you hang the session
until `pkill -x osascript`.

**Testing input over ssh works here.** `sshd-keygen-wrapper` holds Accessibility,
so a small Swift `CGEvent` poster can click, drag and ⌥-drag from ssh. Set
`kCGMouseEventDeltaX/Y` on drag events: drag tools move windows by the
deltas, and a drag without them silently does nothing.

**Screen capture does not work over ssh** (`could not create image from
display`). macOS gates it behind a Screen Recording grant that cannot be given
to sshd from the command line. `macarchy docs` must run on the Mac itself. A
command skhd runs inherits skhd's Screen Recording grant, so for a one-off look
bind a throwaway chord to `screencapture -x`, fire it with `skhd -k`, and remove
the binding again.

**The launcher is Tinycast, not Raycast.** Tinycast also registers `raycast://`,
but it sends those links to its Raycast-extension handler and never to a
built-in, so `raycast://extensions/raycast/clipboard-history/...` fails with an
extension error. Bind `tinycast://` (launcher) or `tinycast://command/<slug>`
(a built-in, slug from `CommandID.swift` in abue-ammar/tinycast).

**`grep -c` prints `0` and exits `1`** when nothing matches, so the common
`$(grep -c x file || echo 0)` yields `"0\n0"` and every equality test against it
fails. This bit twice here. Assign, then default: `n=$(grep -c ...); n=${n:-0}`.

## Measuring

- `ps pcpu` is a **lifetime average**, not current load. It reported AeroSpace at
  19% right after a test sweep when it was idling at 0.5%. Diff `ps -o time=`
  across a sleep instead.
- `sketchybar --query <item>` puts the script under `.scripting.script`, not
  `.script`. Querying the wrong path returns null and reads like a lost script.
- Verifying a repaint needs a **dirty starting state**. Corrupt it first
  (`sketchybar --set space.1 label=XX`), then act, then re-query. Testing a
  repaint that is already correct proves nothing.

## Key mapping

Omarchy `SUPER` = `Option`, Omarchy/Hyprland `ALT` = `Command`, `CTRL` = `Control`.
So `SUPER + SHIFT + ALT + F` is `⌥⇧⌘F`. On a PC keyboard put SUPER on the Win key
with `omarchy-mac-keyboard-super`.

Because SUPER is `⌥`, app shortcuts on `⌥` chords collide. Before binding a new
chord, check the apps in use (T3 Code's live list: `~/.t3/userdata/keybindings.json`,
where `mod` is `⌘` and `alt` is `⌥`). `macarchy verify` fails when any T3 shortcut is
swallowed (`omarchy-mac-t3keys` lists them): pass it through with an skhd block,
or, for an AeroSpace chord, move it to skhd first (AeroSpace has no per-app
exceptions; `⌥↑` is the example). README's "Apps that bind ⌥ chords" has the policy.

Coverage against Omarchy is measured, not counted: `macarchy parity`. Every
Omarchy binding without a same-chord, same-job Mac binding needs a line in
`omarchy-parity.tsv` (moved / native / adapted / impossible / na / skip, with the
reason). When Omarchy upstream changes, parity fails on **missing** (new
binding), **conflict** (a chord given a new job) or **broken** (a listed
replacement gone); fix the binding or the table, never the checker. Its chord
mapping is README's key model; `scripts/omarchy-bindings.lua` reads Omarchy's
Lua config by executing it against stand-ins.
