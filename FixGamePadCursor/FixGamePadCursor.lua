-- FixGamePadCursor
-- Moving with an analog keypad stick no longer snaps the mouse cursor to the middle of the screen.
--
-- The client treats a keypad's analog stick (Razer Tartarus, Azeron, HORI) as a
-- gamepad. GamePadOverlapMouseMs is how long it waits before handing control
-- between mouse and gamepad:
--   * short: a still mouse (hovering an item, holding right mouse to look)
--     loses control to the held stick, and the cursor jumps to screen centre;
--   * long: no snap, and the stick still turns. But right after autorun starts,
--     right mouse only turns the camera until the delay has passed.
-- So the delay is kept long, and goes short for a few seconds after autorun is
-- pressed, which is when a quick right-mouse look is wanted.
--
-- Two details, both found by testing in game:
--   * Going short while the stick is held, or at the moment it is let go, still
--     hands the cursor to the stick. After an autorun press the delay goes short
--     only once the stick has been free for SETTLE seconds.
--   * While the delay is short, a new push of the stick would take the cursor,
--     so that push ends the short window at once.
--
-- The player's own delay is put back at logout and when the addon is switched
-- off, so removing the addon leaves nothing behind.
--
--   /fgc                  status
--   /fgc on | off         switch the fix
--   /fgc window <seconds> how long the delay stays short after autorun
--   /fgc watch            print each change of the delay
--   /fgc config           open the settings panel

local ADDON, ns = ...

local CVAR = "GamePadOverlapMouseMs"
local LONG_MS = "600000"
local SHORT_MS = "100"
local DEFAULT_WINDOW = 4
local SETTLE = 0.3 -- seconds the stick must be free before the delay goes short
local WAIT_FOR_RELEASE = 15 -- seconds an autorun press waits for the stick to be let go
local STICK_HELD = 0.2 -- stick deflection, 0 to 1, that counts as held

local db -- FixGamePadCursorDB, once ADDON_LOADED has run
local frame = CreateFrame("Frame")
local watching = false
local wanted -- the delay the addon wants right now, nil while it is off
local original -- the player's own delay
local windowId = 0
local phase -- "waiting" for the stick to be let go, or "open" while the delay is short
local waitUntil = 0
local freeSince

local function Print(fmt, ...)
  DEFAULT_CHAT_FRAME:AddMessage("|cffd4a017FixGamePadCursor|r " .. fmt:format(...))
end
ns.Print = Print

local function Note(fmt, ...)
  if watching then
    Print(fmt, ...)
  end
end

local function Apply()
  if not wanted or C_CVar.GetCVar(CVAR) == wanted then
    return
  end
  pcall(C_CVar.SetCVar, CVAR, wanted)
  if C_CVar.GetCVar(CVAR) ~= wanted then
    -- refused, most likely by combat; try again when it ends
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    Note("the client refused delay %s ms, retrying after combat", wanted)
  end
end

local function Set(value, why)
  wanted = value
  Apply()
  Note("delay %s ms (%s)", C_CVar.GetCVar(CVAR) or "?", why)
end

local function StickHeld()
  local id = C_GamePad.GetActiveDeviceID()
  local state = id and C_GamePad.GetDeviceMappedState(id)
  for _, stick in ipairs(state and state.sticks or {}) do
    if (stick.len or 0) > STICK_HELD then
      return true
    end
  end
  return false
end

local function Stop()
  phase = nil
  frame:SetScript("OnUpdate", nil)
end

local function OpenWindow()
  windowId = windowId + 1
  local mine = windowId
  phase = "open"
  Set(SHORT_MS, "autorun on, stick free")
  C_Timer.After(db.window, function()
    if mine == windowId and phase == "open" then
      Stop()
      Set(LONG_MS, "autorun window over")
    end
  end)
end

-- Runs every frame, but only between an autorun press and the end of its window.
local function WatchStick()
  local held = StickHeld()
  if phase == "waiting" then
    local now = GetTime()
    if held then
      freeSince = nil
      if now > waitUntil then
        Stop()
      end
    elseif not freeSince then
      freeSince = now
    elseif now - freeSince >= SETTLE then
      OpenWindow()
    end
  elseif held then
    Stop()
    windowId = windowId + 1
    Set(LONG_MS, "stick pushed again")
  end
end

local function OnAutoRun()
  if not (db and db.enabled) then
    return
  end
  windowId = windowId + 1
  frame:SetScript("OnUpdate", WatchStick)
  if StickHeld() then
    phase = "waiting"
    freeSince = nil
    waitUntil = GetTime() + WAIT_FOR_RELEASE
    if wanted ~= LONG_MS then
      Set(LONG_MS, "autorun pressed, stick held")
    else
      Note("autorun pressed, waiting for the stick to be let go")
    end
  else
    OpenWindow()
  end
end

-- The player's own delay: what the CVar holds before the addon touches it. If it
-- holds one of ours (the client went down before logout could put it back), fall
-- back to the client's default.
local function ReadOriginal()
  local value = C_CVar.GetCVar(CVAR)
  if not value or value == LONG_MS or value == SHORT_MS then
    value = C_CVar.GetCVarDefault(CVAR) or "2000"
  end
  return value
end

local function PutBack(why)
  windowId = windowId + 1
  Stop()
  if original then
    Set(original, why)
  end
  wanted = nil
end

function ns.SetEnabled(on)
  db.enabled = on and true or false
  if db.enabled then
    original = original or ReadOriginal()
    Set(LONG_MS, "fix on")
  else
    PutBack("fix off, your own value")
    original = nil
  end
  if ns.RefreshOptions then
    ns.RefreshOptions()
  end
end

function ns.SetWindow(seconds)
  db.window = math.max(0, math.min(60, seconds))
  if ns.RefreshOptions then
    ns.RefreshOptions()
  end
end

function ns.SetWatching(on)
  watching = on and true or false
  if ns.RefreshOptions then
    ns.RefreshOptions()
  end
end

function ns.Status()
  return {
    enabled = db.enabled,
    window = db.window,
    watching = watching,
    delay = C_CVar.GetCVar(CVAR) or "?",
    original = original,
  }
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
  if event == "ADDON_LOADED" then
    if name ~= ADDON then
      return
    end
    self:UnregisterEvent("ADDON_LOADED")
    FixGamePadCursorDB = FixGamePadCursorDB or {}
    db = FixGamePadCursorDB
    if db.enabled == nil then
      db.enabled = true
    end
    db.window = tonumber(db.window) or DEFAULT_WINDOW
    ns.db = db

    hooksecurefunc("ToggleAutoRun", OnAutoRun)
    hooksecurefunc("StartAutoRun", OnAutoRun)
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("PLAYER_LOGOUT")
    if ns.BuildOptions then
      ns.BuildOptions()
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    if db.enabled then
      original = original or ReadOriginal()
      Set(LONG_MS, "entering world")
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    Apply()
  elseif event == "PLAYER_LOGOUT" then
    -- The client saves CVars at logout and /reload: leave the player's own value there.
    if db.enabled then
      PutBack("logging out")
    end
  end
end)

SLASH_FIXGAMEPADCURSOR1 = "/fgc"
SLASH_FIXGAMEPADCURSOR2 = "/fixgamepadcursor"
SlashCmdList.FIXGAMEPADCURSOR = function(msg)
  local cmd, arg = msg:lower():match("^%s*(%S*)%s*(%S*)")
  if cmd == "on" or cmd == "off" then
    ns.SetEnabled(cmd == "on")
  elseif cmd == "window" and tonumber(arg) then
    ns.SetWindow(tonumber(arg))
  elseif cmd == "watch" then
    ns.SetWatching(not watching)
  elseif cmd == "config" then
    ns.OpenOptions()
    return
  elseif cmd ~= "" then
    Print("/fgc | /fgc on | off | /fgc window <seconds> | /fgc watch | /fgc config")
    return
  end
  local s = ns.Status()
  Print(
    "v%s: %s, delay now %s ms, short for %.1f s after autorun, watch %s",
    C_AddOns.GetAddOnMetadata(ADDON, "Version"),
    s.enabled and "|cff33ff33on|r" or "|cff888888off|r",
    s.delay,
    s.window,
    s.watching and "on" or "off"
  )
end
