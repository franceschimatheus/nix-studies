# Module 3 — Flakes: Reproducible Inputs & Outputs

## Why flakes exist

Before flakes, Nix files used `<nixpkgs>` (an implicit channel reference) which
was not pinned. Two developers using the same `package.nix` could get different
versions of nixpkgs depending on what they had locally. Flakes solve this.

A **flake** is a directory with a `flake.nix` file at its root. It:

1. **Declares all external inputs** (nixpkgs, other flakes) with exact locked versions.
2. **Declares all outputs** (packages, devShells, NixOS modules, …) as a pure function of those inputs.
3. Stores the exact locked versions in `flake.lock` (like `package-lock.json`).

Result: anyone cloning your repo and running `nix develop` gets **bit-for-bit the same environment**.

> **Note:** Flakes require `--extra-experimental-features 'nix-command flakes'`
> or adding `experimental-features = nix-command flakes` to `/etc/nix/nix.conf`
> (or `~/.config/nix/nix.conf`). Most modern Nix setups have this enabled.

---

## 3.1 The `flake.nix` skeleton

```nix
{
  description = "A short description of this flake";

  inputs = {
    # The main package set — pinned by flake.lock
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs, ... }: {
    # ... declare what this flake provides
  };
}
```

The `outputs` attribute is a **function** that receives the resolved inputs and
returns an attrset of outputs. This is where the magic happens.

---

## 3.2 Inputs in depth

```nix
inputs = {
  # Track a specific nixpkgs branch
  nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";

  # Track unstable
  nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

  # Another flake as input
  home-manager = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";  # use OUR nixpkgs, not home-manager's own
  };

  # A git repo (not necessarily a flake)
  my-overlay = {
    url = "git+https://github.com/user/repo?ref=main";
    flake = false;  # it's not a flake, just a source tree
  };
};
```

### `inputs.X.follows`

This is crucial. Without it, `home-manager` would bring its own copy of nixpkgs.
`follows` says "use the same nixpkgs as us" — one version, no duplication.

---

## 3.3 Outputs in depth

Outputs is an attrset with **standardised top-level names** that Nix tools know
how to handle:

```nix
outputs = { self, nixpkgs }: {

  # A package for a specific platform
  packages.x86_64-linux.default = ...;
  packages.aarch64-darwin.default = ...;

  # A development shell (what `nix develop` uses)
  devShells.x86_64-linux.default = ...;

  # A NixOS system configuration
  nixosConfigurations.my-machine = ...;

  # A NixOS module
  nixosModules.default = ...;

  # A reusable overlay
  overlays.default = ...;
};
```

---

## 3.4 `flake-utils` — handling multiple systems

Writing `x86_64-linux`, `aarch64-linux`, `x86_64-darwin`, `aarch64-darwin`
separately for every output is tedious. `flake-utils` provides helpers:

```nix
{
  inputs = {
    nixpkgs.url      = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url  = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in {
        packages.default = pkgs.hello;

        devShells.default = pkgs.mkShell {
          packages = [ pkgs.git pkgs.nodejs ];
        };
      }
    );
}
```

`eachDefaultSystem` calls the inner function once per supported system and
merges the results. So `devShells.x86_64-linux.default` and
`devShells.aarch64-darwin.default` are both produced automatically.

---

## 3.5 `flake.lock` — the lock file

When you first run any `nix` command on a flake, Nix creates `flake.lock`. It
records the exact commit hash for every input:

```json
{
  "nodes": {
    "nixpkgs": {
      "locked": {
        "lastModified": 1710000000,
        "narHash": "sha256-AAAA...",
        "owner": "NixOS",
        "repo": "nixpkgs",
        "rev": "abc123def456...",
        "type": "github"
      }
    }
  }
}
```

**Commit `flake.lock` to version control** — it's your reproducibility contract.

Update it deliberately:

```sh
nix flake update               # update all inputs
nix flake update nixpkgs       # update only nixpkgs
```

---

## 3.6 Common `nix flake` commands

```sh
nix flake init                 # create a starter flake.nix in the current dir
nix flake show                 # list all outputs this flake provides
nix flake check                # validate the flake (type-checks outputs)
nix flake metadata             # show inputs and their locked revisions
nix flake update               # update flake.lock to latest inputs
nix build                      # build packages.default for current system
nix develop                    # enter devShells.default for current system
nix run                        # run the default app
```

---

## 3.7 A minimal working example

Let's create the simplest possible flake:

```nix
# flake.nix
{
  description = "My first flake";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }: {
    packages.x86_64-linux.default =
      nixpkgs.legacyPackages.x86_64-linux.hello;
  };
}
```

```sh
mkdir my-first-flake
cd my-first-flake
# (paste the above into flake.nix)
nix build          # builds GNU hello
./result/bin/hello # => Hello, world!
nix flake show     # lists the outputs
```

---

## Try it yourself

### Exercise 1 — inspect nixpkgs as a flake

```sh
nix flake metadata nixpkgs                 # see the nixpkgs flake metadata
nix flake show nixpkgs | head -50         # see a slice of its outputs
```

### Exercise 2 — create a flake in this repo

```sh
cd 03-flakes
nix flake init        # generates a starter flake.nix
cat flake.nix         # read it and compare with what you learned
```

### Exercise 3 — add a second input

Modify the generated `flake.nix` to add `flake-utils` as a second input and
use `eachDefaultSystem` instead of hard-coding `x86_64-linux`.

---

## Key takeaways

- A flake pins all inputs in `flake.lock` → full reproducibility.
- `outputs` is a pure function: inputs → attrset of packages, devShells, etc.
- `inputs.X.follows` de-duplicates shared dependencies (especially nixpkgs).
- `flake-utils.eachDefaultSystem` avoids repeating code per platform.
- Always commit `flake.lock`.

---

## Next

➡️ [Module 4 — devShells: `nix develop` environments](../04-devshells/README.md)
