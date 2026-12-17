# Verification

## Verified on the Mac before the refactor

The baseline was the working `gotcha-M2` configuration at commit `fc920f3`. Its Home Manager evaluation recorded 44 package entries and 80 managed files. The original `home.nix` mixed host and portable settings in one 418-line file.

The non-activated baseline system output was:

```text
/nix/store/0kp2v5i8wncgs3bmd6g58sd22i9jcp2n-darwin-system-27.05.1722c66
```

The baseline stored Maple launchd arguments, environment, log paths, Git settings, skill destinations, recipe copy targets, generated shell files, and the local Homebrew cask source.

## Repeatable repository checks

Run the following commands from a reviewed checkout on this Mac. Stage new files before flake evaluation. None of these commands activates a configuration.

```sh
nixfmt flake.nix home.nix home/common.nix home/linux.nix home/maple.nix home/standalone.nix skills.nix agent-source-registry.nix darwin/maple-cask.nix tests/static.nix
bash -n scripts/omarchy-home-switch.sh scripts/test-account-wrapper.sh scripts/install-goose-recipes.sh scripts/test-recipe-installer.sh
nix build --no-link .#checks.aarch64-darwin.omarchy-account-tests
nix build --no-link .#checks.aarch64-darwin.omarchy-recipe-tests
nix build --no-link .#checks.aarch64-darwin.omarchy-static
nix eval --raw .#checks.aarch64-linux.omarchy-home.drvPath
darwin-rebuild build --impure --flake .#gotcha-M2
git diff --check
```

`nixfmt` rewrites the listed Nix files. Use `nixfmt --check` to inspect formatting without changing files.

The account check generates the wrapper and test suite from `agent-source-registry.nix`, then executes ShellCheck and `scripts/test-account-wrapper.sh` inside a Darwin derivation. Mock `id`, `getent`, and `home-manager` commands exercise the wrapper without switching a user environment. The tests check account derivation, valid build and switch forwarding, root rejection, malformed identities and passwd records, home ownership, and every registered optional source. Removing each source must reject the wrapper without invoking the Home Manager mock.

The recipe check executes ShellCheck and the installer behavior suite inside a Darwin derivation. It proves that a destination symlink is preserved as a backup rather than followed, its external target remains unchanged, existing regular files receive non-clobbering backups, and a missing source leaves every destination untouched. With two pre-existing recipes and numbered backups, it also injects a failure at every one of the four commit-phase `mv` invocations and compares the complete destination tree with its pre-installation snapshot. A no-fault control verifies that both recipes install and receive the expected new backups. It tests the user-level installer directly; it does not run a Home Manager activation.

The static check reads the real evaluated Linux module values. It builds only a Darwin-hosted text report. The report proves that its assertions evaluated; it does not compile the Linux packages. Coverage includes:

- A fixed `vmtest` identity and rejection of unsafe factory arguments.
- Generated Git, zsh, Neovim, and tmux values.
- Exclusion of Mac applications and Omarchy-owned desktop files.
- Maple user-service arguments, environment, restart policy, and target links.
- The user-installed wrapper's reference to the pinned repository command.
- No checkout-backed links or recipe copies without a source root.
- Registry links and recipe copies with an optional source root.
- Linux agent rules instead of the Mac machine rules.

Inspect the report with its evaluated output path. `jq` is an optional display tool.

```sh
nix build --print-out-paths --no-link .#checks.aarch64-darwin.omarchy-static
jq . "$(nix eval --raw .#checks.aarch64-darwin.omarchy-static.outPath)"
```

The pure fixture is available as `legacyPackages.aarch64-linux.omarchy-test.config`. Its `checks.aarch64-linux.omarchy-home.drvPath` evaluation shows the pinned Home Manager generation derivation. The fixture does not expose a switchable test login. A `.drvPath` evaluation is not a Linux build.

Inspect a live output's account binding without building it. Direct evaluation uses your current environment and is not a substitute for the account-validating wrapper.

```sh
nix eval --impure --json .#homeConfigurations.omarchy.config.home.username
nix eval --impure --json .#homeConfigurations.omarchy.config.home.homeDirectory
```

## Verified after the refactor

The Mac's package-name multiset, managed target set, Git settings, launchd Maple configuration, skill destinations, and recipe targets match the baseline. The zsh devenv invocation now runs only when `devenv` exists. Shared tmux text has additional whitespace around unchanged settings; the Mac still uses `iterm,fullscreen` continuum boot options. Recipe activation now preserves collisions and avoids destination-symlink writes instead of directly overwriting files. Package declaration order and dependent store paths can change without changing the package set.

The local cask source resolved to the same store source as the baseline. The built cask and the final generated `taps-env/local/homebrew-cask` contents both matched that source. Only the 14 lock-file lines for the removed absolute cask input changed; no other input was updated.

The final non-activated Mac system build succeeded at:

```text
/nix/store/xfjmjghpgvmmwp4wzhxxfdl5f6dsqj30-darwin-system-27.05.1722c66
```

A post-rollback pure x86_64-linux fixture evaluation also succeeded before the ARM64 target change and produced a Home Manager generation `.drv` path. This records historical evaluation only; it does not establish a Linux build.

All three Darwin checks built successfully: 20 evaluated static assertions, the complete mocked account suite, and the recipe-installer behavior suite. The symlink regression failed against the prior `cp -f` behavior because it changed the external target, then passed against the safe installer. Commit-failure probes at invocations 2, 3, and 4 failed against the pre-rollback installer; after the fix, all four probes restored the complete initial destination and backup state, and the no-fault control passed. The first-commit failure was already non-mutating because no earlier rename had occurred.

The generated Linux wrapper contains the pinned Home Manager executable, repository source, and complete optional-source registry. Its switch mode forwards `--flake <source>#omarchy --impure -b backup`. The user-installed `nhswitch` points to that repository's `nhswitch` package. Mock execution, not a real Linux activation, verified the argument forwarding. Recipe activation and its backups were not run on the live Mac or in a VM.

## ARM64 target verification

Before the target change, evaluating `checks.aarch64-linux.omarchy-home.drvPath` failed because that system output did not exist. After the change, the complete ARM64 Home Manager fixture and the `packages.aarch64-linux.home-manager` and `packages.aarch64-linux.nhswitch` derivations evaluated successfully. The live `homeConfigurations.omarchy` output also evaluated with a fixed test identity and without optional sources. The generated wrapper declares `system = "aarch64-linux"`, and its Maple service references the ARM64 Maple package with the unchanged security arguments.

All three Darwin checks were executed again. The non-activating Darwin build succeeded and produced the same system output as above. These checks do not build or execute ARM64 Linux programs.

## Not verified here

No Linux package or Home Manager generation was built. Nix reported no configured remote builder. Pure evaluation and Darwin-hosted module inspection do not establish aarch64-linux compilation or binary compatibility.

No VM was accessed or activated. The following behavior still requires VM checks:

- The actual login's Home Manager build and switch.
- zsh startup and Git, Neovim, tmux, and zellij behavior.
- systemd user unit startup, restart, and persistence across logins.
- Loopback listeners, Maple authentication, backend networking, and attestation.
- Omarchy desktop integrity, foot, Hyprland, themes, plugins, and hardware behavior.

No Mac system switch, live-service restart, account change, secret synchronization, or desktop test occurred. Home Manager backup and rollback behavior in the VM has not been exercised.

## Check the applied configuration in the VM

Run these checks as the actual non-root VM login after following [the application guide](OMARCHY.md). They are instructions for the owner, not tests already run on the Mac.

1. Inspect the managed generation and check that `git`, `nvim`, `tmux`, `zellij`, and `zsh` resolve to the Home Manager profile.

	```sh
	nix run .#home-manager -- generations
	type -a git nvim tmux zellij zsh
	```

2. Start zsh from the profile and inspect the interactive configuration.

	```sh
	"$HOME/.nix-profile/bin/zsh" -lic 'printf "editor=%s\n" "$EDITOR"; git config --global --get pull.rebase; command -v devenv || true'
	```

	The command should print `editor=nvim`, `true`, and either the existing `devenv` path or no path. It must not install devenv or invoke an unavailable command.

3. Open Neovim and tmux. Check that Neovim loads its plugins and that tmux uses `Ctrl-a` as its prefix. Check zellij separately. Home Manager does not enable macOS continuum boot options on Linux.

4. Inspect the user unit and listeners. `status` can return a nonzero status if the service is not running; read the output instead of treating the command as a successful service check.

	```sh
	systemctl --user status maple-proxy --no-pager
	systemctl --user cat maple-proxy
	ss -ltn
	```

	Confirm that the unit uses the intended pinned package and that its listener is on `127.0.0.1:8800`, not `0.0.0.0` or an external interface.

5. If you choose to test Maple, authenticate using Maple's documented user procedure. Inspect its logs and verify backend connectivity and attestation with Maple's own tools. Do not infer attestation from a listening socket.

	```sh
	journalctl --user -u maple-proxy -b --no-pager
	```

6. Inspect the Omarchy-owned paths and `.bashrc`. Return to the desktop and test its terminal, themes, and session behavior. Any unexpected Home Manager target is a defect in this configuration.

7. If you opted into agent sources, inspect the link and recipe destinations. Resolve both source checkouts before use. Without the opt-in, checkout-backed skill links and copied pstack recipes should be absent from the managed generation.

Record any failed smoke check against the exact VM revision and login. Do not claim runtime verification from repository checks alone.
