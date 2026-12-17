{
  inputs,
  home-manager,
  pkgs,
  flakeRef,
}:
{
  username,
  homeDirectory,
  skillSourceRoot ? null,
}:
assert username != "";
assert username != "root";
assert builtins.match "[a-z_][a-z0-9_-]*" username != null;
assert pkgs.lib.hasPrefix "/" homeDirectory;
assert
  !builtins.elem homeDirectory [
    "/"
    "/root"
  ];
assert skillSourceRoot == null || pkgs.lib.hasPrefix "/" skillSourceRoot;
home-manager.lib.homeManagerConfiguration {
  inherit pkgs;
  extraSpecialArgs = { inherit inputs flakeRef; };
  modules = [
    ./linux.nix
    {
      home = { inherit username homeDirectory; };
      agentSources.root = skillSourceRoot;
    }
  ];
}
