# GigaLean for Neovim

Use Neovim 0.11+ with curl. Add `ricfulop/gigalean.nvim` (`v1.1.0`) to your plugin manager or put this directory on your runtime path. Telescope and plenary are optional. The fallback uses `vim.ui.select`.

Run `:GigaLeanSearch Nat.add_comm`, `:GigaLeanType`, `:GigaLeanPaper 2501.03234`, `:GigaLeanMissing`, `:GigaLeanTranslate` (deterministic zero-LLM Lean 4 → English reader), or `:GigaLeanSpecAudit` (statement-specification alignment auditor). A visual range preloads whole lines. Review the prompt before sending. Enter on a result opens its pinned GitHub source; Telescope previews show `[Mathlib/Core]` / `[CSLib]` / `[External]` scope badges, `[T0]` kernel-verification badges, compiled `.olean` elaborated types, toolchain info, and canonical duplicate counts.

```lua
require('gigalean').setup({
  server = 'https://api.gigalean.org',
  telescope = true,
  prefer_mathlib = true,    -- rank Mathlib/Lean core lemmas first
  prefer_cslib = 'auto',    -- auto-promotes leanprover/cslib when lake-manifest.json references cslib
  exclude_private = true,   -- hide private/internal declarations
  sorry_free = true,        -- exclude declarations containing sorry by default
  t0_only = false,          -- set true to restrict to T0 cryptographically kernel-verified declarations
  include_compiled = true,  -- include compiled .olean elaborated types
  deduplicate = true,       -- collapse canonical duplicates across forks
  lean_version = nil,       -- set e.g. '4.37.1' or 'auto' (reads workspace lean-toolchain)
  api_key = nil,            -- optional glk_... key (or $GIGALEAN_KEY) sent via X-GigaLean-Key
})
require('telescope').load_extension('gigalean')
```

Use `:Telescope gigalean theorem` or substitute `type`, `paper` or `missing`. Type searches disable upstream forwarding. No credentials or Lean downloads required. Use loopback HTTP with an explicit port for local hosting.

[Explore GigaLean](https://gigalean.org) · [GigaLean Code for VS Code, Cursor and VSCodium](https://github.com/ricfulop/gigalean-vscode)
