{
  description = "My NixOS stuffs";

  outputs = {self, ...} @ args: let
    inputs = (import ./.tack) {
      overrides = args.tackOverrides or {};
    };
    inherit (inputs.nixpkgs) lib;
  in
    lib.filterAttrs (_: v: v != {})
    (lib.evalModules {
      specialArgs = {
        inherit inputs self;
        root = ./.;
      };

      modules = [
        (inputs.import-tree ./modules)
      ];
    }).config.flake;
}
