-- The client runs Lua 5.1 with WoW's API in the global table.
std = "lua51"
max_line_length = 120
exclude_files = { ".ref/**", ".devenv/**", ".direnv/**", "dist/**", "FixGamePadCursor/Libs/**" }

-- Globals this addon owns. Setting anything else is a leaked global (W111),
-- which is the bug worth catching: addons share one global table.
globals = {
  "FixGamePadCursorDB",
  "SLASH_FIXGAMEPADCURSOR1",
  "SLASH_FIXGAMEPADCURSOR2",
  "FixGamePadCursor_OnAddonCompartmentClick",
  "FixGamePadCursor_OnAddonCompartmentEnter",
  "FixGamePadCursor_OnAddonCompartmentLeave",
  -- WoW tables that addons are meant to write into.
  "SlashCmdList",
  "StaticPopupDialogs",
}

ignore = {
  -- Reading an undefined global: the WoW API is thousands of names and
  -- luacheck has no list of them. `just types` (LuaLS) checks those against
  -- the Forever UI source instead.
  "113",
  "212/self",
}
