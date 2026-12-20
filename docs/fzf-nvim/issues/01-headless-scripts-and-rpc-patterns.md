# 01: Headless script shipping and RPC patterns in plugins

Type: research
Status: claimed
Blocked by: None (can start immediately)

## Question

Two facts the spec needs from outside this repo:

1. How do Neovim plugins locate and invoke their own headless scripts — resolving script paths from the plugin's runtime files, `nvim -l` vs `-c`, passing the parent's `servername` — and what do existing fzf-frontend plugins do for a terminal-buffer-fzf-plus-helper-scripts architecture? Cite primary sources (Neovim docs, plugin source).
2. What is known about headless `nvim` startup cost and how it can be reduced or amortized: `--clean -u NONE` today, persistent worker over RPC, inlining trivial sources.

Deliverable: one cited markdown file in the repo, linked from this ticket's answer.
