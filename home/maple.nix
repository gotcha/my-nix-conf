{ pkgs }:
let
  package = pkgs.rustPlatform.buildRustPackage rec {
    pname = "maple-proxy";
    version = "0.4.0";
    src = pkgs.fetchFromGitHub {
      owner = "MaplePrivacyLabs";
      repo = "Maple";
      rev = "0d861839ee8bc4cfbfbf5843a9f5c3379a99a705";
      hash = "sha256-Bp3mMLtb7WpKK+PjVCTpGpUtq4SuOKijKbQiCELXD1I=";
    };
    sourceRoot = "${src.name}/proxy";
    cargoHash = "sha256-F/0wnEAy4CGOmVbHzOyD84GlbJ7cQETmoUxMVe87VQU=";
    # Upstream tests require network access and enclave attestation.
    doCheck = false;
  };
in
{
  inherit package;
  arguments = [
    "--host"
    "127.0.0.1"
    "--port"
    "8800"
    "--backend-url"
    "https://enclave.trymaple.ai"
    "--pcr0-environment"
    "production"
  ];
  environment = {
    MAPLE_REQUEST_TIMEOUT_SECS = "300";
    MAPLE_STREAM_IDLE_TIMEOUT_SECS = "300";
  };
}
