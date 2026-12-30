{inputs, ...}: {
  flake = {
    nixosModules.defaults = {
      lib,
      pkgs,
      config,
      ...
    }: {
      time = {
        timeZone = lib.mkDefault "Europe/Helsinki";
      };

      users = {
        mutableUsers = lib.mkDefault false;
      };

      security = {
        sudo = {
          extraConfig = ''
            Defaults lecture="never"
          '';
        };
      };

      programs = {
        nano.enable = false;
        vim.enable = true;
        tack.enable = true;
      };

      environment = {
        systemPackages = [
          pkgs.wget
          pkgs.unzip
          pkgs.tree
          pkgs.rsync
        ];

        defaultPackages = lib.mkForce [];
      };

      nix = {
        package = pkgs.lix;

        registry = {
          nixpkgs = {
            flake = inputs.nixpkgs;
          };
        };

        channel = {
          enable = false;
        };

        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];

          allowed-users = ["root" "@wheel"];

          auto-optimise-store = true;
          print-missing = true;
          show-trace = true;
          log-format = "multiline";
        };

        gc = {
          persistent = true;
          automatic = true;
          dates = "weekly";
          options = "--delete-older-than 2d";
        };
      };

      system = {
        stateVersion = "26.11";

        activationScripts.diff = {
          supportsDryActivation = true;
          text = ''
            if [[ -e /run/current-system ]]; then
              ${lib.getExe config.nix.package} store diff-closures /run/current-system "$systemConfig"
            fi
          '';
        };

        checks = [
          (
            pkgs.runCommand "statix-check" {
              nativeBuildInputs = [pkgs.statix];
            } ''
              statix check -c ${../..} ${../..}
              touch $out
            ''
          )
          (
            pkgs.runCommand "deadnix-check" {
              nativeBuildInputs = [pkgs.deadnix];
            } ''
              deadnix ${../..} --fail
              touch $out
            ''
          )
          (
            let
              attrpathRule = pkgs.writeText "no-deep-dotted-attrs.yml" ''
                id: no-deep-dotted-attrs
                language: nix
                severity: error
                message: Expand dotted attribute paths with 3 or more segments into nested attribute sets.
                ignores:
                  - .tack/**
                  - "**/.tack/**"
                rule:
                  kind: attrpath
                  inside:
                    kind: binding
                    field: attrpath
                  has:
                    nthChild:
                      position: 3
                      ofRule:
                        not:
                          kind: comment
              '';
            in
              pkgs.runCommand "attrpath-style-check" {
                nativeBuildInputs = [pkgs.ast-grep];
              } ''
                ast-grep scan -r ${attrpathRule} --globs '!.tack/**' ${../..}
                touch $out
              ''
          )
        ];
      };
    };
  };
}
