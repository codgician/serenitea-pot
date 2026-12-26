{ pkgs, ... }:

pkgs.mkShell {
  buildInputs = with pkgs; [
    sops
    ssh-to-age
    direnv
    git
    nodejs
    nixd
    attic-client
  ];
  shellHook = ''
    echo "Welcome to serenitea pot!"
  '';
}
