{ ... }:
{
  home.username = "user";
  home.homeDirectory = "/home/user";
  home.stateVersion = "23.11";

  modules.flake.path = "/home/user/.config/home-manager/private";
  modules.flake.output = "default";

  services.darkman.settings = {
    usegeoclue = true;
  };
}
