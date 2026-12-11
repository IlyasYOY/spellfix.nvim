# spellfix.nvim Agent Guidelines

## Scope and compatibility

- Support Neovim 0.13 and newer.
- Preserve `:SpellFix`, explicit range handling, setup options, and the Lua
  API documented in `README.md` and `doc/spellfix.txt`.
- Preserve asynchronous review and syntax-aware scanning through Neovim's
  `spellbadword()`.
- Keep `vim.ui.select()` and `vim.ui.input()` as the UI integration points.
- Preserve buffer changedtick checks, single-session ownership, spellfile
  writes, and restoration of window spell state and cursor position.

## Repository structure

- Runtime modules live under `lua/spellfix/`; focused and integration specs live under `test/`.
- Automatic command registration remains in `plugin/spellfix.lua`.
- Vim help lives in `doc/spellfix.txt`; keep `doc/tags` synchronized.
- Isolate harness state under ignored `.deps/` and fixtures under `.test-work/`.

## Development commands

- `make check` is the canonical non-mutating lint, test, and help check.
- `make test` runs the upstream harness pinned to Neovim v0.13.0.
- `make test TEST_FILE=test/spellfix_spec.lua` runs one spec.
- `make format` formats Lua sources.

Do not commit, push, tag, or publish unless the user explicitly asks.
