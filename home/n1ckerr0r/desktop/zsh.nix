{ pkgs, ... }:

{
  home.packages = with pkgs; [
    gh
    oh-my-zsh
    zsh-autosuggestions
    zsh-syntax-highlighting
  ];

  # Expose the plugin explicitly: profile environments do not always link
  # oh-my-zsh's share directory into the user profile.
  xdg.configFile."zsh-git-plugin.zsh".source =
    "${pkgs.oh-my-zsh}/share/oh-my-zsh/plugins/git/git.plugin.zsh";
}
