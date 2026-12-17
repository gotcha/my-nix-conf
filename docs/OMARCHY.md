# Apply the shared preferences in the Omarchy VM

This guide adds standalone Home Manager to the existing Arch Linux installation in the official Try Omarchy VM. It does not install NixOS or replace Omarchy. Home Manager manages your terminal programs and their user configuration.

Read [the security boundaries](SECURITY.md) before applying the configuration.

## Prepare the VM

1. Start the VM with its normal graphical environment and a snapshot you can restore.
2. Use the non-root login created by the Omarchy installer. The installer reserves the name `omarchy`; do not substitute that name for your login.
3. Install the Nix package manager by following [the Nix installation instructions](https://nix.dev/install-nix). Review any installer before running it. Supply your administrator password only to the installer you chose.
4. Enable `nix-command` and `flakes` according to that Nix installation's documentation. This bootstrap step is host administration, not part of Home Manager.
5. Confirm that Nix works as your normal login and reports ARM64 Linux.

	```sh
	nix --version
	nix eval --impure --expr 'builtins.currentSystem'
	id -un
	printf '%s\n' "$HOME"
	```

	The platform command must print `"aarch64-linux"`. This configuration does not provide an `x86_64-linux` Home Manager output.

Nix installation, OS accounts, disks, the bootloader, and host services remain owner actions. This repository does not automate them.

## Clone a reviewed revision

After the owner publishes a revision containing this configuration, clone the repository and select that revision. For example, use the `omarchy-shared` branch while it is the reviewed branch.

```sh
git clone https://github.com/gotcha/my-nix-conf.git
cd my-nix-conf
git switch omarchy-shared
git status --short
```

Review the files before running them. A clean clone has no output from `git status --short`. If you add configuration files locally, stage them before evaluation because flakes use Git-tracked and staged files. Never add credentials to the repository.

The pinned `flake.lock` selects Home Manager and the package sources. `nix run .#nhswitch` therefore does not require a separate global Home Manager installation. No checkout of NixOS, Nixarchy, or the Mac's local Homebrew tap is needed.

## Inspect the account binding and build

1. Check the account that the wrapper derives from `id` and `getent passwd`.

	```sh
	nix run .#nhswitch -- print-account
	```

	The command rejects root, unsafe account names, inconsistent UIDs, malformed passwd records, `/root`, `/`, and homes not owned by the effective user. It does not invoke Home Manager.

2. Read the planned modules, then build without applying them.

	```sh
	nix run .#nhswitch -- build
	```

	The default command is also `build`. The wrapper supplies `--impure` only to bind the validated `USER`, `HOME`, and optional source root. The result is a user-environment build, not a NixOS build or a system activation.

3. Inspect the files that Home Manager proposes to manage.

	```sh
	find -H result/home-files \( -type f -o -type l \) -printf '%P\n' | sort
	```

	The configuration does not own `~/.bashrc`, `~/.config/hypr`, `~/.config/foot`, `~/.config/omarchy`, themes, or Omarchy plugins. Stop if any planned target conflicts with those exclusions. Read [the test guide](TESTING.md) for the evaluated checks and untested behavior.

## Back up existing files before the first switch

Home Manager moves conflicting files aside with a `.backup` suffix. Keep a separate backup before the first switch because a Home Manager generation does not restore files that existed before Home Manager.

After the build, create a backup outside the repository. These commands copy only existing files that appear in the planned target list.

```sh
backup_dir="$HOME/omarchy-home-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -m 700 -p "$backup_dir/files"
find -H result/home-files \( -type f -o -type l \) -printf '%P\n' | sort > "$backup_dir/managed-targets.txt"
if [ -n "${OMARCHY_SKILLS_ROOT:-}" ]; then
  for recipe in \
    poteto-mode.yaml dr-eggbot.yaml poteto-agent.yaml comment-sicko.yaml \
    gt-sleuth.yaml gt-scribe.yaml gt-architect.yaml gt-proto.yaml \
    gt-planner.yaml gt-builder.yaml
  do
    printf '.config/goose/recipes/%s\n' "$recipe" >> "$backup_dir/managed-targets.txt"
  done
  sort -u -o "$backup_dir/managed-targets.txt" "$backup_dir/managed-targets.txt"
fi
(
  cd "$HOME"
  while IFS= read -r target; do
    if [ -e "$target" ] || [ -L "$target" ]; then
      cp -a --parents -- "$target" "$backup_dir/files/"
    fi
  done < "$backup_dir/managed-targets.txt"
)
```

The explicit list includes activation-installed Goose recipes when optional sources are enabled. Those files do not appear under `result/home-files`. During a switch, the recipe installer also preserves each collision as `.backup`, `.backup.1`, and so on, then replaces the destination entry without following a pre-existing symlink.

Record any existing Home Manager generations.

```sh
nix run .#home-manager -- generations
```

Retain the backup and the generation list outside the repository. The backup can contain private files from your home directory, so do not publish it.

Check for an existing Maple service or another user process on port 8800 before applying this configuration.

```sh
systemctl --user status maple-proxy --no-pager
ss -ltn
```

Resolve a pre-existing user service or port conflict yourself. The configuration does not adopt an existing service or change an OS service.

## Apply the user configuration

Run `switch` only after reviewing the build, targets, and backup.

```sh
nix run .#nhswitch -- switch
```

Do not use `sudo`. The command passes `--impure -b backup` to the pinned Home Manager executable. It changes your user environment and user service, not the Arch system.

Home Manager writes zsh configuration but does not change your login shell. Keep the current login shell until you test zsh from the resulting profile.

```sh
"$HOME/.nix-profile/bin/zsh"
```

If you want zsh as your login shell, use the terminal's command setting or Omarchy's supported account procedure. Account changes and `/etc/shells` are outside this configuration.

Authenticate Maple separately if you use it. No Maple credential or attestation secret is included in this repository. Follow [the VM smoke checks](TESTING.md#check-the-applied-configuration-in-the-vm) to inspect the actual result.

## Restore a previous user environment

For an existing Home Manager generation, select a generation from `nix run .#home-manager -- generations` and run its `activate` script as the normal VM user. Replace the placeholder with the exact generation path from that list.

```sh
/nix/store/<generation>-home-manager-generation/activate
```

This restores Home Manager's user files, packages, and user-service declarations. It does not roll back Arch, the VM, the Omarchy installer, or OS accounts.

When reverting the first switch, remove the Home Manager generation and restore only the required pre-existing files from the retained backup. Do not overwrite an unrelated pre-Home-Manager setup with a current generation. A VM snapshot is the separate recovery mechanism for changes outside Home Manager.
