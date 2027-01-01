{self, ...}: {
  flake = {
    nixosConfigurations.ouroboros = self.lib.mkNixosSystem {
      modules = [
        self.nixosModules.ouroboros
        self.nixosModules.ouroborosHardware
      ];
    };

    nixosModules.ouroboros = {
      imports = with self.nixosModules; [
        networking
        ignoreLid
        sillysnake

        deploy-rs
        cloudflare-dyndns
        borg
        fail2ban
        openssh
        nginx
        authelia
        vaultwarden
        quantum
        # vikunja
      ];

      core = {
        host = {
          name = "ouroboros";
        };

        disko = {
          main = "nvme-Micron_2450_NVMe_256GB_23354360A24B";
        };
      };

      features = let
        domain = {
          base = "taildevourer.com";
        };
      in {
        cloudflare-dyndns = {
          domain = domain.base;
          acme = {
            email = "aapeli.saarelainen.76@gmail.com";
          };
        };

        borg = {
          repo = name: "ssh://u561700@u561700.your-storagebox.de:23/./${name}";

          environment = {
            BORG_RSH = "ssh -i /root/.ssh/hetzner -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes";
          };
        };

        nginx = {
          domain = domain.base;
        };

        authelia = {
          inherit domain;
          smtp = {
            address = "submission://smtp.gmail.com:587";
            username = "taildevourer.notify@gmail.com";
          };
        };

        vaultwarden = {
          inherit domain;
        };

        quantum = {
          inherit domain;
        };

        # vikunja = {
        #   inherit domain;
        # };

        deploy-rs = {
          authorizedKeys = [
            "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAI56riwbWzAxKUW6nzj1fib5uhZriUn1pxNmrupSbBwO8Bt1iDybGwWhb8bNbYppPuyvSCAlOxL50JmsVptQEunp8k2Xh+Nj/9GO1yu8iXzXqkmdRP4ONzUvxbZwbsqiWPNYW1qFHmZxew3ojg5ekLHhEWKqsCt7IX0lwuGGNw610N9wB/Q9MHDkbOIU6bCXgsaA8ZqxKR4R4GL+75dUnIyW93vnGJob5u6fPmFgdwSdE+W0GBcUXeaH7vMbgrZgPRHrg8Ghe1/jM83qYGrDBz2C6LRwfOUSZ7loWRFCjznOe4Ra/JwVTvJYU65btrnKHOnsmgxHgKe3lDyXXBiI6gGY9VonbSR7IaOBAM+8J4YwKZRfqBIZ5aSat3aROUboDJEb070TDkXxiWBZogkxizxwljEpxIkM6CIB9ApZpmQhte373IaYmvFYlRl9G0twqkqfqEPW10qWxqEx8NZr+gPsQ+fD0yFpCE0QZqhogNH95vMffdMMYlGMqdki+hxU480b7goi/M2s/27trK4yr25+MIowaRRpjSlr+q+FAXjnOM1UXdGVz2YwAeNK6U7fSESv7MVmQ0NYg9+EZ9Omm4LjkOw+5l8K33r9ZgX/yizRB4RqTuLZ6Zn7sAWetLfAX+oOiGZHI9cKNySUuv79Pr5EHWjFWjyQG8eI1aAj7c54JMZ6fnMpV2UhX9x7vWeyXCwgRgOyJMpXTMsch8r6cvWVMS0v5PsnOAeE7zjhLQQXwjWxR/WgzEu20iVNbG94ZoL+VTc7aXHPvLQ2PcP/qKEEyhHn4pf+31XTtt3TaFLpI6zceY8qyALVXCWQq29qoY2zzE6B5HCreGggXyZZJh+jRurISAhqQg1wqk+hOSpxipqe4VsEMN5Fj5k3N0yVyNAUHyRaEYyPL+EELoZIn7T+pKd3gEbh3Ctq/Sh/5yY6VjqGNR6EzLqEupL1NcI4IhBRx/bJACUmpMJlaUpgU3wapRD9lsN9+Kb0RI0QFyVEbFBMSytcm5rMsT/Pn56Ppwaug0NEgPp56ETUE9iNCyCkJ6upVfiygmI884I52ULTQt4Pxwk41G+ujeoXJu1tkSkToctY9IIXadeZrHYNuJ+XwIoVprXaVANFEVvKC1SOUrsL5zZq9acrwUv6JAaTRTr2VYyMHFlyM3KsZ29ZsjK9nmqY51DvNDcXkF3u/zT1wle3lriBBvXQE1LbsvMM3XAU2ZFUMbdnx6WHPxDV+eQ83xbgPJHmqqGqNZi27lFI67GPjziNANGQB+jfOYy73ULB1FgJUPaj9PCB/vyklwlaGtq8kh6GJs0LCi1/3+sSGI19p93s0BkWgrEP7tj5XALTXOVGV2ydgnwX2nRl8uNMSYqMU48BY2ytzSEHawd32hiT6688p+2TDvNc2zfNTzILhSe7AKUIePkPWEJGKyxX8J1YbL1nghVpR6Tg8BhyiTTO2wx9ZfQ7ENGS1Kga22ixwbNvyuyaBFHaAim2Q/xomKLahHB2OArNISTPsLvz3RnFlG8TQ97hdCt+NtRTND8pjOO89spiuJMfhzA3UzeG28qY4bgjzorRvj5iaaLcCw4gdUrrZd31LLvxVk6QsFNZFRspr5l912HwwMbOI6v9oZRScwEpJpXeBKKIJEJyt2X4j5iqO/8ENmhyCLNllExzSwj35RvWvrrNsQQzZ569l07ZiEOApicHj2/lTrzn2FfCc6YjfRYutXSqgYyDyZpKMn38X46FM6TYT2NylJljnAl/K5uwFjZXzXbQsxFTXh5Dc0ivY2GUFv6sNfHLx hermes"
          ];
        };

        openssh = {
          users = {
            sillysnake = {
              authorizedKeys = [
                "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA2i0AliK3oeiE/3Ns/8Jl9YHotlCWq4f/EGV/MM2WO3hEfihRucJEYRnhsd14bzhnglyy9A/UAfDGBWT/c94G1fG8HF9KOkdUbIeDSd10lbvnc5tLZaQUQhf5gIWH1wLmTK6MPtW1MVQ3zShZ9ZSCqEMIVH0Oge4nvmjVbF9qM0AXb8XDRU5SWVBlIgFewJ8Xzb3OK/DDCXODvVKAOr1FO9pF9/Uk53lANHezmqmxYs4l43i9j7SFIOIo9uMKPM9k7wFSx5o1tO95i8vYWgWP8UKerJsfD+qJWMkOtEvNo1k6JtpbDxmEcI7sgMi3fXVsnAZPZDTz4LFICwObVytxcKCqE7t1KIFOw4DauMRqbPx3i8qj+FJ1gv/CBmPuCN2PozjqXpPkKe1dgEI6vkl4NsbNeWNzgbN331XZrrx71uWKO/9Khm+7ySKQ87xRiYWCALdzhwOKonrjrjQQqbrTnIL8RbZbZIn/VtNdx6zpo+H/+7Mut1Mlg19ifxwPO3xNyIIhPKnV3Gu3EzmHF/F5Egt690Msoavyp6JEeFuiQ62ABzge7nkgDkJ3btMs5JRiHDh7m3pgO9ghKkyQV7kN1NwGGp4+FGxaMosQMMw9TLlZRGKYqAihsgjcEQSotDK0kLcn8QjT2qFAr3/NhY2DGHp/f5Aehjj8DcjEn9oF7JhNFwmla1Bfu0WzJ4riV+ma1QLx/bCeyv0GGUKecLFApRGujErt4Q5xp7OE2ukurENrrZjvIeun9YDaQ2wbqk8ivoBKS/L8KSXUPBMFSspuFi2/JhLHQManIQH70FDDt9ZPjc9fQW/11ikZG9IezPP29NS904k//s5K1SNVA7LKVZaU386f5eOxWtff7Z5/+18HuIkIxcl2NHwivurmecfy8zg1Hf/EV+o4aju+3t/n+H4xOW6AhDb6d1raONz6RUVbz6LBGVe3D7Luyec3p43HlGS30g4+SLKXn82u0+9W/B8aq/CYBBV5OdpfogXLw270aYdh2EmcnDOO6nWv/OsX1OkkOHIcDCBN94Pkf6MORoEuv3FW0aDsHyKE/VNKbJ6QT2QmIhTgBkjLPNYPcjezxDTnl9K+F55JyKefAcxHssp+leIJYXQGyDD5OiM0rQ3miiqHjeTVqLnDxFc4lTp9ex1tc/ipCjq3pDgZ8PuddgGeFgf8VMQBikJuAOsPedci3grh5zNh0ga2W0JmRF6mZYdWGLz8l4XgOykc74Rxx+B4X4J1RWfvr8cAqL7ShZN40fscAdreByTKj7DhJSw6cHdjFC4GE9RyW2LAU+r0Aa3CsXH4g4cK1DqptMFsyysnykvjE9apNCCqRSkKifdeDDpUTD4pfWvphDhkfD8E8+3LV95ygDtMhsSB7Afe0KJ3rySQsqi0yzf6Lpuly0kTle82/BISIyeKtCLswm6z2cwlEpB94eSHLplWv+F8M04hWfkiqhHVEamC9Y08nF4STR0ZWnbAkUQu4pql60+CxnNfZyDPjnLMGYvlVdc8FmYAEhakRsv6R0RzB/0NddHsnhCqUmYokaqeBtXXM9GuJUOu8C++S5QUvWmw072QlDuUFFpYcaLPp2/1jCzYXtiO6reHzczXCzibvKtmRkWlHGWt6Hf3ziver9Z51CMGy/c9pJuMNtt7SPxdtGtMuMpHPB4kiaRFhrueWWHzXEj7NSJ/HnxJlREC3JWo8UzGqGolnTuxgSpIhQl23hk2pHKOxkHw8jttir8lvcmlAMLQVLF72DmCI7VTgj++e5LTSGZ72gwdhvxQvJpu4Q9CjuCS hermes"
              ];
            };
          };

          banner = ''

             ██████╗ ██╗   ██╗██████╗  ██████╗ ██████╗  ██████╗ ██████╗  ██████╗ ███████╗
            ██╔═══██╗██║   ██║██╔══██╗██╔═══██╗██╔══██╗██╔═══██╗██╔══██╗██╔═══██╗██╔════╝
            ██║   ██║██║   ██║██████╔╝██║   ██║██████╔╝██║   ██║██████╔╝██║   ██║███████╗
            ██║   ██║██║   ██║██╔══██╗██║   ██║██╔══██╗██║   ██║██╔══██╗██║   ██║╚════██║
            ╚██████╔╝╚██████╔╝██║  ██║╚██████╔╝██████╔╝╚██████╔╝██║  ██║╚██████╔╝███████║
             ╚═════╝  ╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ╚═════╝  ╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ╚══════╝
                                       A private ssh service.
                                       Authorized users only,
                                             thank you.

          '';
        };
      };

      programs = {
        ssh = {
          knownHosts = {
            hetzner-storagebox = {
              hostNames = ["[u561700.your-storagebox.de]:23"];
              publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
            };
          };
        };
      };

      preservation = {
        preserveAt."/persistent" = {
          directories = [
            {
              directory = "/root/.ssh";
              user = "root";
              group = "root";
              mode = "0700";
            }
          ];
        };
      };

      virtualisation = {
        vmVariant = {
          assertions = [
            {
              assertion = false;
              message = ''
                Do not run build-vm on this host, it's not supported in server features.
                It would complicate the config wihtout actually giving any benifits.
              '';
            }
          ];
        };
      };
    };

    nixosModules.ouroborosHardware = {
      lib,
      config,
      modulesPath,
      ...
    }: {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot = {
        initrd = {
          availableKernelModules = ["xhci_pci" "ahci" "nvme"];
          kernelModules = [];
        };

        kernelModules = ["kvm-intel"];
        extraModulePackages = [];
      };

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware = {
        cpu = {
          intel = {
            updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
          };
        };
      };
    };
  };
}
