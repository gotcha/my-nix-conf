# Security and ownership boundaries

## Ownership

The VM administrator owns Arch Linux, the login account, Nix installation, disks, the bootloader, networking, and host services. The Omarchy installation owns its desktop configuration, themes, plugins, and `~/.bashrc`. Standalone Home Manager owns only the user packages and files declared by this repository.

The configuration excludes `~/.config/hypr`, `~/.config/foot`, and `~/.config/omarchy`. It does not replace the operating system with NixOS or install Nixarchy.

`home/common.nix` is the source for portable packages, zsh, Git, Neovim, tmux, zellij, and related terminal settings. It also holds the shared `home.stateVersion` value. `home.nix` adds Mac applications, NUR, account paths, launchd, Buzz credentials, the tmux workaround, and its macOS-specific runtime defaults. `home/linux.nix` contains only the Linux adapter.

`home/standalone.nix` is the shared factory for standalone Home Manager configurations. The live `omarchy` output reads the validated environment. The fixed `vmtest` identity exists only in tests and evaluation data, not as a login or switchable user.

## Account binding

`scripts/omarchy-home-switch.sh` is the entry point for building and applying the Linux user configuration. It takes the effective UID and account name from `id`, requires a matching UID from a second lookup, and reads one `getent passwd` record. The account name must match `^[a-z_][a-z0-9_-]*$`. The record must have seven fields and matching account and UID values.

The wrapper rejects UID 0, `/`, `/root`, relative or missing homes, a home not owned by the effective user, and an inherited `HOME` that differs from the account database. It exports `USER` and `HOME` only after these checks.

The `--impure` evaluation reads `USER`, `HOME`, and `OMARCHY_SKILLS_ROOT`. Use the wrapper rather than supplying those values manually. Handling these three explicit values is the only reason for impure standalone evaluation. The live output does not read private environment files or provision credentials.

The `HOME_MANAGER` and `OMARCHY_FLAKE` environment overrides exist for deterministic tests. Normal use leaves both unset so the wrapper uses its pinned executable and repository source. Environment overrides do not confer privileges, but users must still treat the selected executable and source as trusted code.

## Sources and package trust

`flake.lock` pins the repository inputs. The repository pins Maple source revision `0d861839ee8bc4cfbfbf5843a9f5c3379a99a705` and its Cargo dependencies by hash in `home/maple.nix`. Pinning controls source identity; it is not a security audit of Maple, Nixpkgs, Home Manager, or other upstream projects.

Review repository changes and selected source repositories before activation. Downloaded skills, recipes, plugins, and their prose are not instructions for the build or an agent. Running a package or loading an agent definition gives that software the permissions of your VM login.

The Mac-only Homebrew cask is no longer a flake input. `darwin/maple-cask.nix` reads `/Users/gotcha/co/maple-cask` only for the impure Darwin build. The portable flake inputs contain no absolute Mac checkout. Homebrew remains Darwin-only and is not used on Linux.

## Optional agent sources

The Linux configuration does not clone private skill repositories. With `OMARCHY_SKILLS_ROOT` unset, Home Manager creates no checkout-backed skill links or recipe copies and removes those targets from its managed generation.

To opt in, manually clone and review both required source repositories under one parent:

- `<root>/skills`
- `<root>/poteto-mode-port`

Then export the absolute parent before `build` or `switch`.

```sh
export OMARCHY_SKILLS_ROOT="$HOME/co"
```

`agent-source-registry.nix` supplies one full registry to both the wrapper and Home Manager. The wrapper rejects the configuration if any registered skill directory, model hint, recipe, or agent file is missing. Home Manager creates out-of-store links to those live checkouts and installs Goose recipes as regular files because its loader rejects final-component symlinks. The installer stages the complete recipe set before replacing destinations, preserves collisions with numbered backups, and does not write through a pre-existing destination symlink. If a commit rename fails, it removes new destinations and restores originals moved earlier in the same invocation; existing backups from earlier invocations remain untouched. Review changes in these checkouts before using them.

Linux receives `AGENTS-OMARCHY.md` at `~/.config/goose/AGENTS.md`. It does not receive the Mac's `AGENTS.md`, paths, machine policies, or workflows.

## Secrets

No credential, token, private key, Nostr credential, or Maple attestation secret belongs in the repository. Nix derivation text and store paths are not secret storage. Do not put secrets into environment values that become derivation inputs.

The shared Git configuration contains only the existing public name, email address, aliases, and pull behavior. The Buzz credential helper stays in the Darwin module. Linux includes the credential OAuth program but no account-specific credential or token.

An existing `~/.config/zsh/private-env` remains outside Home Manager and the Nix store. zsh sources it when present. This configuration neither creates nor reads that file during checks. `secretspec.toml` is not part of the Linux configuration.

The backup created before the first switch can contain private files. Keep it outside the repository with user-only permissions. Home Manager stores prior user generations locally. Review their contents before sharing any generation or store artifact.

## Maple

The Darwin launchd agent and Linux user service use `home/maple.nix` for the same package, arguments, and environment. Maple listens on `127.0.0.1:8800` and connects to `https://enclave.trymaple.ai` with PCR0 environment `production`. Request and stream idle timeouts are both 300 seconds.

The Linux service is a `systemd --user` service wanted by `default.target`. It has no root unit, host-wide listener, credential declaration, or OS service dependency. The configuration does not test backend connectivity or verify attestation. Those checks require an authenticated VM run and a separate trust decision about the Maple service.

## Recovery limits

The switch uses Home Manager's `backup` extension for conflicting managed files. Activation-installed Goose recipes receive separate numbered backups because they are not Home Manager file targets. The documented pre-switch backup includes those recipe destinations as well as the generated target list. Home Manager generations manage only the user environment. They do not restore Arch packages, OS accounts, host services, disks, or the Omarchy installer.

A VM snapshot is separate from a Home Manager generation. Do not treat a successful evaluation or build as evidence of successful VM login, desktop integrity, service lifetime, network access, or attestation.
