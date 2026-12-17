{
  description = "gotcha-M2 and portable Home Manager preferences";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nix-darwin.url = "github:LnL7/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";

    homebrew-bundle = {
      url = "github:homebrew/homebrew-bundle";
      flake = false;
    };

    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };

    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };

    homebrew-humanlayer = {
      url = "github:humanlayer/homebrew-humanlayer";
      flake = false;
    };

    homebrew-zmx = {
      url = "github:neurosnap/homebrew-tap";
      flake = false;
    };

    nur.url = "github:nix-community/NUR";
    nur.inputs.nixpkgs.follows = "nixpkgs";

    nix-rosetta-builder = {
      url = "github:cpick/nix-rosetta-builder";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    devenv = {
      url = "github:cachix/devenv/v2.4.0";
      inputs.nixpkgs.follows = "nixpkgs-devenv";
    };

    # Pinned to the rev that devenv v2.3.1's own flake.lock uses, so the build
    # matches devenv.cachix.org and substitutes instead of compiling.
    # Do NOT switch to /rolling: its newer darwin stdenv exports
    # NIX_ENFORCE_PURITY=1, and devenv-proxy's openssl-sys links impurely
    # (probes /opt/homebrew), so the build dies with "ld: library not found -lssl".
    # When bumping the devenv tag, take the rev from that tag's flake.lock.
    # curl -s https://raw.githubusercontent.com/cachix/devenv/v2.4.0/flake.lock | jq -r '.nodes.nixpkgs.locked.rev'
    nixpkgs-devenv.url = "github:cachix/devenv-nixpkgs/256551e45f6303e142ab4a98be1bf243feb77dc0";

    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";

    # The Mac-only local cask is read lazily by darwin/maple-cask.nix instead.
    # An absolute path must not be a flake input of the portable repository.
    llm-agents.url = "github:numtide/llm-agents.nix";
    llm-agents.inputs.bun2nix.url = "git+https://github.com/nix-community/bun2nix";
  };

  outputs =
    inputs@{
      self,
      nix-darwin,
      nixpkgs,
      home-manager,
      nix-homebrew,
      homebrew-core,
      homebrew-cask,
      homebrew-bundle,
      homebrew-humanlayer,
      homebrew-zmx,
      nur,
      nix-rosetta-builder,
      devenv,
      nixpkgs-devenv,
      nix-index-database,
      llm-agents,
    }:
    let
      darwinSystem = "aarch64-darwin";
      linuxSystem = "aarch64-linux";
      configuration = ./configuration.nix;
      lib = nixpkgs.lib;
      sourceRegistry = import ./agent-source-registry.nix;
      requiredSourcePaths =
        lib.concatLists (
          lib.mapAttrsToList (root: names: map (name: "${root}/${name}") names) sourceRegistry.skillRoots
        )
        ++ lib.attrValues sourceRegistry.checkoutLinks
        ++ sourceRegistry.recipeFiles;
      requiredSourceLines = lib.concatMapStringsSep "\n" (
        source: "    ${lib.escapeShellArg source}"
      ) requiredSourcePaths;
      linuxPkgs = import nixpkgs {
        system = linuxSystem;
        config.allowUnfree = true;
      };
      darwinTestPkgs = import nixpkgs { system = darwinSystem; };
      mkOmarchyHome = import ./home/standalone.nix {
        inherit inputs home-manager;
        pkgs = linuxPkgs;
        flakeRef = "${self}";
      };
      # This fixture is for checks, not an additional switchable login.
      omarchyFixture = mkOmarchyHome {
        username = "vmtest";
        homeDirectory = "/home/vmtest";
      };
    in
    {
      # Verify without activation; the owner alone runs the Darwin switch.
      darwinConfigurations."gotcha-M2" = nix-darwin.lib.darwinSystem {
        system = darwinSystem;
        specialArgs = { inherit inputs; };
        modules = [
          # An existing Linux builder is needed to initially bootstrap `nix-rosetta-builder`.
          # If one isn't already available: comment out the `nix-rosetta-builder` module below,
          # uncomment this `linux-builder` module, and run `darwin-rebuild switch`:
          # { nix.linux-builder.enable = true; }
          # Then: uncomment `nix-rosetta-builder`, remove `linux-builder`, and `darwin-rebuild switch`
          # a second time. Subsequently, `nix-rosetta-builder` can rebuild itself.
          # nix-rosetta-builder.darwinModules.default
          # {
          #   # see available options in module.nix's `options.nix-rosetta-builder`
          #   nix-rosetta-builder.enable = true;
          #   nix-rosetta-builder.onDemand = false;
          # }
          configuration
          home-manager.darwinModules.home-manager
          {
            home-manager.backupFileExtension = "backup";
            home-manager.useGlobalPkgs = false;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.users.gotcha =
              {
                config,
                pkgs,
                inputs,
                ...
              }:
              {
                nixpkgs.overlays = [
                  inputs.nur.overlays.default
                ];
                nixpkgs.config.allowUnfree = true;
                imports = [ ./home.nix ];
              };
          }
          { users.users.gotcha.home = "/Users/gotcha"; }
          nix-homebrew.darwinModules.nix-homebrew
          (
            { pkgs, ... }:
            {
              nix-homebrew = {
                # Install Homebrew under the default prefix
                enable = true;

                # Apple Silicon Only: Also install Homebrew under the default Intel prefix for Rosetta 2
                enableRosetta = true;

                # User owning the Homebrew prefix
                user = "gotcha";

                taps = {
                  "homebrew/homebrew-bundle" = homebrew-bundle;
                  "homebrew/homebrew-core" = homebrew-core;
                  "homebrew/homebrew-cask" = homebrew-cask;
                  "humanlayer/homebrew-humanlayer" = homebrew-humanlayer;
                  "neurosnap/hombrew-tap" = homebrew-zmx;
                  "local/homebrew-cask" = import ./darwin/maple-cask.nix { inherit pkgs; };
                };

                mutableTaps = false;
              };
            }
          )
          nix-index-database.darwinModules.nix-index
          { programs.nix-index-database.comma.enable = true; }
        ];
      };

      # The wrapper validates USER/HOME before this impure evaluation. Direct
      # flakes evaluation needs --impure and those variables explicitly bound.
      homeConfigurations.omarchy = mkOmarchyHome {
        username = builtins.getEnv "USER";
        homeDirectory = builtins.getEnv "HOME";
        skillSourceRoot =
          let
            root = builtins.getEnv "OMARCHY_SKILLS_ROOT";
          in
          if root == "" then null else root;
      };

      packages.${linuxSystem} = {
        home-manager = home-manager.packages.${linuxSystem}.default;
        nhswitch = linuxPkgs.writeShellApplication {
          name = "nhswitch";
          runtimeInputs = [
            linuxPkgs.coreutils
            linuxPkgs.glibc.bin
            home-manager.packages.${linuxSystem}.default
          ];
          text =
            builtins.replaceStrings
              [ "@HOME_MANAGER@" "@OMARCHY_FLAKE@" "@REQUIRED_SOURCES@" ]
              [
                "${home-manager.packages.${linuxSystem}.default}/bin/home-manager"
                "${self}"
                requiredSourceLines
              ]
              (builtins.readFile ./scripts/omarchy-home-switch.sh);
        };
      };

      checks = {
        ${linuxSystem}.omarchy-home = omarchyFixture.activationPackage;
        ${darwinSystem} = {
          omarchy-static = import ./tests/static.nix {
            inherit mkOmarchyHome;
            pkgs = darwinTestPkgs;
          };
          omarchy-account-tests =
            darwinTestPkgs.runCommandLocal "omarchy-account-tests"
              {
                nativeBuildInputs = with darwinTestPkgs; [
                  bash
                  coreutils
                  diffutils
                  shellcheck
                ];
              }
              ''
                wrapper="$TMPDIR/omarchy-home-switch"
                tests="$TMPDIR/test-account-wrapper"
                substitute ${self}/scripts/omarchy-home-switch.sh "$wrapper" \
                  --replace-fail '@REQUIRED_SOURCES@' ${lib.escapeShellArg requiredSourceLines}
                substitute ${self}/scripts/test-account-wrapper.sh "$tests" \
                  --replace-fail '@REQUIRED_SOURCES@' ${lib.escapeShellArg requiredSourceLines}
                shellcheck "$wrapper" "$tests"
                OMARCHY_WRAPPER_UNDER_TEST="$wrapper" bash "$tests"
                printf 'Account-wrapper tests executed successfully during the derivation build.\n' > "$out"
              '';
          omarchy-recipe-tests =
            darwinTestPkgs.runCommandLocal "omarchy-recipe-tests"
              {
                nativeBuildInputs = with darwinTestPkgs; [
                  bash
                  coreutils
                  diffutils
                  shellcheck
                ];
              }
              ''
                shellcheck ${self}/scripts/install-goose-recipes.sh ${self}/scripts/test-recipe-installer.sh
                OMARCHY_RECIPE_INSTALLER=${self}/scripts/install-goose-recipes.sh \
                  bash ${self}/scripts/test-recipe-installer.sh
                printf 'Recipe-installer tests executed successfully during the derivation build.\n' > "$out"
              '';
        };
      };

      # Evaluation data, not a switchable test home. Tests use this fixed
      # identity to inspect generated module values and service definitions.
      legacyPackages.${linuxSystem}.omarchy-test.config = omarchyFixture.config;

      # Expose the Mac package set, including overlays, for convenience.
      darwinPackages = self.darwinConfigurations."gotcha-M2".pkgs;
    };
}
