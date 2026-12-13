{self, ...}: {
  perSystem = {
    lib,
    pkgs,
    ...
  }: {
    packages.delta = lib.makeOverridable (module: let
      cfg = self.lib.evalConfig pkgs self.configOptions.delta module;

      configFile = pkgs.writeTextFile {
        name = "config";
        text = lib.generators.toGitINI (
          lib.filterAttrs (_: section: section != {}) (
            lib.mapAttrs (_: lib.filterAttrs (_: value: value != null)) {
              inherit (cfg) delta;
            }
          )
        );
        checkPhase = ''
          ${lib.getExe pkgs.git} config --file $target --list > /dev/null
          ${lib.getExe pkgs.delta} --config $target --show-config > /dev/null
        '';
      };

      configDir = pkgs.linkFarm "delta-config" [
        {
          name = "git/config";
          path = configFile;
        }
      ];
    in (pkgs.symlinkJoin {
      name = "delta";
      paths = [pkgs.delta];
      buildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/delta \
          --add-flag tui \
          --set XDG_CONFIG_HOME ${configDir}
      '';

      meta = {
        mainProgram = "delta";
      };
    })) {};
  };

  flake = {
    configOptions.delta = {lib, ...}: {
      options = {
        delta = {
          file-modified-label = lib.mkOption {
            type = lib.types.nonEmptyStr;
            default = "changed";
            readOnly = true;
          };

          hunk-header-style = lib.mkOption {
            type = lib.types.nonEmptyStr;
            default = "omit";
            readOnly = true;
          };

          side-by-side = lib.mkOption {
            type = lib.types.bool;
            default = false;
            readOnly = true;
            description = ''
              Whether or not to show changes side by side.
            '';
          };

          navigate =
            lib.mkEnableOption ''
              Whether or not to enable navigation
            ''
            // {
              default = true;
              readOnly = true;
            };

          line-numbers =
            lib.mkEnableOption ''
              Whether or not to enable line numbers
            ''
            // {
              default = true;
              readOnly = true;
            };

          bind = lib.mkOption {
            type = lib.types.listOf lib.types.nonEmptyStr;
            default = [
              "root.show-or-unfold l"
              "root.show-or-unfold right"
              "root.fold-or-back h"
              "root.fold-or-back left"
              "root.search-backward ?"
              "root.help-menu g+h"
              "root.log-menu g+l"
            ];
            description = "Delta TUI keybindings in `menu.action key` form.";
          };
        };
      };
    };
  };
}
