# GigaLean for Neovim

Use Neovim 0.11+ with curl. Put this directory on your runtime path or install with your plugin manager. Telescope and plenary are optional. The fallback uses vim.ui.select.

Run `:GigaLeanSearch Nat.add_comm`, `:GigaLeanType`, `:GigaLeanPaper 2501.03234` or `:GigaLeanMissing`. A range preloads whole lines. Review the prompt before sending. Enter on a result opens its pinned GitHub source.

```lua
require('gigalean').setup({ server = 'https://api.gigalean.org', telescope = true })
require('telescope').load_extension('gigalean')
```

Use `:Telescope gigalean theorem` or substitute type, paper or missing. Type searches disable upstream forwarding. No credentials or Lean downloads required. Use loopback HTTP with an explicit port for local hosting.
