{inputs, ...}: {
  flake = {
    nixosModules.preservation = {
      lib,
      config,
      ...
    }: {
      imports = [
        inputs.preservation.nixosModules.default
      ];

      config = lib.mkMerge [
        {
          preservation = {
            enable = lib.mkDefault true;

            preserveAt."/persistent" = {
              directories = [
                "/var/log"
                {
                  directory = "/var/lib/bluetooth";
                  mode = "0700";
                }
                "/var/lib/NetworkManager"
                "/var/lib/systemd/timers"
                "/var/lib/systemd/coredump"
                {
                  directory = "/etc/NetworkManager/system-connections";
                  mode = "0700";
                }
                {
                  directory = "/tmp";
                  mode = "1777";
                }
                {
                  directory = "/var/lib/nixos";
                  inInitrd = true;
                }
              ];

              files = [
                {
                  file = "/var/lib/sops/age/key.txt";
                  inInitrd = true;
                  mode = "0600";
                  configureParent = true;
                  parent = {
                    mode = "0700";
                  };
                }
                {
                  file = "/var/lib/systemd/random-seed";
                  mode = "0600";
                  configureParent = true;
                }
                {
                  file = "/etc/machine-id";
                  inInitrd = true;
                  how = "symlink";
                  configureParent = true;
                }
              ];
            };
          };
        }

        (lib.mkIf config.preservation.enable {
          boot = {
            tmp.cleanOnBoot = true;

            initrd = {
              systemd = {
                tmpfiles = {
                  settings = {
                    preservation = {
                      "/sysroot/persistent/etc/machine-id" = {
                        f = {
                          argument = "uninitialized";
                        };
                      };
                    };
                  };
                };
              };
            };
          };

          systemd = {
            services = {
              systemd-machine-id-commit = {
                unitConfig.ConditionPathIsMountPoint = [
                  ""
                  "/persistent/etc/machine-id"
                ];
                serviceConfig.ExecStart = [
                  ""
                  "systemd-machine-id-setup --commit --root /persistent"
                ];
              };
            };
          };
        })

        {
          virtualisation = {
            vmVariant = {
              preservation = {
                enable = lib.mkForce false;
              };
            };
          };
        }
      ];
    };
  };
}
