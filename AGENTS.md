# AGENTS.md

Hammerspoon config in Lua 5.4. `init.lua` loads `app.lua`, which starts every module listed in `user/features.lua` and binds the leader tree (`user/leader.lua`) and direct hotkeys (`user/direct.lua`).

## How a change reaches Hammerspoon

On the Mac `~/.hammerspoon` is linked by home-manager (nix-link, dotfiles module `modules/home/hammerspoon`) to this clone, `~/Development/yoshintame/hammerspoon-config`; without the clone it links the revision locked in dotfiles, from `/nix/store`. Hammerspoon reloads when a file here is saved, so an edit in the clone is live at once. The dotfiles module also provides `~/.local/share/hammerspoon/site` (`private.lua`, the Coffee and Zoom spoons).

The dotfiles pin needs no manual bump: once a commit is pushed to `main`, Renovate moves the revision in dotfiles.

## Trying a worktree live

Worktrees of this repo live under `~/.local/share/worktrees/hammerspoon-config/<branch>` (worktrunk). Only the clone is live. To run a worktree, use `dot dev hs <branch|path>`: it points `~/.hammerspoon` at the worktree and restarts Hammerspoon. When done, `dot dev hs off` restores the home-manager link; `dot dev hs` shows which config is live. `dot link` and `dot rebuild` also reset it.

Do not write `MJConfigFile` with `defaults` and do not copy worktree files into the clone to try them.

## Layout

- `engine/` — mechanics: hotkey binding, leader modal, chords, keycodes, processes, deeplinks, timers.
- `actions/` — named actions used by the binds: apps, windows, input, open, finder, network, power, maintenance.
- `features/` — self-contained modules with `start(config)`, enabled from `user/features.lua`.
- `user/` — user settings: which features run, the leader tree and direct hotkeys.
- `spec/` — busted specs for the pure modules of the config (`.busted` sets the module path to the repo root).
- `Spoons/SmsOtp.spoon/` — local spoon with a busted suite in `spec/`.
- `generated/proxy-bindings.lua` — codegen from `~/.dotfiles/modules/shared/proxy-bindings.yaml` (`mise run dot:proxy-bindings` in dotfiles); do not edit.

## Checks

- `hk check --all --slow` runs everything CI runs: `luac -p`, stylua, selene, the busted suites of `spec/` and the spoon (step `test`), secrets, whitespace and workflow lint. `hk fix --all` applies stylua.
- Tests alone: `hk check --all -S test`.
- Tools come from `mise install`. busted and dkjson (the spec reads `rules.json` with it) are installed by luarocks into the mise Lua prefix in the Lua postinstall, which runs only when Lua is installed: after changing their versions in `mise.toml` run `mise install -f lua`. Renovate does not see the versions in the postinstall, so they are bumped by hand.

## Gotchas

- **Hooks.** hk runs `luac -p`, stylua, selene and busted on pre-commit and Conventional Commits on commit-msg; install once per clone with `hk install --mise`.
- **Hand-aligned files.** `user/` holds the hand-aligned bind tables (leader, direct, raycast-nav in features), so stylua skips the whole directory; `engine/keycodes.lua` is aligned by hand too. The exclusions live only in `.styluaignore`; hk runs stylua with `--respect-ignores`. Keep the alignment when editing them.
- **selene and Lua 5.4.** The selene release build has no Lua 5.3+ parser, so the std `hammerspoon.yml` is a lua51 base plus the 5.2+ library, 5.1-only globals marked `removed`. `features/coffee-lid.lua` uses floor division `//`, which that parser rejects, so selene skips it; `luac -p` still checks its syntax.
- **Allowed selene lints.** `mixed_table` is allowed because bind rows mix positional fields with named options (`app`, `layout`, `onRepeat`) by design; `bad_string_escape` because the 5.1 rules flag the valid `\u{…}` escapes, which `luac -p` checks instead. The globals `ipc` and `configWatcher` in `init.lua` are kept global on purpose so the IPC module and the config watcher are not garbage collected, hence the `ignore_pattern`s.
