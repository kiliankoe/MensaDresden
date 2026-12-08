{
  description = "MensaDresden development environment (Tuist via nixpkgs)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # fastlane 2.241.1 adds the iPhone Duo screenshot sizes. Drop this input once nixos-unstable
    # has that version.
    nixpkgs-master.url = "github:NixOS/nixpkgs/master";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-master,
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
          packages = [
            pkgs.tuist
            nixpkgs-master.legacyPackages.${system}.fastlane
          ];
        };
      }
    );
}
