{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.modules.git.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable Git-related configuration.";
  };

  config = lib.mkIf config.modules.git.enable {
    programs.git = {
      enable = true;

      settings = {
        init.defaultBranch = "main";
        push.autoSetupRemote = true;
        safe.directory = "/persist/etc/nixos";
      };
    };

    programs.delta = {
      enable = true;
      enableGitIntegration = true;
    };

    xdg.configFile."gitmoji-nodejs/config.json".text = (
      builtins.toJSON {
        autoAdd = false;
        emojiFormat = "emoji";
        scopePrompt = true;
        messagePrompt = false;
        capitalizeTitle = true;
      }
    );

    programs.gh = {
      enable = true;
      settings = {
        git_protocol = "ssh";
      };
      extensions = with pkgs; [
        gh-eco
        gh-markdown-preview
        gh-notify
      ];
    };
  };
}
