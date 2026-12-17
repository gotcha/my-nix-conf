# These tests inspect the real Home Manager module values. They do not build a
# Linux user environment, contact Maple, or activate anything.
{ mkOmarchyHome, pkgs }:
let
  lib = pkgs.lib;
  account = {
    username = "vmtest";
    homeDirectory = "/home/vmtest";
  };
  fixture = mkOmarchyHome account;
  cfg = fixture.config;
  sourced = mkOmarchyHome (account // { skillSourceRoot = "/opt/omarchy-sources"; });
  sourceCfg = sourced.config;
  homeFile =
    target:
    let
      files = builtins.filter (file: file.target == lib.removePrefix "/" target) (
        builtins.attrValues cfg.home.file
      );
    in
    if builtins.length files == 1 then
      builtins.head files
    else
      throw "omarchy-static: expected one generated file for ${target}";
  contains = value: text: lib.hasInfix value (toString text);
  outOfStoreLink = file: destination: file.source.buildCommand == "ln -s ${destination} $out";
  rejects = args: !(builtins.tryEval (mkOmarchyHome (account // args))).success;
  packageNames = map lib.getName cfg.home.packages;
  relativeTargets = map (name: lib.removePrefix "${account.homeDirectory}/" name) (
    builtins.attrNames cfg.home.file
  );
  ownedDesktopPrefixes = [
    ".config/hypr"
    ".config/foot"
    ".config/omarchy"
  ];
  desktopCollisions = lib.filter (
    target:
    target == ".bashrc"
    || lib.any (prefix: target == prefix || lib.hasPrefix "${prefix}/" target) ownedDesktopPrefixes
  ) relativeTargets;
  skillLinks = c: lib.filter (lib.hasPrefix ".agents/skills/") (builtins.attrNames c.home.file);
  sourceRegistry = import ../agent-source-registry.nix;
  expectedSkillLinks = lib.sort builtins.lessThan (
    lib.concatLists (
      lib.mapAttrsToList (_: names: map (name: ".agents/skills/${name}") names) sourceRegistry.skillRoots
    )
  );
  check = description: condition: if condition then true else throw "omarchy-static: ${description}";
  checks = map (test: check test.description test.condition) [
    {
      description = "the fixture uses its explicit non-root identity";
      condition = cfg.home.username == "vmtest" && cfg.home.homeDirectory == "/home/vmtest";
    }
    {
      description = "shared state-version ownership is consistent";
      condition = cfg.home.stateVersion == "23.05";
    }
    {
      description = "factory rejects an empty name";
      condition = rejects { username = ""; };
    }
    {
      description = "factory rejects root";
      condition = rejects {
        username = "root";
        homeDirectory = "/home/root";
      };
    }
    {
      description = "factory rejects malformed names";
      condition = rejects { username = "MixedCase"; } && rejects { username = "1invalid"; };
    }
    {
      description = "factory rejects unsafe or relative homes";
      condition =
        rejects { homeDirectory = "/"; }
        && rejects { homeDirectory = "/root"; }
        && rejects { homeDirectory = "home/vmtest"; };
    }
    {
      description = "optional source roots must be absolute";
      condition = rejects { skillSourceRoot = "relative"; };
    }
    {
      description = "no Mac-only packages enter the Linux user environment";
      condition =
        lib.intersectLists packageNames [
          "sayit"
          "brave"
          "colima"
          "podman"
          "docker"
          "aria2"
        ] == [ ]
        && !(cfg.launchd.enable or false)
        && (cfg.launchd.agents or { }) == { };
    }
    {
      description = "Omarchy retains ownership of desktop files and .bashrc";
      condition = desktopCollisions == [ ];
    }
    {
      description = "shared Git identity and settings are generated";
      condition =
        let
          git = (homeFile "/.config/git/config").text;
        in
        contains "Godefroid Chapelle" git
        && contains "gotcha@bubblenet.be" git
        && contains "co = \"checkout\"" git
        && contains "rebase = true" git;
    }
    {
      description = "Mac Buzz credentials stay on the Mac";
      condition =
        !(builtins.hasAttr ''credential "https://redcat.communities.buzz.xyz"'' cfg.programs.git.settings);
    }
    {
      description = "zsh keeps private environment loading and guards devenv";
      condition =
        let
          zshrc = (homeFile "/.config/zsh/.zshrc").text;
        in
        contains "~/.config/zsh/private-env" zshrc && contains "if command -v devenv >/dev/null 2>&1" zshrc;
    }
    {
      description = "Neovim loads the shared configuration through its generated initialization file";
      condition =
        contains "set autochdir" cfg.programs.neovim.extraConfig
        && contains "vim.cmd.source" (homeFile "/.config/nvim/init.lua").text;
    }
    {
      description = "the user-installed nhswitch uses the pinned repository wrapper";
      condition =
        let
          wrappers = builtins.filter (package: (package.name or "") == "nhswitch") cfg.home.packages;
          text = if builtins.length wrappers == 1 then (builtins.head wrappers).text else "";
        in
        builtins.match ".*exec nix run \"/nix/store/[^/]+-source#nhswitch\" -- \"\\$@\".*" text != null;
    }
    {
      description = "tmux keeps shared settings but not macOS boot options";
      condition =
        let
          tmux = (homeFile "/.config/tmux/tmux.conf").text;
        in
        contains "@continuum-restore 'on'" tmux
        && contains "@resurrect-processes 'vim nvim'" tmux
        && !(contains "@continuum-boot" tmux);
    }
    {
      description = "the Maple user service is loopback-only with shared argv";
      condition =
        let
          service = cfg.systemd.user.services.maple-proxy;
          command = lib.concatStringsSep " " service.Service.ExecStart;
        in
        service.Install.WantedBy == [ "default.target" ]
        && service.Service.Restart == "always"
        &&
          service.Service.Environment == [
            "MAPLE_REQUEST_TIMEOUT_SECS=300"
            "MAPLE_STREAM_IDLE_TIMEOUT_SECS=300"
          ]
        && contains "/bin/maple-proxy" command
        && contains "--host 127.0.0.1" command
        && contains "--port 8800" command
        && contains "--backend-url https://enclave.trymaple.ai" command
        && contains "--pcr0-environment production" command;
    }
    {
      description = "systemd generates a user unit and wants link without system units";
      condition =
        builtins.elem ".config/systemd/user/maple-proxy.service" relativeTargets
        && builtins.elem ".config/systemd/user/default.target.wants/maple-proxy.service" relativeTargets
        && lib.all (target: !lib.hasPrefix "/etc/systemd/" target) relativeTargets;
    }
    {
      description = "missing source checkouts create no skill links or recipe copies";
      condition =
        skillLinks cfg == [ ]
        && !(cfg.home.file ? ".config/goose/pstack-models.md")
        && (cfg.home.activation.pstackRecipes.data or "") == "";
    }
    {
      description = "opt-in sources bind the real registry and copied recipes";
      condition =
        skillLinks sourceCfg == expectedSkillLinks
        &&
          outOfStoreLink sourceCfg.home.file.".agents/skills/architect"
            "/opt/omarchy-sources/poteto-mode-port/skills/architect"
        && lib.elem ".config/goose/pstack-models.md" (builtins.attrNames sourceCfg.home.file)
        &&
          outOfStoreLink sourceCfg.home.file.".config/goose/pstack-models.md"
            "/opt/omarchy-sources/poteto-mode-port/hints/pstack-models.md"
        && contains "/bin/install-goose-recipes" sourceCfg.home.activation.pstackRecipes.data
        && contains "/opt/omarchy-sources" sourceCfg.home.activation.pstackRecipes.data
        && contains "poteto-mode-port/recipes/poteto-mode.yaml" sourceCfg.home.activation.pstackRecipes.data
        && !(contains "run cp -f" sourceCfg.home.activation.pstackRecipes.data);
    }
    {
      description = "Linux has its own agent rules, not the Mac machine rules";
      condition =
        contains "AGENTS-OMARCHY.md" cfg.agentSources.agentRules
        && sourceCfg.agentSources.root == "/opt/omarchy-sources";
    }
  ];
  mapleService = cfg.systemd.user.services.maple-proxy;
  mapleCommand = lib.concatStringsSep " " mapleService.Service.ExecStart;
  mapleCommandMatch = builtins.match "/nix/store/[^/]+(/bin/maple-proxy .*)" mapleCommand;
  report = {
    identity = account;
    managedFileCount = builtins.length relativeTargets;
    skillLinkCountWithoutSources = lib.length (skillLinks cfg);
    skillLinkCountWithSources = lib.length (skillLinks sourceCfg);
    assertionCount = lib.length checks;
    mapleUnit = {
      Unit.Description = mapleService.Unit.Description;
      Install = mapleService.Install;
      Service = mapleService.Service // {
        ExecStart = [
          "<maple-package>${
            if mapleCommandMatch == null then throw "invalid Maple command" else builtins.head mapleCommandMatch
          }"
        ];
      };
    };
  };
in
pkgs.writeText "omarchy-static-test-report.json" (builtins.deepSeq checks (builtins.toJSON report))
