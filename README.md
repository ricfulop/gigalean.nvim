# GigaLean for Neovim

Use Neovim 0.11+ with curl. Add `ricfulop/gigalean.nvim` to your plugin manager or put this directory on your runtime path. Telescope and plenary are optional. The fallback uses `vim.ui.select`.

Run `:GigaLeanSearch Nat.add_comm`, `:GigaLeanType`, `:GigaLeanPaper 2501.03234`, `:GigaLeanMissing`, or `:GigaLeanTranslate` (deterministic zero-LLM Lean 4 → English reader). A visual range preloads whole lines. Review the prompt before sending. Enter on a result opens its pinned GitHub source.

```lua
require('gigalean').setup({
  server = 'https://api.gigalean.org',
  telescope = true,
  prefer_mathlib = true,   -- rank Mathlib/Lean core lemmas first & tag [Mathlib/Core] vs [External]
  exclude_private = true,  -- hide private/internal declarations
  sorry_free = false,      -- set true to exclude declarations containing sorry
  lean_version = nil,      -- set e.g. '4.36.0' or 'auto' (reads workspace lean-toolchain)
  api_key = nil,           -- optional glk_... key (or $GIGALEAN_KEY) sent via X-GigaLean-Key
})
require('telescope').load_extension('gigalean')
```

Use `:Telescope gigalean theorem` or substitute `type`, `paper` or `missing`. Type searches disable upstream forwarding. No credentials or Lean downloads required. Use loopback HTTP with an explicit port for local hosting.

[Explore GigaLean](https://gigalean.org) · [GigaLean Code for VS Code, Cursor and VSCodium](https://github.com/ricfulop/gigalean-vscode)
