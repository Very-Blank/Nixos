{self, ...}: {
  flake = {
    nixosModules = {
      openssh = {
        imports = [
          self.nixosModules.opensshBase
          self.nixosModules.opensshFail2ban
        ];
      };

      opensshBase = {
        lib,
        pkgs,
        config,
        ...
      }: {
        options = {
          features = {
            openssh = {
              port = lib.mkOption {
                type = lib.types.ints.unsigned;
                default = 22;
                description = ''
                  Port that the ssh service uses.
                '';
              };

              users = lib.mkOption {
                type = lib.types.attrsOf (lib.types.submodule {
                  options = {
                    authorizedKeys = lib.mkOption {
                      type = lib.types.listOf lib.types.singleLineStr;
                      description = ''
                        The authorized keys that can ssh to this user.
                      '';
                      default = [];
                    };
                  };
                });

                default = {};
              };

              banner = lib.mkOption {
                type = lib.types.nullOr lib.types.nonEmptyStr;
                description = ''
                  Banner to display on ssh.
                '';
                default = null;
              };
            };
          };
        };

        config = let
          cfg = config.features.openssh;
        in {
          services = {
            openssh = {
              enable = true;
              ports = [cfg.port];
              openFirewall = false;
              hostKeys = [
                {
                  path = "/persistent/etc/ssh/ssh_host_ed25519_key";
                  type = "ed25519";
                }
              ];

              settings = {
                PermitRootLogin = "no";
                PasswordAuthentication = false;
                KbdInteractiveAuthentication = false;

                Macs = lib.mkForce ["hmac-sha2-512-etm@openssh.com"];
                Ciphers = lib.mkForce ["chacha20-poly1305@openssh.com"];
                KexAlgorithms = lib.mkForce ["mlkem768x25519-sha256"];

                AllowUsers =
                  lib.attrNames
                  cfg.users;

                Banner =
                  lib.mkIf
                  (cfg.banner != null)
                  "${pkgs.writeText "Banner" cfg.banner}";
              };
            };
          };

          users.users =
            lib.mapAttrs
            (_: value: {
              openssh = {
                authorizedKeys = {
                  keys = value.authorizedKeys;
                };
              };
            })
            cfg.users;

          networking = {
            firewall = {
              enable = true;
              allowedTCPPorts = [
                cfg.port
              ];
            };
          };
        };
      };

      opensshFail2ban = {config, ...}: {
        services = {
          fail2ban = {
            jails = {
              sshd = {
                settings = {
                  backend = "systemd";
                  mode = "aggressive";
                  port = toString config.features.openssh.port;
                  bantime = "2h";
                  maxretry = 2;
                };
              };
            };
          };
        };
      };
    };
  };
}
