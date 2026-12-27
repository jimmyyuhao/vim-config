# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A personal Linux development-environment toolkit (git repo name: `vim-config`). It contains no application code, no build system, and no tests. It has two kinds of content:

1. **Dotfiles** (`dotfiles/`) — config files that `init.sh` symlinks into `$HOME` (`.bashrc`, `.zshrc`, `.vimrc`, `.tmux.conf`, `.Xdefaults`, `.Xresources`, plus the `.vim` and `.tmux` directories from `vimTools/` and `tmuxTools/`).
2. **Per-tool install/build scripts** — each `<name>Tools/` directory holds a `BuildCmd.sh` (apt installs and/or from-source configure/make) plus git submodules of the upstream tools themselves.

## Setup / common commands

```bash
./init.sh                 # symlink all dotfiles into $HOME (run from repo root)
git submodule update --init --recursive   # fetch tool sources (vim, tmux, oh-my-zsh, ctags, Bear, fzf, ...)
```

Vim plugins are managed by vim-plug; `init.sh` also installs `plug.vim`, then `:PlugInstall` inside vim.

To build a tool from source, run its script, e.g. `vimTools/VimBuildCmd.sh` or `tmuxTools/BuildCmd.sh`. These scripts assume Debian/Ubuntu and use `sudo apt-get` for dependencies.

Docker dev images live in `dotfiles/docker/` (`ubuntu_dev_2404.dockerfile` with `ubuntu_dev_2404_build.sh`; older `dockerfile.ubuntu2204`).

## Structure notes

- `dotfiles/vimrc/` contains one directory per vim plugin with a `.vim` config fragment; the top-level `dotfiles/vimrc/.vimrc` ties them together. Edit plugin-specific settings in the fragment, not the main `.vimrc`.
- Submodules are pinned to old upstream commits (e.g. vim 8.2, tmux 3.2a) intentionally — this repo reproduces a known-working environment, so don't bump them unprompted.
- The `.gitmodules` entry for `vimTools/ThirdPartyTools/fzf` is misconfigured (its path/url lines are inconsistent), which is why that directory shows up untracked. Fixing it requires editing `.gitmodules`.
- `tmuxTools/BuildCmd.sh`, `xtermTools/BuildCmd.sh`, `chromeTools/BuildCmd.sh` and several notes files contain Chinese comments/notes; keep that style when editing them.
