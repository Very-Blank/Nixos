{inputs, ...}: {
  flake = {
    nixosModules.defaults = {
      lib,
      pkgs,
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
        nh.enable = true;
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

          auto-optimise-store = true;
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
        ];
      };
    };
  };
}
