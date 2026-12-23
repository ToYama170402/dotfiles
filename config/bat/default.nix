{ config, ... }:
{
  home.file."bat" = {
    enable = true;
    source = ../bat;
    target = "${config.xdg.configHome}/bat";
    recursive = true;
  };
}
