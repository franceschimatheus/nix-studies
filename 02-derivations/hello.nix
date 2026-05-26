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