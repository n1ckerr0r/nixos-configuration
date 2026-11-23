{ pkgs, ... }:

{
  home.packages = with pkgs; [
    gh
    oh-my-zsh
    zsh-autosuggestions
    zsh-syntax-highlighting
  ];
}
