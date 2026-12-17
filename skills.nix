# ~/.agents/skills managed as out-of-store symlinks into live checkouts.
# nix guarantees placement; git guarantees content.
#
# agentSources.root is the reviewed parent of these two checkouts:
#   skills                  — authored + vendored single skills.
#   poteto-mode-port       — the pstack port.
#
# A null root disables every checkout-backed link and recipe copy. Sources are
# deliberately not cloned as a side effect of a Home Manager switch.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  sources = config.agentSources;
  registry = import ./agent-source-registry.nix;
  skillRoots = lib.optionalAttrs (sources.root != null) (
    lib.mapAttrs' (root: names: lib.nameValuePair "${sources.root}/${root}" names) registry.skillRoots
  );
  link = root: name: {
    name = ".agents/skills/${name}";
    value.source = config.lib.file.mkOutOfStoreSymlink "${root}/${name}";
  };
  checkoutLinks = lib.optionalAttrs (sources.root != null) (
    builtins.mapAttrs (_: source: "${sources.root}/${source}") registry.checkoutLinks
  );
  rulesLink = lib.optionalAttrs (sources.agentRules != null) {
    ".config/goose/AGENTS.md" = sources.agentRules;
  };
  recipeInstaller = pkgs.writeShellApplication {
    name = "install-goose-recipes";
    runtimeInputs = [ pkgs.coreutils ];
    text = builtins.readFile ./scripts/install-goose-recipes.sh;
  };
in
{
  options.agentSources = {
    root = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Absolute parent of reviewed skills and poteto-mode-port checkouts.";
    };
    agentRules = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Absolute path of host-appropriate agent rules.";
    };
  };

  config = {
    home.file =
      builtins.listToAttrs (
        builtins.concatLists (lib.mapAttrsToList (root: builtins.map (link root)) skillRoots)
      )
      // builtins.mapAttrs (_: src: {
        source = config.lib.file.mkOutOfStoreSymlink src;
      }) (checkoutLinks // rulesLink);

    # Goose's recipe loader opens the final path component with O_NOFOLLOW,
    # so these definitions must be regular files. The installer preserves an
    # existing destination before replacing it, never writes through a
    # destination symlink, stages the complete set before changing files, and
    # restores the current invocation's original state after a commit error.
    home.activation.pstackRecipes = lib.mkIf (sources.root != null) (
      lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        run ${recipeInstaller}/bin/install-goose-recipes \
          ${lib.escapeShellArg sources.root} \
          "$HOME/.config/goose/recipes" \
          ${lib.escapeShellArgs registry.recipeFiles}
      ''
    );
  };
}
