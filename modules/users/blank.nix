{
  self,
  root,
  ...
}: {
  flake = let
    user = "blank";
  in {
    nixosModules = {
      ${user} = {
        imports = [
          self.nixosModules."${user}Base"
          self.nixosModules."${user}Greeter"
          self.nixosModules."${user}Persistent"
        ];
      };

      "${user}Base" = {
        lib,
        pkgs,
        config,
        ...
      }: let
        packages = self.packages.${pkgs.stdenv.hostPlatform.system};
      in {
        imports = lib.concatLists [
          [
            self.nixosModules.steam
            self.nixosModules.niri
          ]
          (map (m: m user) (with self.userModules; [
            gtk

            networkingTrayService
            bluetoothTrayService
            quickshellService
            anyrunService
            swaybgService
            makoService
          ]))
        ];

        sops = {
          secrets = lib.mkIf config.core.sops.enable {
            "users/${user}/password-hash" = {
              sopsFile = root + /secrets/users/${user}.yaml;
              neededForUsers = true;
            };
          };
        };

        users = {
          users = {
            ${user} = {
              shell = packages.zsh;

              hashedPasswordFile = lib.mkIf config.core.sops.enable config.sops.secrets."users/${user}/password-hash".path;

              isNormalUser = true;

              extraGroups = [
                "wheel"
                "video"
                "input"
                "audio"
              ];

              packages = with packages; [
                librewolf

                nvim
                (git.override {
                  core = {
                    editor = "nvim";
                  };

                  user = {
                    name = "very-blank";
                    email = "aapeli.saarelainen.76@gmail.com";
                  };
                })
                (ssh.override {
                  hosts = [
                    {
                      match = "github.com";
                      name = "github.com";
                      user = "very-blank";
                      identityFile = "~/.ssh/github";
                    }

                    # TODO: Change user to "sillysnake" once ouroboros is reinstalled with the new config.
                    {
                      match = "taildevourer.com";
                      name = "taildevourer.com";
                      identityFile = "~/.ssh/taildevourer";
                      user = "blank";
                    }

                    {
                      match = "gitlab.jyu.fi";
                      name = "gitlab.jyu.fi";
                      identityFile = "~/.ssh/gitlab";
                      user = "aapotska";
                    }
                  ];
                })
              ];
            };
          };
        };

        virtualisation.vmVariant = {config, ...}: {
          users = {
            users = {
              ${user} = {
                password = lib.mkIf (!config.core.sops.enable) "test";
              };
            };
          };
        };

        # NOTE: This is required for zsh's autocompletions to work.
        # FIXME: Move this else where?
        environment.pathsToLink = ["/share/zsh"];
      };

      "${user}Greeter" = {
        lib,
        pkgs,
        config,
        ...
      }: let
        packages = self.packages.${pkgs.stdenv.hostPlatform.system};

        niri = packages.niri.override {
          outputs = config.core.host.outputs;
          audio = builtins.elem "audio" config.core.host.features;
          brightness = builtins.elem "brightness" config.core.host.features;
          terminal = "${lib.getExe packages.ghostty}";
          launcher = "${lib.getExe packages.anyrun}";

          screenshots = {
            path = "~/Pictures/Screenshots/";
            format = "screenshot_%Y-%m-%d_%Hh%Mm%Ss.png";
          };
        };
      in {
        features = {
          greeter = {
            users.${user} = let
              niri-session = pkgs.writeShellScript "niri-session" ''
                if systemctl --user -q is-active niri.service; then
                  systemctl --user stop niri.service
                fi

                exec ${lib.getExe' niri "niri-session"}
              '';
            in "${niri-session}";
          };
        };

        systemd.packages = [niri];
        xdg = {
          portal = {
            configPackages = [niri];
          };
        };
      };

      "${user}Persistent" = {
        imports = map (m: m user) (with self.userModules; [
          librewolfPersistent
          steamPersistent
          audioPersistent
          zshPersistent
        ]);

        preservation = {
          preserveAt."/persistent" = {
            users.${user} = {
              directories = [
                "Nix"
                "Projects"
                "Nextcloud"
                "Downloads"
                "Pictures"
                ".local/share/keyrings"
                ".local/share/Nextcloud"
                {
                  directory = ".ssh";
                  mode = "0700";
                }
              ];
            };
          };
        };
      };
    };
  };
}
