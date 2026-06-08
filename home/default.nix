{
  imports = [
    ./languages
    ./editors
    ./cli-tools.nix
  ];

  programs.home-manager.enable = true;

  home.sessionVariables = {
    EDITOR = "nvim";
  };
}
