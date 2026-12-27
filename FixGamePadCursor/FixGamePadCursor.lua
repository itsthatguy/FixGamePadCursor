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
-- So the delay is kept long, and a quick right-mouse look is allowed for a few
-- seconds at the two moments it is wanted: after autorun is pressed, and when the
-- stick is let go while right mouse is held (moving on with both mouse buttons).
-- In that window the delay is short only while right mouse is held, and it stays
-- short for as long as it is held.
--
-- Three details, all found by testing in game:
--   * Going short while the stick is held, or at the moment it is let go, still
--     hands the cursor to the stick. After an autorun press the delay goes short
--     only once the stick has been free for SETTLE seconds. The same wait applies
--     when the stick is let go with right mouse held.
--   * While the delay is short, a new push of the stick would take the cursor,
--     so that push ends the short window at once.
--   * That is one frame too late when the mouse is still: with the cursor on an
--     item, the push took it before the delay was long again. So the delay is
--     never short while the cursor is free, only during a right-mouse look.
--
-- The player's own delay is put back at logout and when the addon is switched
-- off, so removing the addon leaves nothing behind.
--
--   /fgc                  status
--   /fgc on | off         switch the fix
--   /fgc window <seconds> how long right mouse may shorten the delay after autorun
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
local phase -- "waiting" for the stick to be let go, or "open" while right mouse may shorten the delay
local waitUntil = 0
local freeSince
local openUntil = 0
local heldInLook = false -- the stick was held during the current right-mouse look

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

local function OpenWindow(why)
  phase = "open"
  openUntil = GetTime() + db.window
  if IsMouselooking() then
    Set(SHORT_MS, why)
  else
    Note("%s: the delay goes short while right mouse is held", why)
  end
end

-- Runs every frame while the fix is on. The stick is only read while it matters:
-- during a right-mouse look, and between a trigger and the end of its window.
local function WatchStick()
  local looking = IsMouselooking()
  if not phase and not looking then
    heldInLook = false
    return
  end
  local held = StickHeld()
  local now = GetTime()
  if phase == "waiting" then
    if held then
      freeSince = nil
      if now > waitUntil then
        phase = nil
      end
    elseif not freeSince then
      freeSince = now
    elseif now - freeSince >= SETTLE then
      OpenWindow("stick free")
    end
  elseif phase == "open" then
    if held then
      phase = nil
      Set(LONG_MS, "stick pushed again")
    elseif now >= openUntil and not looking then
      phase = nil
      if wanted ~= LONG_MS then
        Set(LONG_MS, "window over")
      end
    elseif looking and wanted ~= SHORT_MS then
      Set(SHORT_MS, "right mouse held")
    elseif not looking and wanted ~= LONG_MS then
      -- The cursor is back: a stick push must not find the delay short.
      Set(LONG_MS, "right mouse let go")
    end
  elseif not held and heldInLook then
    -- Let go of the stick with right mouse still held: the mouse should turn now.
    phase = "waiting"
    freeSince = now
    waitUntil = now + WAIT_FOR_RELEASE
    Note("stick let go with right mouse held")
  end
  heldInLook = looking and held
end

local function OnAutoRun()
  if not (db and db.enabled) then
    return
  end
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
    OpenWindow("autorun on, stick free")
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
  phase = nil
  frame:SetScript("OnUpdate", nil)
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
    frame:SetScript("OnUpdate", WatchStick)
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
    if ns.BuildMinimapButton then
      ns.BuildMinimapButton()
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    if db.enabled then
      original = original or ReadOriginal()
      Set(LONG_MS, "entering world")
      self:SetScript("OnUpdate", WatchStick)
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
