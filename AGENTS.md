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
macarchy reload     # retile with Spaceman, restart skhd
```

Always finish a change with `macarchy verify`. It presses the real chords with
`skhd -k` and reads Spaceman's state back from `spaceman ctl`, so it catches
"the file says so but nothing is registered".

## The one rule

Spaceman's config (`~/Library/Application Support/Spaceman/config.toml`) and
`~/.config/skhd/skhdrc` are **strictly disjoint**:

- **Spaceman** binds only its own commands, in `[shortcuts.bindings]`.
  `[shortcuts] defaults = false` keeps its built-in chords off; they collide
  with Omarchy's.
- **skhd** binds anything that runs a program, key synthesis, and the window
  actions Spaceman has no command for (close, quit, native fullscreen,
  minimize: `omarchy-mac-window`).

skhd's event tap sees every key first, so a chord bound in both never reaches
Spaceman. `macarchy doctor` compares the two and fails if they intersect. Never
add a chord to one without checking the other. `macarchy bindings --json` gives
both in one canonical chord form (`ctrl+alt+shift+cmd+key`).

## Layout

Every config in `$HOME` is a GNU stow symlink into this repo, so editing
Spaceman's `config.toml` edits `stow/spaceman/Library/Application Support/Spaceman/config.toml`.
After adding or renaming a file run `macarchy relink`. Before moving the repo
run `macarchy unlink`, or you leave dangling symlinks behind.

## Traps

**Spaceman edits its own config.** Settings, `spaceman config set` and
`omarchy-mac-gaps` write `config.toml` through the stow symlink and keep its
comments, so a toggle shows up in `git diff`. Commit it or revert it on purpose.
The parser rejects unknown keys; check an edit with
`spaceman config-check "$HOME/Library/Application Support/Spaceman/config.toml"`.
A save that fails validation keeps the last good config running and logs to
`~/Library/Application Support/Spaceman/agent.log`; nothing pops up.

**Spaceman's Settings › Shortcuts wipes the Omarchy chords.** Its Reset to
defaults button and its shortcut-modifier picker rewrite `[shortcuts]`: they
drop `defaults = false` and the whole `[shortcuts.bindings]` table, so Spaceman
falls back to its own 39 keys (`hotkeys: reloaded 39 shortcuts` in agent.log).
It happened on 2026-12-19. The doctor fails on it; restore with
`git checkout -- stow/spaceman`. SUPER stays on ⌥: moving it to ⌘ would take
⌘T/⌘F/⌘S/⌘1-9 from every app, and the Win key reaches ⌥ through
`omarchy-mac-keyboard-super` instead.

**Never `brew install --cask spaceman`.** That is Jaysce's Spaces indicator,
installed to the same `/Applications/Spaceman.app`. The window manager is
`anomalyco/tap/spaceman`, bundle id `anomaly.spaceman`; the doctor checks it.

**Pause before touching windows by hand.** Spaceman parks windows of hidden
workspaces in a screen corner and records where they came from in
`parked-windows.json`. Quit or uninstall it only with `spaceman ctl pause` (wait
for `"mode":"paused"`) then `spaceman ctl quit`, so every window comes back
first. After a crash, reopen Spaceman and let it restore; keep that file.

**Spaceman has no close, minimize or native-fullscreen command.**
`omarchy-mac-window` does them over Accessibility. It needs a grant, so it only
works when skhd (or a granted terminal) runs it; from ssh it prints
"no Accessibility grant".

**Spaceman remembers where an app's windows were.** A relaunched app's windows
go back to their old workspace, and the display switches there. Tests that open
throwaway windows must move them onto the test workspace afterwards
(`open_doc` does, with `spaceman ctl move-app`).

**Synthetic input is partial.** On 2026-12-18, with a RustDesk session
connected, keys posted from a T3 thread or over ssh reached global hotkeys
(Spaceman, skhd) and app menus (⌘,) but not text views, and Spaceman's hover
focus ignored posted pointer moves after the first run. So the clipboard,
text-key and focus-follows-mouse checks in `verify --windows` can fail from
there while working by hand; confirm by hand before chasing them.

**Window ids are CoreGraphics window numbers.** `spaceman ctl debug` lists only
what is on screen; `workspace-state.json` in Spaceman's Application Support
folder has every workspace (`slots` for 1-10, `floating` as [window, workspace]
pairs) and is rewritten within ~250 ms of a change, so `macarchy`'s `tiles` and
`floats` read it. Neither has titles: to find the window you just opened, diff
the ids before and after (`open_doc`). `frame` reads geometry from
CoreGraphics, which works over ssh.

**In-place editors break stow links.** `sed -i` and installers that rewrite
`~/.zshrc` replace the symlink with a real file, and then `stow` aborts the whole
install. `install.sh` moves such files to `*.pre-macarchy.<stamp>` first; copy
anything worth keeping into `stow/` before re-running it.

**A locked screen hides every window from Spaceman.** Window tests on a locked
Mac fail in confusing ways (new windows never tile, `focus` finds nothing), so
check `ioreg -n Root -d1 -a | plutil -extract IOConsoleUsers.0.CGSSessionScreenIsLocked raw -o - -`
first; `verify --windows` does. Over ssh the accessibility API (System Events)
reports zero windows for every app even when unlocked: read geometry from
CoreGraphics instead (the `frame` helper in `macarchy`).

**Terminals open in Rex, through its CLI.** `omarchy-mac-run` calls `rex run`, which
talks to the Rex server over its socket. Don't drive a terminal over AppleScript:
macOS needs an Automation grant per calling app, and an unanswered grant prompt
hangs the call with no error. ⌥` is Rex's Quick Terminal, a global shortcut set in
Rex's own Settings, so it shows in neither config. Ghostty is gone; don't bring it back.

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

**Per-app exceptions live in skhd blocks**, never Spaceman (it has none):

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

- `ps pcpu` is a **lifetime average**, not current load. It once reported the
  window manager at 19% right after a test sweep when it was idling at 0.5%.
  Diff `ps -o time=` across a sleep instead.
- Verifying a change needs a **dirty starting state**. Put the thing in the
  wrong state first, then act, then re-read. Testing a state that is already
  correct proves nothing.

## Key mapping

Omarchy `SUPER` = `Option`, Omarchy/Hyprland `ALT` = `Command`, `CTRL` = `Control`.
So `SUPER + SHIFT + ALT + F` is `⌥⇧⌘F`. `omarchy-mac-keyboard-super` can put SUPER on
a PC keyboard's Win key, but Siam's Mac mini runs stock: Alt = ⌥ (SUPER), Win = ⌘.
Don't run the swap there unless asked for it by name. It moves every ⌘ shortcut to Alt,
and on 2026-12-24 that made T3 Code and Tinycast unusable. ⌥Space is Tinycast and
⌘Space is Grok Bot's quick chat.

Because SUPER is `⌥`, app shortcuts on `⌥` chords collide. Before binding a new
chord, check the apps in use (T3 Code's live list: `~/.t3/userdata/keybindings.json`,
where `mod` is `⌘` and `alt` is `⌥`). `macarchy verify` fails when any T3 shortcut is
swallowed (`omarchy-mac-t3keys` lists them): pass it through with an skhd block,
or, for a Spaceman chord, move it to skhd as `spaceman ctl <command>` first
(Spaceman has no per-app exceptions; `⌥↑` is the example). README's "Apps that
bind ⌥ chords" has the policy.

Coverage against Omarchy is measured, not counted: `macarchy parity`. Every
Omarchy binding without a same-chord, same-job Mac binding needs a line in
`omarchy-parity.tsv` (moved / native / adapted / impossible / na / skip, with the
reason). When Omarchy upstream changes, parity fails on **missing** (new
binding), **conflict** (a chord given a new job) or **broken** (a listed
replacement gone); fix the binding or the table, never the checker. Its chord
mapping is README's key model; `scripts/omarchy-bindings.lua` reads Omarchy's
Lua config by executing it against stand-ins.
