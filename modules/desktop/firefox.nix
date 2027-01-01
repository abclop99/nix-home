{
  config,
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf config.programs.firefox.enable {
    modules.gtkSchemas.enable = lib.mkDefault true;

    # Firefox
    programs.firefox = {
      # 26.05 moved configPath to XDG; pin the pre-26.05 path to keep the existing profile.
      configPath = ".mozilla/firefox";

      # Ctrl+W closes a tab; repoint it at delete-previous-word in chrome. No
      # pref or policy controls it, and reserved="true" prevents extensions
      # seeing the key, so patch key_close and menu_close through
      # extraPrefs/extraAutoConfig.
      #
      # sandbox_enabled=false is insurance: nixpkgs builds the unsandboxed
      # "default" channel, so the script already has the system principal, but
      # a channel change must not silently remove the chrome APIs it needs.
      #
      # The DOMContentLoaded listener tests ev.target and self-removes instead
      # of using `{ once: true }`: an in-process about:blank subframe fires
      # first and would spend `once` before browser.xhtml loads. Strip
      # key_close's `command` before adding the listener, because a non-empty
      # command stops the event target chain being built; goDoCommand then
      # routes through the focused element's controller (URL bar, page fields).
      # Keep menu_close's command so File > Close Tab still works; only its
      # accelerator key goes.
      #
      # If a Firefox update breaks this, Ctrl+W most likely goes silent; errors
      # appear in the Browser Console (Ctrl+Shift+J).
      package = pkgs.firefox.override {
        extraAutoConfig = ''
          pref("general.config.sandbox_enabled", false);
        '';
        extraPrefs = ''
          try {
            Services.obs.addObserver(function (win) {
              win.addEventListener("DOMContentLoaded", function patch(ev) {
                if (ev.target !== win.document) {
                  return;
                }
                win.removeEventListener("DOMContentLoaded", patch);
                if (win.location.href !== "chrome://browser/content/browser.xhtml") {
                  return;
                }
                const key = win.document.getElementById("key_close");
                if (key) {
                  key.removeAttribute("command");
                  key.addEventListener("command", function () {
                    win.goDoCommand("cmd_deleteWordBackward");
                  });
                }
                win.document.getElementById("menu_close")?.removeAttribute("key");
              });
            }, "chrome-document-global-created");
          } catch (e) {
            Components.utils.reportError(e);
          }
        '';
      };

      profiles.default = {
        isDefault = true;

        extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
          # Basic UI
          multi-account-containers
          # tree-style-tab

          # TST add-ons
          copy-selected-tabs-to-clipboard
          move-unloaded-tabs-for-tst
          multiple-tab-handler
          tst-indent-line
          tst-lock-tree-collapsed
          tst-more-tree-commands
          tst-wheel-and-double

          # Theme
          theme-nord-polar-night

          # Privacy
          adnauseam
          decentraleyes
          facebook-container
          libredirect
          noscript
          privacy-badger
          temporary-containers

          # QOL
          auto-tab-discard
          darkreader
          dearrow
          qr-code-address-bar
          sponsorblock
          tridactyl # Vim-like interface for Firefox
          ublacklist
          unpaywall
          user-agent-string-switcher

          # Customization
          violentmonkey

          # Integration
          keepassxc-browser
        ];

        search = {
          default = "duckduckgo";
          privateDefault = "duckduckgo";
          force = true;

          engines = {
            "Nix Packages" = {
              urls = [
                {
                  template = "https://search.nixos.org/packages";
                  params = [
                    {
                      name = "type";
                      value = "packages";
                    }
                    {
                      name = "query";
                      value = "{searchTerms}";
                    }
                  ];
                }
              ];
              icon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
              definedAliases = [ "@np" ];
            };

            "NixOS Wiki" = {
              urls = [ { template = "https://nixos.wiki/index.php?search={searchTerms}"; } ];
              icon = "https://nixos.wiki/favicon.png";
              updateInterval = 24 * 60 * 60 * 1000; # Every day
              definedAliases = [ "@nw" ];
            };

            "MyNixOS" = {
              urls = [ { template = "https://mynixos.com/search?search={searchTerms}"; } ];
              icon = "https://mynixos.com/static/icons/nix-snowflake-white.svg";
              updateInterval = 24 * 60 * 60 * 1000; # Every day
              definedAliases = [ "@mynixos" ];
            };

            "Arch Wiki" = {
              urls = [ { template = "https://wiki.archlinux.org/index.php?search={searchTerms}"; } ];
              icon = "https://wiki.archlinux.org/favicon.ico";
              updateInterval = 24 * 60 * 60 * 1000; # Every day
              definedAliases = [ "@aw" ];
            };

            "Lib.rs" = {
              urls = [ { template = "https://lib.rs/search?q={searchTerms}"; } ];
              icon = "https://lib.rs/favicon.ico";
              updateInterval = 24 * 60 * 60 * 1000; # Every day
              definedAliases = [ "@rs" ];
            };

            ecosia = {
              urls = [ { template = "https://www.ecosia.org/search?q={searchTerms}"; } ];
              icon = "https://www.ecosia.org/static/icons/favicon.ico";
              updateInterval = 24 * 60 * 60 * 1000; # Every day
              definedAliases = [
                "@e"
                "@ecosia"
              ];
            };

            bing.metaData.alias = "@b";
            google.metaData.alias = "@g";
          };
        };

        settings = {
          # Extensions
          "extensions.activeThemeID" = pkgs.nur.repos.rycee.firefox-addons.theme-nord-polar-night.addonId;
          "extensions.webextensions.ExtensionStorageIDB.migrated.${pkgs.nur.repos.rycee.firefox-addons.keepassxc-browser.addonId}" =
            true;

          # For TST userChrome CSS
          "toolkit.legacyUserProfileCustomizations.stylesheets" = true; # Enable userChrome and userContent
          "layout.css.has-selector.enabled" = true; # For conditionally hiding tabs

          # Customization
          "browser.theme.content-theme" = 0;
          "browser.theme.toolbar-theme" = 0;
          "browser.toolbars.bookmarks.visibility" = "newtab";
          # No annoying sponsored/Pocket stuff
          "extensions.pocket.enabled" = false;
          "browser.newtabpage.activity-stream.showSponsored" = false;
          "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;

          # Use the out-of-process portal chooser; Firefox's in-process GTK3
          # chooser aborts when GTK's GSettings schemas are missing. See
          # GSETTINGS_SCHEMA_DIR in modules/desktop/gtk-schemas.nix. 1 = always.
          "widget.use-xdg-desktop-portal.file-picker" = 1;

          # Tracking protection
          "privacy.trackingprotection.enabled" = true;
          "privacy.trackingprotection.emailtracking.enabled" = true;
          "privacy.trackingprotection.socialtracking.enabled" = true;

          # Let Mozilla's f1tv webcompat intervention run despite RFP
          "privacy.resistFingerprinting.exemptedDomains" =
            "f1tv.formula1.com,account.formula1.com,login.formula1.com,formula1.com";
        };

        userChrome = ''
          /*
          Hide horizontal tabs at top of the window when TST visible
          https://github.com/piroor/treestyletab/wiki/Code-snippets-for-custom-style-rules#hide-horizontal-tabs-at-the-top-of-the-window-1349-1672-2147
          */
          html#main-window body:has(#sidebar-box[sidebarcommand=treestyletab_piro_sakura_ne_jp-sidebar-action][checked=true]) #TabsToolbar {
            visibility: collapse !important;
          }

          /*
          Auto show/hide theme
          Requires additional CSS in TST addon preferences
          https://github.com/piroor/treestyletab/wiki/Code-snippets-for-custom-style-rules#full-auto-showhide-theme
          */

          /* Hide main tabs toolbar */
          #main-window[tabsintitlebar="true"]:not([extradragspace="true"]) #TabsToolbar > .toolbar-items {
            opacity: 0;
            pointer-events: none;
          }
          #main-window:not([tabsintitlebar="true"]) #TabsToolbar {
            visibility: collapse !important;
          }

          /* Sidebar min and max width removal */
          #sidebar-box {
            max-width: none !important;
            min-width: 0px !important;
          }
          /* Hide splitter, when using Tree Style Tab. */
          #sidebar-box[sidebarcommand="treestyletab_piro_sakura_ne_jp-sidebar-action"] + #sidebar-splitter {
            display: none !important;
          }
          /* Hide sidebar header, when using Tree Style Tab. */
          #sidebar-box[sidebarcommand="treestyletab_piro_sakura_ne_jp-sidebar-action"] #sidebar-header {
            visibility: collapse;
          }

          /* Shrink sidebar until hovered, when using Tree Style Tab. */
          :root {
            --thin-tab-width: 4rem;
            --wide-tab-width: 25rem;
          }
          #sidebar-box:not([sidebarcommand="treestyletab_piro_sakura_ne_jp-sidebar-action"]) {
            min-width: var(--wide-tab-width) !important;
            max-width: none !important;
          }
          #sidebar-box[sidebarcommand="treestyletab_piro_sakura_ne_jp-sidebar-action"] {
            /* Firefox sets an inline padding-inline-start on the revamped sidebar */
            padding-inline-start: 0 !important;
            position: relative !important;
            transition: all 100ms !important;
            min-width: var(--thin-tab-width) !important;
            max-width: var(--thin-tab-width) !important;

            /* Dynamically compute z-index to be in front. !important because the
               revamped sidebar sets its own z-index on #sidebar-box, below the
               tabbox, and a chrome stylesheet's rule beats a plain userChrome one. */
            z-index: calc(var(--browser-area-z-index-tabbox) + 1) !important;
          }
          #sidebar-box[sidebarcommand="treestyletab_piro_sakura_ne_jp-sidebar-action"]:hover {
            transition: all 200ms !important;
            transition-delay: 0.2s !important;
            min-width: var(--wide-tab-width) !important;
            max-width: var(--wide-tab-width) !important;
            margin-right: calc((var(--wide-tab-width) - var(--thin-tab-width)) * -1) !important;
          }
        '';
        # userContent = "";
      };
    };
  };
}
