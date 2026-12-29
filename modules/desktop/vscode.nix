{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.modules.vscode.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable VS Code configuration.";
  };

  config = lib.mkIf config.modules.vscode.enable {
    programs.vscode = {
      enable = true;
      profiles.default = {
        extensions = with pkgs.vscode-extensions; [
          ms-vscode-remote.remote-ssh

          catppuccin.catppuccin-vsc
          catppuccin.catppuccin-vsc-icons

          ms-python.python
          ms-pyright.pyright

          ms-toolsai.jupyter
          ms-toolsai.jupyter-renderers

          rust-lang.rust-analyzer

          gruntfuggly.todo-tree
        ];
      };
    };
  };
}
