{
  description = "MensaDresden development environment (Tuist via nixpkgs)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    flake-utils.lib.eachSystem [ "aarch64-darwin" "x86_64-darwin" ] (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
        };
      in
      {
        # NoCC keeps nixpkgs' compiler wrapper and SDK out of the environment,
        # so builds use the Xcode chosen via `xcode-select`.
        devShell = pkgs.mkShellNoCC {
          packages = with pkgs; [
            tuist
            fastlane
          ];
        };
      }
    );
}
