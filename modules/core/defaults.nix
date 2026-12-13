{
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
        vim.enable = true;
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
        settings.experimental-features = [
          "nix-command"
          "flakes"
        ];

        gc = {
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
              statix check ${../..}
              touch $out
            ''
          )
        ];
      };
    };
  };
}
