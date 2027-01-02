local addonName, addon = ...

-- Raid-only guard for Blizzard's stock death dialog.
--
-- StaticPopup buttons are shared by many Blizzard dialogs, and in the current
-- clients (checked in 12.1.7, 12.2.0 and Forever 1.60.1 sources) the DEATH
-- dialog itself calls Button1:SetEnabled() on EVERY frame. Disabling the
-- button from here therefore cannot hold: Blizzard turns it back on a frame
-- later, and each flip makes the dialog blank and rebuild its text.
--
-- DeathGuard does not change the button at all. While the lock is active it
-- lays its own mouse-blocking shade over Release Spirit. The button stays
-- visible, Blizzard-owned timers stay untouched, and nothing can leak into the
-- next dialog that reuses the same popup. The shade blocks mouse clicks; a
-- gamepad binding that clicks the button directly is not intercepted.

local DeathGuard = addon.DeathGuard or {}
addon.DeathGuard = DeathGuard

DeathGuard.MESSAGE = "Don't push the horses )))"
DeathGuard.UPDATE_INTERVAL = 0.15
DeathGuard.DEFAULT_LOCK_SECONDS = 15
DeathGuard.MAX_LOCK_SECONDS = 120

local popupLabels = setmetatable({}, { __mode = "k" })
local hookedPopups = setmetatable({}, { __mode = "k" })
local popupElapsed = setmetatable({}, { __mode = "k" })
local popupLockElapsed = setmetatable({}, { __mode = "k" })
local popupShades = setmetatable({}, { __mode = "k" })

local function SafeObjectMethod(object, methodName)
  if addon.SafeObjectMethod then
    return addon:SafeObjectMethod(object, methodName)
  end
  if object == nil or type(methodName) ~= "string" then return nil end
  local ok, method = pcall(function() return object[methodName] end)
  return (ok and type(method) == "function") and method or nil
end

local function SafeField(object, key)
  if addon.SafeObjectField then
    return addon:SafeObjectField(object, key)
  end
  if object == nil then return nil end
  local ok, value = pcall(function() return object[key] end)
  return ok and value or nil
end

local function IsShown(frame)
  local method = SafeObjectMethod(frame, "IsShown")
  if not method then return true end
  local ok, shown = pcall(method, frame)
  return ok and addon:SafeBool(shown)
end

function DeathGuard:GetLockSeconds()
  if addon and addon.EnsureDB and not addon.db then addon:EnsureDB() end
  local value = addon and addon.db and addon.db.raid_release_lock_seconds
  value = tonumber(value)
  if value == nil then value = self.DEFAULT_LOCK_SECONDS end
  if value < 0 then value = 0 end
  if value > self.MAX_LOCK_SECONDS then value = self.MAX_LOCK_SECONDS end
  return value
end

function DeathGuard:IsRaidActive()
  if addon.Safe and type(addon.Safe.IsInRaid) == "function" then
    return addon.Safe.IsInRaid() == true
  end
  if type(IsInRaid) ~= "function" then return false end
  local ok, inRaid = pcall(IsInRaid)
  return ok and inRaid == true
end

function DeathGuard:IsDeathPopup(popup)
  if popup == nil then return false end
  local which = SafeField(popup, "which")
  return which == "DEATH" and IsShown(popup)
end

-- 12.x and Forever expose GetButton1(); older clients keep a button1 field.
function DeathGuard:GetReleaseButton(popup)
  if popup == nil then return nil end
  local getter = SafeObjectMethod(popup, "GetButton1")
  if getter then
    local ok, button = pcall(getter, popup)
    if ok and button then return button end
  end
  return SafeField(popup, "button1")
end

function DeathGuard:BlockRelease(popup)
  if not self:IsRaidActive() or not self:IsDeathPopup(popup) then return false end
  local button = self:GetReleaseButton(popup)
  if not button then return false end

  local shade = popupShades[popup]
  if not shade then
    local ok, created = pcall(CreateFrame, "Frame", nil, popup)
    if not ok or not created then return false end
    shade = created
    shade.ignoreInLayout = true
    shade:EnableMouse(true)
    local texture = shade:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints()
    texture:SetColorTexture(0, 0, 0, 0.6)
    popupShades[popup] = shade
  end
  if shade:IsShown() and shade.ggButton == button then return true end

  -- Popups are reused and re-laid out, so anchor anew on every activation.
  shade.ggButton = button
  shade:ClearAllPoints()
  shade:SetAllPoints(button)
  local getLevel = SafeObjectMethod(button, "GetFrameLevel")
  local ok, level = false, nil
  if getLevel then ok, level = pcall(getLevel, button) end
  shade:SetFrameLevel((ok and addon:SafeNumber(level, nil) or 1) + 10)
  shade:Show()
  return true
end

function DeathGuard:UnblockRelease(popup)
  local shade = popupShades[popup]
  if not shade or not shade:IsShown() then return false end
  shade:Hide()
  return true
end

function DeathGuard:IsReleaseBlocked(popup)
  local shade = popupShades[popup]
  return shade ~= nil and shade:IsShown() == true
end

function DeathGuard:EnsureMessage(popup)
  if not self:IsRaidActive() or not self:IsDeathPopup(popup) then return nil end

  local label = popupLabels[popup]
  if not label then
    local createFontString = SafeObjectMethod(popup, "CreateFontString")
    if not createFontString then return nil end

    local ok, created = pcall(createFontString, popup, nil, "OVERLAY", "GameFontNormalSmall")
    if not ok or not created then return nil end
    label = created
    popupLabels[popup] = label

    local clearAllPoints = SafeObjectMethod(label, "ClearAllPoints")
    if clearAllPoints then pcall(clearAllPoints, label) end

    local setPoint = SafeObjectMethod(label, "SetPoint")
    if setPoint then
      pcall(setPoint, label, "BOTTOMLEFT", popup, "BOTTOMLEFT", 18, 34)
      pcall(setPoint, label, "BOTTOMRIGHT", popup, "BOTTOMRIGHT", -18, 34)
    end

    local setJustifyH = SafeObjectMethod(label, "SetJustifyH")
    if setJustifyH then pcall(setJustifyH, label, "CENTER") end

    local setTextColor = SafeObjectMethod(label, "SetTextColor")
    if setTextColor then pcall(setTextColor, label, 1.0, 0.82, 0.0, 1.0) end
  end

  local setText = SafeObjectMethod(label, "SetText")
  if setText then pcall(setText, label, self.MESSAGE) end

  local show = SafeObjectMethod(label, "Show")
  if show then pcall(show, label) end
  return label
end

function DeathGuard:HideMessage(popup)
  local label = popup and popupLabels[popup] or nil
  if not label then return end
  local hide = SafeObjectMethod(label, "Hide")
  if hide then pcall(hide, label) end
end

function DeathGuard:GetElapsed(popup)
  return popupLockElapsed[popup] or 0
end

function DeathGuard:IsLockActive(popup)
  local duration = self:GetLockSeconds()
  if duration <= 0 then return false end
  return self:GetElapsed(popup) < duration
end

function DeathGuard:UpdateLockState(popup)
  if popup == nil then return false end
  if not self:IsDeathPopup(popup) or not self:IsRaidActive() then
    self:CleanupPopup(popup)
    return false
  end

  -- A zero-second setting disables only GroupGuard's extra lock. Blizzard's
  -- own disabled state/timer remains exactly as the game set it.
  if not self:IsLockActive(popup) then
    self:UnblockRelease(popup)
    self:HideMessage(popup)
    return false
  end

  if not self:BlockRelease(popup) then return false end
  self:EnsureMessage(popup)
  return true
end

function DeathGuard:CleanupPopup(popup)
  if popup == nil then return end
  self:HideMessage(popup)
  self:UnblockRelease(popup)
  popupElapsed[popup] = nil
  popupLockElapsed[popup] = nil
end

function DeathGuard:HookPopup(popup)
  if popup == nil or hookedPopups[popup] then return end
  hookedPopups[popup] = true

  local hookScript = SafeObjectMethod(popup, "HookScript")
  if not hookScript then return end

  -- StaticPopup frames are reused. A fresh DEATH popup starts a fresh lock
  -- window; other popup types are cleaned immediately.
  pcall(hookScript, popup, "OnShow", function(self)
    popupElapsed[self] = 0
    popupLockElapsed[self] = 0
    if DeathGuard:IsDeathPopup(self) and DeathGuard:IsRaidActive() then
      DeathGuard:UpdateLockState(self)
    else
      DeathGuard:CleanupPopup(self)
    end
  end)

  -- Counts the lock down and lifts the shade when it expires.
  --
  -- The hooked popup is reused for every other dialog (invites, confirmations).
  -- A popup that is not tracked as a raid DEATH lock (CleanupPopup cleared it)
  -- returns at once, and the popup checks run on the throttle tick rather than
  -- on every frame. Raid joins and new DEATH popups re-arm it via Apply/OnShow.
  pcall(hookScript, popup, "OnUpdate", function(self, elapsed)
    local lockElapsed = popupLockElapsed[self]
    if lockElapsed == nil then return end

    local dt = tonumber(elapsed) or 0
    if dt < 0 then dt = 0 end
    popupLockElapsed[self] = lockElapsed + dt

    local total = (popupElapsed[self] or 0) + dt
    if total < DeathGuard.UPDATE_INTERVAL then
      popupElapsed[self] = total
      return
    end
    popupElapsed[self] = 0

    DeathGuard:UpdateLockState(self)
  end)

  pcall(hookScript, popup, "OnHide", function(self)
    DeathGuard:CleanupPopup(self)
  end)
end

function DeathGuard:Apply(popup)
  if popup == nil then return false end

  self:HookPopup(popup)

  if not self:IsDeathPopup(popup) then
    self:CleanupPopup(popup)
    return false
  end

  if not self:IsRaidActive() then
    self:CleanupPopup(popup)
    return false
  end

  -- Refreshes caused by roster/settings changes must not restart the timer.
  if popupLockElapsed[popup] == nil then popupLockElapsed[popup] = 0 end
  if popupElapsed[popup] == nil then popupElapsed[popup] = 0 end
  return self:UpdateLockState(popup)
end

function DeathGuard:FindDeathPopup()
  local count = tonumber(STATICPOPUP_NUMDIALOGS) or 4
  for i = 1, count do
    local popup = _G["StaticPopup" .. i]
    if popup and self:IsDeathPopup(popup) then
      return popup
    end
  end
  return nil
end

function DeathGuard:CleanupAllPopups()
  local count = tonumber(STATICPOPUP_NUMDIALOGS) or 4
  for i = 1, count do
    local popup = _G["StaticPopup" .. i]
    if popup then self:CleanupPopup(popup) end
  end

  for popup in pairs(popupLabels) do
    self:CleanupPopup(popup)
  end
end

function DeathGuard:Refresh()
  local popup = self:FindDeathPopup()
  if popup and self:IsRaidActive() then
    self:Apply(popup)
    return
  end

  self:CleanupAllPopups()
end

local function ScheduleRefresh()
  if C_Timer and type(C_Timer.After) == "function" then
    pcall(C_Timer.After, 0, function() DeathGuard:Refresh() end)
  else
    DeathGuard:Refresh()
  end
end

if type(StaticPopup_Show) == "function" and type(hooksecurefunc) == "function" then
  pcall(hooksecurefunc, "StaticPopup_Show", addon:WrapHookCallback(function(which)
    -- Other dialogs need no work here: a popup that leaves DEATH cleans itself
    -- in OnHide/OnShow, and an unrelated dialog must not restart the timer of a
    -- death popup that is still open.
    if which == "DEATH" then
      DeathGuard:Refresh()
      ScheduleRefresh()
    end
  end, "StaticPopup_Show:death"))
end

local eventFrame = CreateFrame and CreateFrame("Frame") or nil
if eventFrame then
  local registerEvent = SafeObjectMethod(eventFrame, "RegisterEvent")
  if registerEvent then
    pcall(registerEvent, eventFrame, "PLAYER_DEAD")
    pcall(registerEvent, eventFrame, "PLAYER_ALIVE")
    pcall(registerEvent, eventFrame, "PLAYER_UNGHOST")
    pcall(registerEvent, eventFrame, "GROUP_ROSTER_UPDATE")
  end

  local setScript = SafeObjectMethod(eventFrame, "SetScript")
  if setScript then
    pcall(setScript, eventFrame, "OnEvent", function(_, event)
      if event == "PLAYER_DEAD" or event == "GROUP_ROSTER_UPDATE" then
        ScheduleRefresh()
      elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        DeathGuard:CleanupAllPopups()
      end
    end)
  end
end
