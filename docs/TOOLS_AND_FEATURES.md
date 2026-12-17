# Nix-darwin and Omarchy tools/features report

## Scope

Reviewed:

- **Active Mac configuration:** `main` at `fc920f3`
- **Omarchy worktree:** `.worktrees/omarchy-shared`, branch `omarchy-shared` at `22c97ee`

"Installed" below means **declared by the configuration**. I did not activate either configuration or inspect live services.

The Omarchy branch primarily refactors the Mac configuration into shared and platform-specific modules. Its documentation states that the Mac package set remains equivalent to `main`.

---

## 1. Configuration targets

| Target | Platform | What it manages |
|---|---|---|
| `darwinConfigurations.gotcha-M2` | Apple Silicon macOS | Full nix-darwin system, Home Manager, Homebrew applications, launchd services, macOS preferences |
| `homeConfigurations.omarchy` | `aarch64-linux` | Standalone Home Manager user environment on an existing ARM64 Arch/Omarchy installation |
| `packages.aarch64-linux.nhswitch` | Omarchy Linux | Validated build/switch wrapper using the pinned Home Manager |
| `packages.aarch64-linux.home-manager` | Omarchy Linux | Pinned Home Manager executable |

Omarchy does **not** install NixOS, replace Arch, manage the bootloader, or take ownership of the Omarchy desktop.

---

## 2. Shared command-line tools

These are present in the Mac setup and in the Omarchy branch's shared `home/common.nix`.

| Category | Tools |
|---|---|
| **AI and agents** | Claude Code, Goose CLI, Avante Neovim plugin |
| **Git and source control** | Git, GitHub CLI, Tig, Jujutsu, LazyJJ, git-credential-oauth |
| **Search and files** | ripgrep, fd, fzf, bat, eza, zoxide |
| **Terminal sessions** | tmux, Zellij, sesh |
| **Shell and history** | Zsh, Starship, Atuin |
| **Development** | Neovim, just, direnv, nix-direnv, ast-grep, FlakeHub CLI (`fh`) |
| **Secrets** | SecretSpec CLI |
| **Monitoring** | btop |
| **Bitcoin** | `bitcoind` package; no Bitcoin service is configured |
| **Helpers** | `reloadzsh`, `ast-grep-mcp-server` |

The AST-grep MCP command is a wrapper that:

- Uses the Nix-provided `ast-grep` binary.
- Supplies `uv`, Git, and `ast-grep` at runtime.
- Launches a pinned Python MCP server through `uvx`.

### Git behavior

- `git co` → `checkout`
- `git st` → `status`
- Pulls use rebase.
- OAuth credential support is enabled.
- The Mac additionally configures the Buzz/Nostr credential helper for the Buzz Git host.

---

## 3. Shell, editor, and terminal features

### Zsh

- XDG-based configuration under `~/.config/zsh`.
- Autosuggestions and syntax highlighting.
- History substring search.
- Saves up to **2,000,000 history entries**.
- Neovim as `EDITOR`.
- Optional private environment file: `~/.config/zsh/private-env`.
- Optional `REX_BIN_DIR` added to `PATH`.
- Devenv shell hook:
  - Unconditional on the original Mac configuration.
  - Conditional on `devenv` being available in the shared configuration.
- Plugins:
  - `zsh-you-should-use`
  - `zsh-auto-notify`

### Neovim

Neovim is the default editor and provides the `vim` alias. Python and Ruby provider support are disabled.

Installed plugins:

- vim-fugitive
- vim-vinegar
- vimelette
- bufexplorer
- telescope.nvim
- nvim-treesitter
- nvim-treesitter-textobjects
- vim-surround
- vim-commentary
- gitsigns.nvim
- lualine.nvim
- vim-obsession
- nvim-web-devicons
- avante.nvim
- which-key.nvim

Additional configuration includes comma as leader key, automatic directory switching, Git and buffer shortcuts, disabled mouse support, and a Neovide Mononoki font preference.

### tmux

- Prefix changed to **Ctrl-a**.
- Window numbering starts at 1.
- New windows inherit the current pane path.
- Configuration reload binding.
- Plugins:
  - **sessionist**
  - **resurrect**, including Vim/Neovim session restoration
  - **continuum**, saving every five minutes
- On macOS, continuum starts tmux at boot with fullscreen iTerm.
- Linux deliberately omits the macOS boot options.
- The Mac applies a custom build that disables jemalloc.

### Related terminal behavior

- **sesh:** tmux integration on key `z`.
- **fzf:** tmux shell integration enabled.
- **Zellij:** mouse and pane frames disabled; a tmux-style Ctrl-a mode is configured.
- **Atuin:** enabled with Zsh integration.
- **McFly:** explicitly disabled.
- **Starship:** concise directory/prompt display with repository-independent directory truncation.
- **bat:** Solarized Light theme.

---

## 4. macOS-only system tools

The nix-darwin system profile installs:

- Vim
- Starship
- `nixfmt`
- Devenv **v2.4.0**
- `nh`

Additional Mac-only Home Manager packages:

| Tool | Purpose |
|---|---|
| `nhswitch` | Runs `nh darwin switch -H gotcha-M2`, then refreshes tmux's global `PATH` |
| Colima | Container/Linux VM runtime |
| Podman | Container engine |
| `docker` shim | Delegates Docker CLI calls to Podman |
| aria2 | Fast downloads, originally added for Xcode `.xip` downloads |
| Brave | Browser installed through Nix |

Colima, Podman, and `bitcoind` are packages only; this configuration does not declare background services for them.

---

## 5. GUI applications

### Homebrew casks

Both Mac versions configure these **19 casks**:

- **Browsers and communication:** Google Chrome, Firefox, Thunderbird, Signal, WhatsApp, Telegram, Discord
- **Productivity:** Raycast, Espanso, Obsidian, LibreOffice, Beamer
- **Media:** MuseScore, VLC
- **Storage and utilities:** Dropbox, GrandPerspective, iStat Menus
- **Virtualization/container desktop tools:** OrbStack, UTM

Homebrew is managed through `nix-homebrew`:

- Apple Silicon and Intel/Rosetta prefixes are enabled.
- Taps are immutable and pinned through the flake.
- Activation performs Homebrew updates.
- The normal quarantine behavior is retained.
- The formula list is empty; declared Homebrew applications are casks.

### Nix-installed or directly packaged applications

| Application | Installation method |
|---|---|
| **Brave** | Nix package |
| **Say It 0.1.9** | Pinned DMG extracted and copied to `/Applications/Say It.app` |
| **Agentaps 0.8.0** | Pinned DMG extracted and copied to `/Applications/Agentaps.app` |

Say It also installs:

- A `sayit` CLI wrapper.
- Its bundled agent skill.
- Automatic-update preference disabled in favor of Nix-managed upgrades.
- A manual first-run requirement to launch the app and download a speech model.

Agentaps and Say It use activation stamps so a changed Nix store version replaces the installed application.

---

## 6. Maple private-AI proxy

A pinned `maple-proxy` is built from the Maple monorepo with Rust.

Configuration:

- Listens only on **`127.0.0.1:8800`**
- Backend: `https://enclave.trymaple.ai`
- PCR0 environment: `production`
- Request timeout: 300 seconds
- Stream idle timeout: 300 seconds

Platform integration:

- **macOS:** launchd agent, starts at load and remains alive; stdout/stderr go to `~/.local/state/maple-proxy.*.log`.
- **Omarchy:** `systemd --user` service wanted by `default.target`, restarting every five seconds after failure.

No Maple credentials or attestation secrets are provisioned. A listening socket alone is not treated as proof of backend connectivity or attestation.

---

## 7. Agent skills, recipes, and models

### Skills

The registry installs:

- **3 standalone skills:** `add-skill`, `grilling`, `sats-dev-init`
- **55 pstack/Poteto skills**, covering architecture, delegation, research, verification, reviews, writing, TypeScript, and development principles

That is **58 registered skill directories**. The Mac additionally installs the Say It skill, giving **59 skill links** there.

The skills are out-of-store symlinks into live checkouts:

- `~/co/skills`
- `~/co/poteto-mode-port`

Nix manages their placement; Git manages their content.

### Goose definitions

Ten definitions are installed as regular files because Goose rejects final-component symlinks:

- **Recipes:** `poteto-mode`, `dr-eggbot`
- **Agents:** `poteto-agent`, `comment-sicko`
- **GT specialists:** `gt-sleuth`, `gt-scribe`, `gt-architect`, `gt-proto`, `gt-planner`, `gt-builder`

The configuration also installs:

- `~/.config/goose/pstack-models.md`
- A platform-appropriate `~/.config/goose/AGENTS.md`

On Omarchy, checkout-backed skills and recipes are **opt-in** through `OMARCHY_SKILLS_ROOT`. Nothing clones the private source repositories automatically. Without that variable, these links and recipe copies are omitted.

The Omarchy branch also adds a safer recipe installer with staged installation, numbered backups, symlink preservation, and rollback after commit failures.

---

## 8. Nix and macOS system features

### Nix

- Nix daemon enabled.
- `nix-command` and flakes enabled.
- Devenv Cachix substituter and trusted key configured.
- `root` and `gotcha` are trusted users.
- Unfree packages enabled in Home Manager.
- NUR overlay available.
- Comma (`,`) integration through `nix-index-database`.
- Private Nix configuration included from `~/.config/nix/nix-private.conf`.

### macOS preferences and services

- Hidden files shown in Finder and Open/Save dialogs.
- Option-Control-F full-screen shortcuts for Finder, Firefox, and iTerm2.
- Voice Control preference enabled.
- Dictation language preferences pinned to **en_GB**.
- Globe key configured to start dictation.
- First-run Voice Control and dictation model downloads remain manual Apple UI steps.
- A user launch agent sets the file-descriptor limit to 65,536 when loaded.

---

## 9. Omarchy-specific operational features

The shared worktree adds:

- Standalone Home Manager without a global Home Manager installation.
- `nhswitch` commands:
  - `print-account`
  - `build`, the default
  - `switch`
- Rejection of root execution and unsafe accounts/homes.
- Account/UID verification using `id` and `getent passwd`.
- Optional-source completeness validation before evaluation.
- `-b backup` on switch for conflicting files.
- Home Manager generation-based recovery documentation.
- Explicit exclusion of:
  - `~/.config/hypr`
  - `~/.config/foot`
  - `~/.config/omarchy`
  - Omarchy themes and plugins
  - `~/.bashrc`
- No Homebrew, launchd, Mac application bundles, Buzz credential helper, or nix-darwin rebuild commands on Linux.

It also defines static, account-wrapper, recipe-installer, and Linux Home Manager evaluation checks. The branch documentation records successful Darwin-hosted checks, but explicitly states that **no Linux generation was built and no VM was activated or smoke-tested**.

---

## 10. Present in source but not enabled

These should not be counted as installed features:

- `nix-rosetta-builder` and the fallback Linux builder modules are commented out.
- McFly is disabled.
- Homebrew formula list is empty.
- `xcodes`, `maple-ai`, and `ollama` are commented out.
- The custom zc.buildout Tree-sitter Neovim plugin is commented out.
- Mononoki font installation remains a TODO.
- Transitive flake inputs in `flake.lock` are not automatically installed tools.
