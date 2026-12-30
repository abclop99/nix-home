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
      enable = lib.mkDefault true;

      settings = {
        init.defaultBranch = "main";
        push.autoSetupRemote = true;
      };
    };

    programs.delta = {
      enable = lib.mkDefault true;
      enableGitIntegration = lib.mkDefault true;
    };

    home.packages = [ pkgs.gitmoji-cli ];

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
      enable = lib.mkDefault true;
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
