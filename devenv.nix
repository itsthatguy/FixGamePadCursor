{ pkgs, lib, config, inputs, ... }:

{
  # https://devenv.sh/packages/
  packages = with pkgs; [
    git
    just
    zip
    stylua
    lua-language-server
    # The client runs Lua 5.1: luacheck and the interpreter match it, so a
    # stub harness (`lua tests/...`) behaves like the game.
    lua51Packages.luacheck
    lua5_1
  ];

  # https://devenv.sh/tests/
  enterTest = ''
    just check
  '';

  # See full reference at https://devenv.sh/reference/options/
}
