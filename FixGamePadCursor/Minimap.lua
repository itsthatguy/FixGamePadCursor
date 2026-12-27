-- FixGamePadCursor minimap button: a click opens the settings panel.
--
-- LibDBIcon draws and drags the button and keeps its place in
-- FixGamePadCursorDB.minimap, so minimap button collectors treat it like any
-- other. Built once FixGamePadCursorDB is in (ADDON_LOADED calls
-- ns.BuildMinimapButton).

local ADDON, ns = ...

function ns.BuildMinimapButton()
  local ldb = LibStub("LibDataBroker-1.1", true)
  local icon = LibStub("LibDBIcon-1.0", true)
  if not (ldb and icon) or icon:IsRegistered(ADDON) then
    return
  end

  ns.db.minimap = ns.db.minimap or {}

  local launcher = ldb:NewDataObject(ADDON, {
    type = "launcher",
    icon = "Interface\\AddOns\\FixGamePadCursor\\Media\\Icon.png",
    OnClick = function()
      ns.OpenOptions()
    end,
    OnTooltipShow = function(tooltip)
      tooltip:AddLine(ADDON, 1, 0.82, 0)
      tooltip:AddLine("Click to open settings", 1, 1, 1)
      tooltip:AddLine("Drag to move", 0.7, 0.7, 0.7)
    end,
  })
  icon:Register(ADDON, launcher, ns.db.minimap)
end
