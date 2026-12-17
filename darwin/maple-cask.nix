# The existing local tap is Darwin-only and intentionally not versioned here.
# Keeping this impure read out of the input set lets a fresh Linux clone fetch
# every declared flake input. The Darwin build remains an --impure operation.
{ pkgs }:
let
  source = builtins.fetchTree {
    type = "path";
    path = "/Users/gotcha/co/maple-cask";
  };
in
pkgs.runCommandLocal "maple-cask" { } ''
  cp -R ${source} "$out"
''
