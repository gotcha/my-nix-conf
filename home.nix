{
  inputs,
  config,
  pkgs,
  ...
}:
let
  maple = import ./home/maple.nix { inherit pkgs; };
  nhswitch = pkgs.writeShellApplication {
    name = "nhswitch";
    runtimeInputs = [ pkgs.nh ];
    text = ''
      nh darwin switch -H gotcha-M2;
      tmux set-environment -g PATH "$PATH";
    '';
  };
in
{
  imports = [
    (import ./home/common.nix { tmuxContinuumBootOptions = "iterm,fullscreen"; })
    ./skills.nix
    ./sayit.nix
    ./agentaps.nix
  ];

  home.username = "gotcha";
  home.homeDirectory = pkgs.lib.mkDefault "/Users/gotcha";
  home.sessionVariables.NH_DARWIN_FLAKE = "${config.home.homeDirectory}/.config/nix-darwin";

  home.packages = with pkgs; [
    colima
    podman
    (writeShellScriptBin "docker" ''
      ${podman}/bin/podman "$@"
    '')
    # Fast xip downloads for macOS development.
    aria2
    nhswitch
    brave
  ];

  agentSources = {
    root = "${config.home.homeDirectory}/co";
    agentRules = "${config.home.homeDirectory}/.config/nix-darwin/AGENTS.md";
  };

  # Port 8800 leaves 8080 available for local Zope work.
  launchd.enable = true;
  launchd.agents.maple-proxy = {
    enable = true;
    config = {
      Label = "ai.trymaple.proxy";
      ProgramArguments = [ "${maple.package}/bin/maple-proxy" ] ++ maple.arguments;
      EnvironmentVariables = maple.environment;
      RunAtLoad = true;
      KeepAlive = true;
      StandardOutPath = "/Users/gotcha/.local/state/maple-proxy.out.log";
      StandardErrorPath = "/Users/gotcha/.local/state/maple-proxy.err.log";
    };
  };

  programs.git.settings."credential \"https://redcat.communities.buzz.xyz\"" = {
    helper = "/Applications/Buzz.app/Contents/MacOS/git-credential-nostr";
    useHttpPath = true;
  };

  # Keep the Mac's jemalloc workaround out of the Linux configuration.
  programs.tmux.package = pkgs.tmux.overrideAttrs (oldAttrs: {
    buildInputs = builtins.filter (p: p.pname or "" != "jemalloc") oldAttrs.buildInputs;
    configureFlags = (oldAttrs.configureFlags or [ ]) ++ [ "--disable-jemalloc" ];
  });
}
