# Module 2 — Derivations: How Nix Builds Things

## The big picture

In Nix, **everything that gets installed or built is a derivation**.

A derivation is just a precise, reproducible **description** of how to produce
some output (a compiled binary, a config file, a whole system) from some inputs.
It is represented in the Nix store as a `.drv` file.

```
Input sources            Derivation (.drv)          Output
──────────────           ─────────────────          ──────
  source tarball  ──►   "fetch, unpack, compile"  ──►  /nix/store/abc123-git-2.44/
  build script          using gcc 12, glibc 2.38
  dependencies
```

> **Key insight:** The output path (e.g. `/nix/store/abc123-git-2.44/`) is
> determined entirely by hashing all the inputs — source, dependencies, build
> flags, environment. Change *anything* and you get a different hash, hence a
> different path. This is what makes Nix reproducible and why multiple versions
> can coexist.

---

## 2.1 The Nix store

Everything Nix manages lives under `/nix/store/`. You'll see paths like:

```
/nix/store/0d1234abcd...-git-2.44.0/
/nix/store/9zqfmk32ij...-nodejs-20.11.0/
/nix/store/abc999xyzw...-my-project-env/
```

The long hash prefix is derived from the complete set of inputs. Nothing in the
store is ever mutated — Nix only adds new paths and garbage-collects unused ones.

---

## 2.2 Writing a raw derivation

The low-level `derivation` built-in creates a `.drv`. You'll almost never use
it directly in real projects, but understanding it clarifies everything else.

```nix
# hello.nix
derivation {
  name    = "hello";
  system  = "x86_64-linux";
  builder = "/bin/sh";
  args    = [ "-c" "echo Hello > $out" ];
}
```

Build it:

```sh
nix-build hello.nix
# result -> /nix/store/xxxx-hello
cat result    # => Hello
```

Fields:
| Field | Required | Meaning |
|-------|----------|---------|
| `name` | yes | Human-readable name, appears in the store path |
| `system` | yes | Target platform (`x86_64-linux`, `aarch64-darwin`, …) |
| `builder` | yes | Executable that performs the build |
| `args` | no | Arguments passed to the builder |
| `$out` | — | Nix sets this env var to the output store path for you |

---

## 2.3 `stdenv.mkDerivation` — the practical way

In real code, you use `stdenv.mkDerivation` from nixpkgs. It provides a
sensible `builder` (bash + the standard Unix build toolchain) and a rich
set of **phases**: `unpack → patch → configure → build → check → install`.

```nix
# package.nix — build a simple C program
{ pkgs ? import <nixpkgs> {} }:

pkgs.stdenv.mkDerivation {
  pname   = "hello";
  version = "2.12";

  src = pkgs.fetchurl {
    url    = "https://ftp.gnu.org/gnu/hello/hello-2.12.tar.gz";
    sha256 = "sha256-...";
  };

  # buildInputs — libraries/headers available at build AND runtime
  buildInputs = [ pkgs.glibc ];

  # nativeBuildInputs — tools needed only at build time (run on the build machine)
  nativeBuildInputs = [ pkgs.gcc pkgs.gnumake ];
}
```

Build it:

```sh
nix-build package.nix
./result/bin/hello
```

### Phase hooks

You can override any phase:

```nix
pkgs.stdenv.mkDerivation {
  # ...
  buildPhase   = ''
    make -j$NIX_BUILD_CORES
  '';
  installPhase = ''
    mkdir -p $out/bin
    cp hello $out/bin/
  '';
}
```

Inside phases, `$out` points to the output path.

---

## 2.4 `buildInputs` vs `nativeBuildInputs`

| Attribute | Available at | Example |
|-----------|-------------|---------|
| `buildInputs` | build & runtime | libraries your binary links against |
| `nativeBuildInputs` | build time only | compilers, code generators, `pkg-config` |
| `propagatedBuildInputs` | runtime (and transitive) | libs that consumers also need |

This distinction matters for cross-compilation, but even in native builds it
keeps the dependency graph clean.

---

## 2.5 Fetchers — getting source code

Nix has built-in fetchers. Each one is itself a derivation:

```nix
# From a URL (tarball, zip, …)
pkgs.fetchurl {
  url    = "https://example.com/myapp-1.0.tar.gz";
  sha256 = "sha256-AAAA...";
}

# From a Git repository (pinned to a specific commit)
pkgs.fetchgit {
  url    = "https://github.com/org/repo";
  rev    = "abc1234";
  sha256 = "sha256-BBBB...";
}

# From GitHub (shorthand)
pkgs.fetchFromGitHub {
  owner  = "BurntSushi";
  repo   = "ripgrep";
  rev    = "14.0.3";
  sha256 = "sha256-CCCC...";
}
```

> **Why the hash?** Nix is pure — it won't make a network request it can't
> verify. The hash lets Nix confirm the content hasn't changed. Run
> `nix-prefetch-url <url>` or `nix-prefetch-git <url>` to get the hash.

---

## 2.6 The evaluation / build distinction

There are two distinct phases when you run `nix build`:

1. **Evaluation** — Nix evaluates your `.nix` files (pure Nix language,
   no side effects) and produces a set of `.drv` files describing what needs
   to be built.

2. **Realisation** — Nix actually builds the derivations (runs compilers,
   fetches sources) in a **sandbox** with no network access (except fetchers)
   and no access to your home directory.

This sandbox is why Nix builds are so reliable — the build cannot accidentally
depend on something installed in `/usr/local` or a file in your home directory.

---

## 2.7 Inspecting derivations

```sh
# Show the .drv file for a package
nix show-derivation nixpkgs#git

# Show what a package depends on (the dependency closure)
nix path-info --recursive nixpkgs#git

# Show the build log
nix log nixpkgs#git
```

---

## Try it yourself

### Exercise 1 — explore an existing derivation

```sh
nix repl
nix-repl> :l <nixpkgs>          # load nixpkgs
nix-repl> pkgs.git.drvPath      # path of the .drv file
nix-repl> pkgs.git.outPath      # path in the store (may not exist yet)
nix-repl> pkgs.git.buildInputs  # its dependencies
```

### Exercise 2 — write a trivial derivation

Create a file `02-derivations/hello.nix`:

```nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.stdenv.mkDerivation {
  name = "my-hello";
  src  = null;

  # No real build — just produce a script
  buildCommand = ''
    mkdir -p $out/bin
    cat > $out/bin/my-hello << 'EOF'
    #!/bin/sh
    echo "Hello from Nix!"
    EOF
    chmod +x $out/bin/my-hello
  '';
}
```

Build and run it:

```sh
nix-build 02-derivations/hello.nix
./result/bin/my-hello
```

---

## Key takeaways

- A **derivation** = a reproducible build recipe stored as a `.drv` file.
- The **Nix store** (`/nix/store/`) is append-only; paths are content-addressed.
- `stdenv.mkDerivation` is the standard way to build packages.
- Builds run in a **sandbox** — reproducibility is enforced, not just hoped for.
- **Fetchers** pin remote sources by hash so the dependency graph is fully locked.

---

## Next

➡️ [Module 3 — Flakes: reproducible inputs & outputs](../03-flakes/README.md)
