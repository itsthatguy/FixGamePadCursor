-- FixGamePadCursor settings panel, under Options -> AddOns. It is reached from
-- the addon compartment (the addons dropdown on the minimap; the TOC's
-- AddonCompartmentFunc points here), from the minimap button (Minimap.lua) and
-- from /fgc config. Every control is the same switch as its slash command.

local _, ns = ...

local INDENT = 16
local WRAP = 560
local WINDOWS = { 2, 4, 6, 10 }

local panel, category
local enabledBox, watchBox, statusText
local windowButtons = {}

local function Refresh()
  if not panel then
    return
  end
  local s = ns.Status()
  enabledBox:SetChecked(s.enabled)
  watchBox:SetChecked(s.watching)
  for _, button in ipairs(windowButtons) do
    button:SetChecked(button.seconds == s.window)
  end
  statusText:SetText(
    ("Delay right now: %s ms. Quick mouse look for %s seconds after autorun."):format(s.delay, s.window)
  )
end
ns.RefreshOptions = Refresh

local function AddCheck(parent, anchor, offset, label, desc, onClick)
  local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  box:SetSize(26, 26)
  box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offset)
  box:SetScript("OnClick", function(self)
    onClick(self:GetChecked() and true or false)
  end)

  local name = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  name:SetPoint("LEFT", box, "RIGHT", 4, 0)
  name:SetText(label)

  local text = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  text:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 30, 0)
  text:SetWidth(WRAP - 30)
  text:SetJustifyH("LEFT")
  text:SetText(desc)
  return box, text
end

function ns.BuildOptions()
  if panel or not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
    return
  end

  -- Parentless, with `.name` set, is the shape the Settings API expects.
  panel = CreateFrame("Frame")
  panel.name = "FixGamePadCursor"

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", INDENT, -16)
  title:SetText("FixGamePadCursor")

  local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  note:SetWidth(WRAP)
  note:SetJustifyH("LEFT")
  note:SetText(
    "For keypads with an analog stick that the game treats as a gamepad. "
      .. "Moving with the stick no longer snaps the mouse cursor to the middle of the screen."
  )

  local desc
  enabledBox, desc = AddCheck(
    panel,
    note,
    -14,
    "Keep the cursor",
    "Keeps the game's mouse/gamepad handover delay long, so the stick does not take the cursor. "
      .. "Your own delay is put back when this is off, and at logout.",
    ns.SetEnabled
  )

  local windowLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  windowLabel:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", -30, -18)
  windowLabel:SetText("Seconds of quick mouse look after autorun")

  local last
  for _, seconds in ipairs(WINDOWS) do
    local button = CreateFrame("CheckButton", nil, panel, "UIRadioButtonTemplate")
    if last then
      button:SetPoint("LEFT", last, "RIGHT", 60, 0)
    else
      button:SetPoint("TOPLEFT", windowLabel, "BOTTOMLEFT", 4, -8)
    end
    button.seconds = seconds
    button:SetScript("OnClick", function()
      ns.SetWindow(seconds)
    end)
    local text = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", button, "RIGHT", 4, 0)
    text:SetText(tostring(seconds))
    table.insert(windowButtons, button)
    last = button
  end

  local windowDesc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  windowDesc:SetPoint("TOPLEFT", windowLabel, "BOTTOMLEFT", 0, -34)
  windowDesc:SetWidth(WRAP)
  windowDesc:SetJustifyH("LEFT")
  windowDesc:SetText(
    "After you press autorun, or let go of the stick with right mouse held, "
      .. "right mouse turns your character at once for this long. "
      .. "Pushing the stick again ends it early. /fgc window <seconds> sets any other value."
  )

  watchBox = AddCheck(
    panel,
    windowDesc,
    -14,
    "Print changes in chat",
    "Prints a line each time the delay changes, to see what the addon is doing. Not saved.",
    ns.SetWatching
  )

  statusText = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  statusText:SetPoint("BOTTOMLEFT", INDENT, 16)

  panel:SetScript("OnShow", Refresh)
  Refresh()

  category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if category and Settings.OpenToCategory then
    -- OpenToCategory takes the ID in some builds and the category in others.
    local id = category.GetID and category:GetID()
    if (id and pcall(Settings.OpenToCategory, id)) or pcall(Settings.OpenToCategory, category) then
      return
    end
  end
  ns.Print("no settings panel on this client; use /fgc")
end

-- Named in the TOC's AddonCompartmentFunc lines.
function FixGamePadCursor_OnAddonCompartmentClick()
  ns.OpenOptions()
end

function FixGamePadCursor_OnAddonCompartmentEnter(_, menuButton)
  GameTooltip:SetOwner(menuButton or UIParent, "ANCHOR_LEFT")
  GameTooltip:SetText("FixGamePadCursor", 1, 0.82, 0)
  GameTooltip:AddLine("Click to open settings", 1, 1, 1)
  GameTooltip:Show()
end

function FixGamePadCursor_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
