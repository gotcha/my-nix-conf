{
  pkgs,
  lib,
  flakeRef,
  ...
}:
let
  maple = import ./maple.nix { inherit pkgs; };
  nhswitch = pkgs.writeShellApplication {
    name = "nhswitch";
    runtimeInputs = [ pkgs.nix ];
    text = ''
      exec nix run "${flakeRef}#nhswitch" -- "$@"
    '';
  };
in
{
  imports = [
    (import ./common.nix { })
    ../skills.nix
  ];

  home.packages = [ nhswitch ];

  agentSources.agentRules = "${../AGENTS-OMARCHY.md}";

  # A loopback-only, unprivileged user service. No credentials are provisioned.
  systemd.user = {
    startServices = true;
    services.maple-proxy = {
      Unit.Description = "Local proxy into Maple's attested TEE";
      Service = {
        ExecStart = "${maple.package}/bin/maple-proxy ${lib.escapeShellArgs maple.arguments}";
        Environment = lib.mapAttrsToList (name: value: "${name}=${value}") maple.environment;
        Restart = "always";
        RestartSec = "5s";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
