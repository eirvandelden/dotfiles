{
  description = "Etienne's dotfiles: the Linux package environment";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { self, nixpkgs }:
    let
      list = builtins.fromJSON (builtins.readFile ./nix/packages.json);
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor = system: import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) list.unfree;
      };
    in
    {
      packages = forSystems (system:
        let
          pkgs = pkgsFor system;
          rv = pkgs.callPackage ./nix/rv.nix { inherit system; };
          attr = name: if name == "rv" then rv else pkgs.${name};
        in
        {
          inherit rv;
          dotfiles = pkgs.buildEnv {
            name = "dotfiles";
            paths = map attr (builtins.attrValues list.shared ++ list.linux);
          };
        });
    };
}
