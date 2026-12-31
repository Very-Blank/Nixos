{
  self,
  inputs,
  ...
}: {
  perSystem = {
    inputs',
    pkgs,
    ...
  }: {
    packages.deploy-rs = pkgs.symlinkJoin {
      name = "deploy-rs";
      paths = [inputs'.deploy-rs.packages.deploy-rs];
      buildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/deploy \
          --add-flag --no-emoji
      '';

      meta = {
        mainProgram = "deploy";
      };
    };
  };

  flake = {
    deploy = {
      nodes = {
        ouroboros = {
          hostname = "taildevourer.com";

          profiles = {
            system = {
              user = "root";
              sshUser = "deploy";
              sshOpts = ["-o" "LogLevel=ERROR" "-i" "~/.ssh/deploy-taildevourer"];

              remoteBuild = true;

              activationTimeout = 600;
              confirmTimeout = 60;

              path =
                inputs.deploy-rs.lib.x86_64-linux.activate.nixos
                self.nixosConfigurations.ouroboros;
            };
          };
        };
      };
    };

    nixosModules.deploy-rs = {
      lib,
      pkgs,
      config,
      ...
    }: {
      options = {
        features = {
          deploy-rs = {
            authorizedKeys = lib.mkOption {
              type = lib.types.listOf lib.types.singleLineStr;
              description = ''
                The authorized keys that can used for deployment.
                Use a passphrase protected ssh key!
              '';
              default = [];
            };
          };
        };
      };

      config = {
        users = {
          users = {
            deploy = {
              isSystemUser = true;
              group = "deploy";
              hashedPassword = "!";

              shell = pkgs.bash;

              createHome = true;
              home = "/var/lib/deploy";

              openssh = {
                authorizedKeys.keys = config.features.deploy-rs.authorizedKeys;
              };
            };
          };

          groups.deploy = {};
        };

        services = {
          openssh = {
            settings = {
              AllowUsers = ["deploy"];
            };
          };
        };

        # This way we don't have to have pam.sshAgentAuth on.
        # If you do you can remove the ["NOPASSWD"] option.
        security = {
          sudo.extraRules = [
            {
              users = ["deploy"];
              commands = [
                {
                  command = "/nix/store/*-activatable-nixos-system-*/activate-rs";
                  options = ["NOPASSWD"];
                }
                {
                  command = "/run/current-system/sw/bin/rm /tmp/deploy-rs-canary-*";
                  options = ["NOPASSWD"];
                }
              ];
            }
          ];
        };

        nix = {
          settings = {
            allowed-users = ["deploy"];
          };
        };
      };
    };
  };
}
