{
  lib,
  config,
  inputs,
  ...
}: let
  transpose = attribute:
    lib.filterAttrs (_: value: value != {} && value != null) (
      lib.mapAttrs (_: perSystem: perSystem.${attribute})
      (
        lib.genAttrs
        config.systems (system: let
          pkgs = inputs.nixpkgs.legacyPackages.${system};

          inputs' =
            lib.mapAttrs (
              _: flake:
                lib.mapAttrs (attr: _: flake.${attr}.${system}) (
                  lib.filterAttrs (attr: _: flake ? ${attr} && flake.${attr} ? ${system}) {
                    packages = null;
                    legacyPackages = null;
                    apps = null;
                    checks = null;
                    devShells = null;
                    formatter = null;
                  }
                )
            )
            inputs;
        in
          (lib.evalModules {
            specialArgs = {
              inherit pkgs system inputs';
            };

            modules = [
              {
                options = {
                  packages = lib.mkOption {
                    type = lib.types.lazyAttrsOf lib.types.package;
                    default = {};
                  };

                  checks = lib.mkOption {
                    type = lib.types.lazyAttrsOf lib.types.package;
                    default = {};
                  };

                  devShells = lib.mkOption {
                    type = lib.types.lazyAttrsOf lib.types.package;
                    default = {};
                  };

                  apps = lib.mkOption {
                    type = lib.types.lazyAttrsOf (lib.types.attrsOf lib.types.anything);
                    default = {};
                  };

                  formatter = lib.mkOption {
                    type = lib.types.nullOr lib.types.package;
                    default = null;
                  };
                };
              }
              config.perSystem
            ];
          }).config)
      )
    );
in {
  options = {
    systems = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = [];
      description = "Systems for which perSystem outputs are generated.";
    };

    perSystem = lib.mkOption {
      type = lib.types.deferredModule;
      default = {};
      description = "Per-system module evaluated for each system in `systems`.";
    };

    flake = {
      nixosConfigurations = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.raw;
        default = {};
        description = "NixOS system configurations.";
      };

      nixosModules = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.deferredModule;
        default = {};
        description = "NixOS modules.";
      };

      packages = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf lib.types.package);
        default = {};
        description = "Per-system packages.";
      };

      checks = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf lib.types.package);
        default = {};
        description = "Per-system checks.";
      };

      devShells = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf lib.types.package);
        default = {};
        description = "Per-system development shells.";
      };

      apps = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf (lib.types.attrsOf lib.types.anything));
        default = {};
        description = "Per-system apps.";
      };

      formatter = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.package;
        default = {};
        description = "Per-system formatters.";
      };

      lib = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.raw;
        default = {};
        description = "Helper library functions.";
      };

      globals = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.raw;
        default = {};
        description = "Shared global values (e.g. theme).";
      };

      userModules = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.functionTo lib.types.deferredModule);
        default = {};
        description = "Nixos modules that take in user name as input.";
      };

      configOptions = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.deferredModule;
        default = {};
        description = "Nixos options that are used for example configuring packages.";
      };

      css = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.either (lib.types.functionTo lib.types.str) lib.types.str);
        default = {};
        description = "Css styles.";
      };

      settings = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.either (lib.types.functionTo lib.types.attrs) lib.types.attrs);
        default = {};
        description = "Settings.";
      };
    };
  };

  config = {
    systems = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];

    flake = {
      packages = lib.mkDefault (transpose "packages");
      checks = lib.mkDefault (transpose "checks");
      devShells = lib.mkDefault (transpose "devShells");
      apps = lib.mkDefault (transpose "apps");
      formatter = lib.mkDefault (transpose "formatter");
    };
  };
}
