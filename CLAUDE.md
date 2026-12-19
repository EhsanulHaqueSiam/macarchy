See [AGENTS.md](AGENTS.md).

Quick start: `macarchy help`, then `macarchy doctor`. Finish every change with
`macarchy verify`.

The one rule: Spaceman's `config.toml` (Spaceman commands only) and
`~/.config/skhd/skhdrc` (anything that launches a program) must stay disjoint,
or skhd swallows the chord before Spaceman sees it.
