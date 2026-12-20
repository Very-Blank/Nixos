{
  self,
  root,
  ...
}: {
  flake = {
    nixosModules = {
      borg = {
        imports = [
          self.nixosModules.borgBase
          self.nixosModules.borgPersistent
        ];
      };

      borgBase = {
        lib,
        config,
        ...
      }: {
        options = {
          services = {
            borgbackup = {
              jobs = lib.mkOption {
                type = lib.types.attrsOf (lib.types.submodule {
                  options = {
                    repo = lib.mkOption {
                      apply = config.features.borg.repo;
                    };
                  };
                });
              };
            };
          };

          features = {
            borg = {
              repo = lib.mkOption {
                description = "Path to the repos.";
                type = lib.types.functionTo lib.types.nonEmptyStr;
                default = name: name;
                example = name: "/var/repos/${name}";
              };

              encryption = {
                mode = lib.mkOption {
                  type = lib.types.enum [
                    "keyfile"
                    "keyfile-blake2"
                  ];
                  description = ''
                    Encryption mode to use.
                  '';
                  default = "keyfile";
                  example = "keyfile-blake2";
                };

                passCommand = lib.mkOption {
                  type = with lib.types; nullOr str;
                  description = ''
                    A command which prints the passphrase to stdout.
                  '';
                  example = "cat /path/to/passphrase_file";
                };
              };

              environment = lib.mkOption {
                type = with lib.types; attrsOf str;
                description = ''
                  Environment variables passed to the backup script.
                  You can for example specify which SSH key to use.
                '';
                example = {
                  BORG_RSH = "ssh -i /path/to/key";
                };
              };
            };
          };
        };

        config = {
          sops.secrets = lib.mkIf config.core.sops.enable {
            "services/borg/password" = {
              sopsFile = root + /secrets/services/borg.yaml;
            };
          };

          features = {
            borg = {
              encryption = {
                passCommand = lib.mkIf config.core.sops.enable "cat ${config.sops.secrets."services/borg/password".path}";
              };
            };
          };

          virtualisation = {
            vmVariant = {
              features = {
                borg = {
                  repo = lib.mkForce (name: "/tmp/borg-vm/${name}");
                  encryption = {
                    passCommand = lib.mkDefault "echo vm-dummy-passphrase";
                  };
                };
              };
            };
          };
        };
      };

      borgPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/root/.config/borg";
                user = "root";
                group = "root";
                mode = "0700";
              }
              {
                directory = "/root/.cache/borg";
                user = "root";
                group = "root";
                mode = "0700";
              }
            ];
          };
        };
      };
    };
  };
}
