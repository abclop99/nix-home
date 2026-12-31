{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  options.modules.editor.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable editor configuration.";
  };

  config = lib.mkIf config.modules.editor.enable {
    programs.helix = {
      enable = lib.mkDefault true;
      defaultEditor = lib.mkDefault true;
      package = lib.mkDefault inputs.helix.packages.${pkgs.stdenv.hostPlatform.system}.default;
      settings = {
        # Pick from the host terminal's light/dark report (mode 2031); fall
        # back to Frappe when the terminal reports no preference.
        theme = {
          dark = "catppuccin_frappe";
          light = "catppuccin_latte";
          fallback = "catppuccin_frappe";
        };
        editor = {
          line-number = "relative";
          cursorline = true;
          cursorcolumn = true;
          rulers = [ 80 ];
          text-width = 80;
          bufferline = "multiple";
          cursor-shape = {
            insert = "bar";
            normal = "block";
            select = "underline";
          };
          indent-guides.render = true;
          whitespace.render = {
            nbsp = "all";
          };
          soft-wrap.enable = true;
          lsp.display-messages = true;
          statusline.left = [
            "mode"
            "spinner"
            "version-control"
            "file-name"
          ];
        };
        keys = {
          normal.X = [
            "extend_line_up"
            "extend_to_line_bounds"
          ];
          select.X = [
            "extend_line_up"
            "extend_to_line_bounds"
          ];
        };
      };
      languages = {
        language-server = {
          bash-language-server = {
            command = "${pkgs.bash-language-server}/bin/bash-language-server";
          };
          fish-lsp.command = "${pkgs.fish-lsp}/bin/fish-lsp";
          markdown-oxide.command = "${pkgs.markdown-oxide}/bin/markdown-oxide";
          pyright = {
            command = "${pkgs.pyright}/bin/pyright-langserver";
            args = [ "--stdio" ];
          };
          nil.command = "${pkgs.nil}/bin/nil";
          svlint.command = "${pkgs.svlint}/bin/svlint";
          svls.command = "${pkgs.svls}/bin/svls";
        };
        language = [
          {
            name = "default";
            scope = "source.default";
            roots = [ ];
            file-types = [ "*" ];
            indent = {
              tab-width = 8;
              unit = "\t";
            };
            text-width = 80;
            rulers = [ 80 ];
            soft-wrap.wrap-at-text-width = true;
          }
          {
            name = "markdown";
            formatter = {
              command = "${pkgs.prettier}/bin/prettier";
              args = [
                "--parser"
                "markdown"
                "--prose-wrap"
                "always"
                "--stdin-filename"
                "%{buffer_name}"
              ];
            };
          }
          {
            name = "nix";
            formatter = {
              command = "${pkgs.nixfmt}/bin/nixfmt";
              args = [
                "-"
              ];
            };
          }
          {
            name = "python";
            language-servers = [
              "ty"
              "ruff"
              "jedi"
              "pylsp"
              "pyright"
              "basedpyright"
            ];
          }
          {
            name = "verilog";
            auto-format = true;
            language-servers = [
              "svlangserver"
              "svlint"
              "svls"
            ];
          }
        ];
      };
    };
  };
}
