{
  description = "Node.js dev environment";

  inputs = {
    nixpkgs.url     = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in {
        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.nodejs_22
            # npm is bundled with nodejs_22
          ];
          shellHook = ''
            export NODE_ENV=development

            if [ -f .env ]; then
              set -a; source .env; set +a
              echo "Loaded .env"
            fi

            echo "Node dev shell ready!"
            echo "node: $(node --version)"
            echo "npm:  $(npm --version)"
            echo "NODE_ENV: $NODE_ENV"
          '';
        };
      }
    );
}