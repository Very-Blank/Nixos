{
  description = "My NixOS stuffs";

  outputs = {self, ...} @ args: let
    tackInputs = (import ./.tack) {
      overrides = args.tackOverrides or {};
    };

    inputs =
      tackInputs
      // {
        self =
          self
          // {
            inputs = tackInputs;
          };
      };
  in
    inputs.flake-parts.lib.mkFlake
    {
      inherit inputs;
      specialArgs = {
        root = ./.;
      };
    }
    (inputs.import-tree ./modules);
}
