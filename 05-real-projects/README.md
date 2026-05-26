# Module 5 — Real-World devShell Examples

These are ready-to-use `flake.nix` files for common project types.
Copy any of them into your project and run `nix develop`.

---

## 5.1 Full-stack web app (Node.js + PostgreSQL)

```nix
# flake.nix
{
  description = "Full-stack web app environment";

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
            pkgs.pnpm        # top-level since nodePackages was removed
            pkgs.postgresql_16
            pkgs.redis
          ];

          shellHook = ''
            export PGDATA="$PWD/.pgdata"
            export PGHOST="$PGDATA"
            export DATABASE_URL="postgresql:///myapp?host=$PGDATA"

            # Init DB cluster if it doesn't exist
            if [ ! -d "$PGDATA" ]; then
              pg_ctl init -D "$PGDATA" -o "--no-locale --encoding=UTF8"
            fi

            echo "---"
            echo "node: $(node --version)  |  pnpm: $(pnpm --version)"
            echo "postgres: $(pg_ctl --version)"
            echo ""
            echo "  pg_ctl start -l \$PGDATA/logfile   start postgres"
            echo "  pg_ctl stop                        stop postgres"
            echo "---"
          '';
        };
      }
    );
}
```

---

## 5.2 Python data science / ML project

```nix
{
  description = "Python ML environment";

  inputs = {
    nixpkgs.url     = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        python = pkgs.python311.withPackages (ps: with ps; [
          numpy
          pandas
          matplotlib
          scikit-learn
          jupyter
          pytest
          black
          mypy
        ]);
      in {
        devShells.default = pkgs.mkShell {
          packages = [ python pkgs.poetry ];

          shellHook = ''
            echo "Python $(python --version) ready"
            echo "Jupyter: jupyter notebook"
          '';
        };
      }
    );
}
```

---

## 5.3 Rust project

```nix
{
  description = "Rust development environment";

  inputs = {
    nixpkgs.url     = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    rust-overlay    = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, flake-utils, rust-overlay }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };
        # Pin exact Rust toolchain version
        rust = pkgs.rust-bin.stable."1.78.0".default.override {
          extensions = [ "rust-src" "rust-analyzer" ];
        };
      in {
        devShells.default = pkgs.mkShell {
          packages = [ rust pkgs.cargo-watch pkgs.cargo-nextest ];

          buildInputs = [
            pkgs.openssl.dev
            pkgs.libiconv   # needed on macOS
          ];

          nativeBuildInputs = [ pkgs.pkg-config ];

          env = {
            RUST_BACKTRACE = "1";
            RUST_LOG       = "debug";
          };

          shellHook = ''
            echo "Rust $(rustc --version)"
            echo "Cargo $(cargo --version)"
          '';
        };
      }
    );
}
```

---

## 5.4 Go project

```nix
{
  description = "Go development environment";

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
            pkgs.go_1_22
            pkgs.gopls
            pkgs.golangci-lint
            pkgs.gotools       # goimports, godoc, etc.
            pkgs.delve         # debugger
          ];

          env = {
            GOPATH = "${toString ./.}/.go";
            GOBIN  = "${toString ./.}/.go/bin";
          };

          shellHook = ''
            echo "Go $(go version)"
            export PATH="$GOBIN:$PATH"
          '';
        };
      }
    );
}
```

---

## 5.5 DevOps / Infrastructure

```nix
{
  description = "Infrastructure tooling environment";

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
            pkgs.terraform
            pkgs.kubectl
            pkgs.kubernetes-helm
            pkgs.awscli2
            pkgs.google-cloud-sdk
            pkgs.ansible
            pkgs.jq
            pkgs.yq-go
          ];

          shellHook = ''
            echo "Infrastructure shell"
            echo "terraform: $(terraform version | head -1)"
            echo "kubectl:   $(kubectl version --client --short 2>/dev/null)"

            # Load cloud credentials from .env (gitignored)
            if [ -f .env ]; then
              set -a; source .env; set +a
              echo "Loaded .env"
            fi
          '';
        };
      }
    );
}
```

---

## 5.6 Multi-shell project (dev + CI + docs)

```nix
{
  description = "Project with multiple dev environments";

  inputs = {
    nixpkgs.url     = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        # Shared base — used by all shells
        basePackages = [ pkgs.git pkgs.gnumake ];
      in {
        devShells = {
          # Full dev environment
          default = pkgs.mkShell {
            packages = basePackages ++ [
              pkgs.nodejs_22
              pkgs.pnpm        # top-level since nodePackages was removed
              pkgs.postgresql_16
            ];
            shellHook = "echo 'Full dev shell'";
          };

          # Minimal CI environment
          ci = pkgs.mkShell {
            packages = basePackages ++ [ pkgs.nodejs_22 ];
            shellHook = "echo 'CI shell (minimal)'";
          };

          # Documentation
          docs = pkgs.mkShell {
            packages = [ pkgs.mdbook pkgs.python311 ];
            shellHook = "echo 'Docs shell'";
          };
        };
      }
    );
}
```

---

## 5.7 Finding packages in nixpkgs

```sh
# Search on the command line
nix search nixpkgs nodejs
nix search nixpkgs python311

# Web search (much faster for browsing)
# https://search.nixos.org/packages

# In nix repl
nix-repl> :l <nixpkgs>
nix-repl> pkgs.nodejs_22                 # autocomplete works!
nix-repl> pkgs.python311Packages.<tab>   # list Python packages
```

---

## 5.8 Quick reference: useful commands

```sh
nix develop                    # enter default devShell
nix develop .#ci               # enter named shell "ci"
nix develop --command node     # run one command in the shell, then exit
nix flake update               # update flake.lock (bump all inputs)
nix flake show                 # list all outputs of this flake
nix search nixpkgs <name>      # find a package
nix-shell -p jq                # quickly try a package without a flake
```

---

## Congratulations 🎉

You've worked through all five modules:

| Module | Topic |
|--------|-------|
| 1 | Nix language fundamentals |
| 2 | Derivations and the build model |
| 3 | Flakes: pinned, reproducible inputs and outputs |
| 4 | devShells: `nix develop` in depth |
| 5 | Real-world devShell patterns |

### What to do next

- 📖 [nix.dev](https://nix.dev) — official learning resource
- 📖 [nixpkgs manual](https://nixpkgs-manual.com) — deep-dive on stdenv, mkDerivation, language tooling
- 📖 [Zero to Nix](https://zero-to-nix.com) — great intro with interactive examples
- 🔍 [search.nixos.org](https://search.nixos.org/packages) — find any package
- 💬 [NixOS Discourse](https://discourse.nixos.org) — community Q&A
