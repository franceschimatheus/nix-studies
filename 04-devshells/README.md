# Module 4 — devShells: `nix develop` Environments

## The core idea

A **devShell** is a derivation that, instead of producing a binary, produces a
**shell environment** — a set of tools and environment variables available when
you run `nix develop`.

It solves the classic problem: "it works on my machine". With a devShell:
- No global installs needed.
- New team members get the exact same toolchain in minutes.
- Different projects can have different (even conflicting) versions of the same tool.
- Leaving the shell restores your original PATH — nothing is permanently installed.

---

## 4.1 `pkgs.mkShell` — the standard way

`pkgs.mkShell` is a thin wrapper around `stdenv.mkDerivation` optimised for
development environments. It doesn't produce an output path; it produces
a shell with the specified packages available.

```nix
pkgs.mkShell {
  # These become available on PATH inside `nix develop`
  packages = [
    pkgs.git
    pkgs.nodejs_20
    pkgs.python311
  ];

  # Environment variables set when entering the shell
  env = {
    DATABASE_URL = "postgresql://localhost:5432/mydb";
    LOG_LEVEL    = "debug";
  };

  # Shell script that runs when you enter the shell
  shellHook = ''
    echo "Welcome to the dev environment!"
    echo "Node version: $(node --version)"
    export PS1="\n\[\033[1;32m\][dev]\[\033[0m\] $PS1"
  '';
}
```

---

## 4.2 A complete `flake.nix` with a devShell

```nix
{
  description = "My project dev environment";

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
            pkgs.git
            pkgs.nodejs_22
            # npm is bundled with nodejs_22 — no need to add it separately
          ];

          shellHook = ''
            echo "Node $(node --version) ready"
          '';
        };
      }
    );
}
```

Enter it:

```sh
nix develop          # enters the shell defined in devShells.default
# Now node, npm, git are available at specific pinned versions
node --version
exit                 # or Ctrl-D to leave — your original PATH is restored
```

---

## 4.3 Multiple named shells

A flake can have **multiple devShells** for different roles:

```nix
devShells = {
  # Default — general development
  default = pkgs.mkShell {
    packages = [ pkgs.git pkgs.nodejs_22 ];
  };

  # CI — minimal, just what tests need
  ci = pkgs.mkShell {
    packages = [ pkgs.nodejs_22 pkgs.postgresql_16 ];
  };

  # Documentation — tools for building docs
  docs = pkgs.mkShell {
    packages = [ pkgs.mdbook pkgs.python311Packages.mkdocs ];
  };
};
```

Enter a named shell:

```sh
nix develop .#ci     # enter the "ci" shell
nix develop .#docs   # enter the "docs" shell
```

---

## 4.4 `buildInputs` vs `packages` vs `nativeBuildInputs`

When using `mkShell` you'll see three different ways to add things:

| Attribute | Use for |
|-----------|---------|
| `packages` | Anything you want on PATH (preferred, modern) |
| `buildInputs` | Libraries/headers (C libs, etc.) — older style |
| `nativeBuildInputs` | Same as buildInputs but for cross-compilation hygiene |

In practice for devShells: **use `packages` for tools**, `buildInputs` only
when you're also building C/C++/Rust code that needs to link libraries.

```nix
pkgs.mkShell {
  packages = [
    pkgs.nodejs_22       # tool → use packages
    pkgs.cargo           # tool → use packages
  ];
  buildInputs = [
    pkgs.openssl.dev     # C library for linking → use buildInputs
    pkgs.libiconv        # C library → use buildInputs (especially on macOS)
  ];
  nativeBuildInputs = [
    pkgs.pkg-config      # build-time helper tool
  ];
}
```

---

## 4.5 `shellHook` — run code on shell entry

`shellHook` is a bash script that runs every time you enter the shell. Use it
for:

```nix
shellHook = ''
  # Pretty prompt showing you're in a nix shell
  export PS1="\[\033[38;5;208m\][nix]\[\033[0m\] \w $ "

  # Load .env file if it exists (never commit secrets to flake.nix!)
  if [ -f .env ]; then
    set -a; source .env; set +a
    echo "Loaded .env"
  fi

  # Start services
  # pg_ctl start -D ./.pgdata -l ./.pgdata/logfile

  # Check required tools
  echo "--- Dev environment ready ---"
  echo "Node: $(node --version)"
  echo "Git:  $(git --version)"
'';
```

> **Security note:** Never hardcode secrets in `flake.nix`. Use `.env` files
> (excluded from git via `.gitignore`) and load them in `shellHook`.

---

## 4.6 Language-specific patterns

### Node.js / JavaScript

```nix
pkgs.mkShell {
  packages = [
    pkgs.nodejs_22
    # npm is bundled with nodejs_22; no need to add it separately
    pkgs.pnpm   # top-level since nodePackages was removed
    pkgs.yarn   # top-level since nodePackages was removed
  ];
}
```

### Python

```nix
pkgs.mkShell {
  packages = [
    (pkgs.python311.withPackages (ps: [
      ps.requests
      ps.numpy
      ps.pytest
    ]))
    pkgs.poetry   # or pkgs.uv
  ];
}
```

### Rust

```nix
pkgs.mkShell {
  packages = [
    pkgs.rustc
    pkgs.cargo
    pkgs.rustfmt
    pkgs.clippy
  ];
  buildInputs = [
    pkgs.openssl.dev
    pkgs.pkg-config
  ];
  env.RUST_BACKTRACE = "1";
}
```

Or use the `rust-overlay` flake for more control over the Rust toolchain version.

### Go

```nix
pkgs.mkShell {
  packages = [
    pkgs.go
    pkgs.gopls       # LSP server
    pkgs.golangci-lint
  ];
  env.GOPATH = "${toString ./.}/.go";
}
```

---

## 4.7 `direnv` integration — automatic shell activation

`direnv` watches for `.envrc` files and runs them when you `cd` into a
directory. Combined with the `nix-direnv` plugin, it automatically activates
your flake's devShell when you enter the project directory — and deactivates it
when you leave. No need to type `nix develop` ever again.

### Setup

```sh
# Install direnv (once, system-wide)
nix profile install nixpkgs#direnv
nix profile install nixpkgs#nix-direnv

# Add to your shell rc (e.g. ~/.bashrc or ~/.zshrc)
eval "$(direnv hook bash)"
# or for zsh:
eval "$(direnv hook zsh)"
```

### Per-project setup

```sh
# In your project directory, create .envrc
echo "use flake" > .envrc
direnv allow
```

Now `cd`ing into the directory automatically activates the devShell.
The `nix-direnv` plugin caches the environment so it only rebuilds when
`flake.nix` or `flake.lock` changes.

---

## 4.8 Hands-on: build your first devShell

```sh
mkdir -p 04-devshells/my-node-env
cd 04-devshells/my-node-env
```

Create `flake.nix`:

```nix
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
            echo "Node dev shell ready!"
            echo "node: $(node --version)"
            echo "npm:  $(npm --version)"
          '';
        };
      }
    );
}
```

```sh
nix develop
# You're now in the shell — node and npm are available at the pinned version
node --version
exit
```

---

## Exercises

1. **Add a tool**: Add `pkgs.jq` and `pkgs.httpie` to the devShell above.
2. **Named shells**: Add a second shell named `"test"` that only has `nodejs_22` and a `shellHook` that prints `"Test environment"`.
3. **Environment variable**: Set `NODE_ENV = "development"` in the shell using the `env` attribute.
4. **Python devShell**: Create a new `flake.nix` in `04-devshells/my-python-env/` with Python 3.11 and `pytest`.

---

## Key takeaways

- `pkgs.mkShell` creates a reproducible shell environment.
- `packages` puts tools on PATH; `buildInputs` provides C libraries; `shellHook` runs on entry.
- Multiple named shells (`devShells.ci`, `devShells.docs`) serve different roles.
- `direnv` + `nix-direnv` gives automatic, transparent shell activation.
- Secrets go in `.env` (gitignored), **never** in `flake.nix`.

---

## Next

➡️ [Module 5 — Real-world devShell examples](../05-real-projects/README.md)
