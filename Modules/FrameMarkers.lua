-- GroupGuard LFG — Modules / Frame Markers
local addonName, addon = ...


local function CanReadValue(value)
  if addon and addon.Safe and addon.Safe.CanReadValue then return addon.Safe.CanReadValue(value) end
  if type(canaccessvalue) == "function" then
    local ok, allowed = pcall(canaccessvalue, value)
    if not ok or allowed ~= true then return false end
  end
  if type(issecretvalue) == "function" then
    local ok, secret = pcall(issecretvalue, value)
    if not ok or secret == true then return false end
  end
  return value ~= nil
end

local function SafeNumber(value, fallback)
  fallback = fallback or 0
  if not CanReadValue(value) then return fallback end
  local valueType = type(value)
  if valueType == "number" then return value end
  if valueType == "string" then return tonumber(value) or fallback end
  local ok, n = pcall(tonumber, value)
  if ok and type(n) == "number" then return n end
  return fallback
end

local function NameKey(name)
  if type(name) ~= "string" or name == "" then return nil end
  return (name:match("^([^-]+)") or name)
end

-- Non-invasive party/raid frame markers
--------------------------------------------------

local FRAME_MARKER_ICON = "Interface\\AddOns\\GroupGuardLFG\\Media\\warning_marker.tga"

-- Markers live in our own weak table. Nothing is written into Blizzard's
-- secure unit frames, and frames without a match are never touched at all.
local markers = setmetatable({}, { __mode = "k" })

local function IsUsableFrame(frame)
  -- CompactRaidFrameContainer.flowFrames can contain sentinel strings like "linebreak".
  -- Marker parents must be real frames only.
  local t = type(frame)
  if t ~= "table" and t ~= "userdata" then return false end
  if addon and addon.Safe and addon.Safe.CanAccessObject and not addon.Safe.CanAccessObject(frame) then return false end
  local method = addon and addon.Safe and addon.Safe.ObjectMethod
  if method then
    return method(frame, "CreateTexture") ~= nil
       and method(frame, "GetObjectType") ~= nil
       and method(frame, "GetFrameLevel") ~= nil
       and method(frame, "GetHeight") ~= nil
  end
  local ok, usable = pcall(function()
    return type(frame.CreateTexture) == "function"
       and type(frame.GetObjectType) == "function"
       and type(frame.GetFrameLevel) == "function"
       and type(frame.GetHeight) == "function"
  end)
  return ok and usable or false
end

local function ShouldSuppressFrameMarkers()
  if addon and addon.IsDisabledNow and addon:IsDisabledNow() then return true end
  local Safe = addon and addon.Safe
  if Safe then
    if Safe.InCombatLockdown and Safe.InCombatLockdown() then return true end
    if Safe.UnitAffectingCombat and Safe.UnitAffectingCombat("player") then return true end
  else
    if type(InCombatLockdown) == "function" then
      local ok, locked = pcall(InCombatLockdown)
      if ok and locked == true then return true end
    end
  end
  return false
end

local function ComputeMarkerSize(frame, scaleSetting)
  local h = 0
  -- Frame geometry can be secret in 12.x; comparing it raw raises an error.
  local ok, value = pcall(frame.GetHeight, frame)
  if ok then h = SafeNumber(value, 0) end
  if h <= 0 then h = 36 end

  local scale = tonumber(scaleSetting) or 1
  if scale < 0.5 then scale = 0.5 elseif scale > 1.75 then scale = 1.75 end

  -- Corner raid-frame indicator: intentionally compact.
  local size = math.floor((h * 0.36 * scale) + 0.5)
  if size < 10 then size = 10 elseif size > 18 then size = 18 end
  return size
end

local function EnsurePulseAnimation(marker)
  if marker.GroupGuardPulse then return marker.GroupGuardPulse end
  local ag = marker:CreateAnimationGroup()
  ag:SetLooping("REPEAT")

  local a1 = ag:CreateAnimation("Alpha")
  a1:SetOrder(1)
  a1:SetFromAlpha(1.0)
  a1:SetToAlpha(0.35)
  a1:SetDuration(0.55)
  if a1.SetSmoothing then a1:SetSmoothing("IN_OUT") end

  local a2 = ag:CreateAnimation("Alpha")
  a2:SetOrder(2)
  a2:SetFromAlpha(0.35)
  a2:SetToAlpha(1.0)
  a2:SetDuration(0.75)
  if a2.SetSmoothing then a2:SetSmoothing("IN_OUT") end

  marker.GroupGuardPulse = ag
  return ag
end

local function EnsureFrameMarker(frame)
  if not IsUsableFrame(frame) then return nil end
  if markers[frame] then return markers[frame] end

  local marker = CreateFrame("Frame", nil, frame)
  local strata = "MEDIUM"
  if type(frame.GetFrameStrata) == "function" then
    local okStrata, value = pcall(frame.GetFrameStrata, frame)
    value = okStrata and addon:SafeText(value) or nil
    if value and value ~= "" then strata = value end
  end
  marker:SetFrameStrata(strata)
  local frameLevel = 1
  local okLevel, level = pcall(frame.GetFrameLevel, frame)
  if okLevel then frameLevel = SafeNumber(level, 1) end
  marker:SetFrameLevel(frameLevel + 2)
  marker:EnableMouse(false)
  marker:SetAlpha(1)
  marker:Hide()

  marker.icon = marker:CreateTexture(nil, "OVERLAY")
  marker.icon:SetAllPoints()
  marker.icon:SetTexture(FRAME_MARKER_ICON)
  marker.icon:SetBlendMode("BLEND")
  marker.icon:SetTexCoord(0, 1, 0, 1)

  marker.glow = marker:CreateTexture(nil, "ARTWORK")
  marker.glow:SetAllPoints()
  marker.glow:SetTexture(FRAME_MARKER_ICON)
  marker.glow:SetBlendMode("ADD")
  marker.glow:SetVertexColor(1, 0.82, 0.35, 0.16)

  EnsurePulseAnimation(marker)

  markers[frame] = marker
  return marker
end

local function LayoutFrameMarker(frame, marker)
  if not (IsUsableFrame(frame) and marker) then return end
  local size = ComputeMarkerSize(frame, addon.db and addon.db.frame_marker_size)
  marker:SetSize(size, size)
  marker:ClearAllPoints()

  -- Keep the marker small and tucked into the top-left corner.
  marker:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
end

local MARKER_COLORS = {
  FLAG = { 1.00, 0.34, 0.16, 0.96, 0.45, 0.08, 0.02, 0.22 },
  FRIEND = { 0.28, 0.74, 1.00, 0.96, 0.04, 0.38, 0.95, 0.20 },
  GUILD = { 0.20, 0.96, 0.46, 0.96, 0.02, 0.70, 0.18, 0.20 },
}

local function ApplyMarkerMode(marker, mode)
  local c = MARKER_COLORS[mode or "FLAG"] or MARKER_COLORS.FLAG
  if marker.icon then marker.icon:SetVertexColor(c[1], c[2], c[3], c[4]) end
  if marker.glow then marker.glow:SetVertexColor(c[5], c[6], c[7], c[8]) end
end

local function HideFrameMarker(marker)
  if not marker then return end
  if marker.GroupGuardPulse and marker.GroupGuardPulse:IsPlaying() then
    marker.GroupGuardPulse:Stop()
  end
  marker:SetAlpha(1)
  marker:Hide()
end

local function ShowFrameMarker(frame, marker, mode)
  if not marker or ShouldSuppressFrameMarkers() then
    if marker then HideFrameMarker(marker) end
    return
  end
  LayoutFrameMarker(frame, marker)
  ApplyMarkerMode(marker, mode)
  marker:Show()
  marker:SetAlpha(1)
  if marker.GroupGuardPulse and not marker.GroupGuardPulse:IsPlaying() then
    marker.GroupGuardPulse:Play()
  end
end

local function CollectKnownUnitFrames()
  local frames = {}

  local function add(frame)
    if IsUsableFrame(frame) then frames[frame] = true end
  end

  -- Рейд одним списком.
  for i = 1, 40 do add(_G["CompactRaidFrame" .. i]) end
  -- Рейд, розкладений по групах: учасники мають окремі імена фреймів.
  for group = 1, 8 do
    for i = 1, 5 do add(_G["CompactRaidGroup" .. group .. "Member" .. i]) end
  end
  -- Група у стилі рейду.
  for i = 1, 5 do add(_G["CompactPartyFrameMember" .. i]) end
  -- Звичайні портрети групи: PartyFrame.MemberFrameN у 10.0+, глобальні раніше.
  for i = 1, 4 do
    add(PartyFrame and addon:SafeObjectField(PartyFrame, "MemberFrame" .. i))
    add(_G["PartyMemberFrame" .. i])
  end

  if CompactRaidFrameContainer and type(CompactRaidFrameContainer.flowFrames) == "table" then
    for _, frame in pairs(CompactRaidFrameContainer.flowFrames) do add(frame) end
  end
  if CompactPartyFrame and type(CompactPartyFrame.memberUnitFrames) == "table" then
    for _, frame in pairs(CompactPartyFrame.memberUnitFrames) do add(frame) end
  end

  return frames
end

-- A unit token gives the exact Name-Realm identity. The visible label is only a
-- fallback and may be shortened, so the caller has to match it loosely.
local function GetFramePlayerName(frame)
  for _, key in ipairs({ "unit", "displayedUnit", "unitToken" }) do
    local unit = addon:SafeObjectField(frame, key)
    if type(unit) == "string" and unit ~= "" then
      local fullName = addon.Safe.UnitFullName(unit)
      if fullName then return fullName, true end
    end
  end

  for _, key in ipairs({ "name", "Name", "nameText", "NameText" }) do
    local label = addon:SafeObjectField(frame, key)
    local getText = addon.Safe.ObjectMethod(label, "GetText")
    if getText then
      local ok, value = pcall(getText, label)
      value = ok and addon:SafeText(value) or nil
      if value and value ~= "" then return value, false end
    end
  end
  return nil
end

function addon:ClearFrameMarkers()
  for _, marker in pairs(markers) do HideFrameMarker(marker) end
end

function addon:UpdateFrameMarkers()
  -- Етап 1: без збігів (звичайний стан) фрейми Blizzard не переглядаються.
  local offenders = self._groupOffenders or {}
  if not (self.db and self.db.frame_markers_enabled) or next(offenders) == nil or ShouldSuppressFrameMarkers() then
    self:ClearFrameMarkers()
    return
  end

  -- Етап 2: знайти фрейм кожного позначеного гравця.
  local offenderKeys = self._groupOffenderKeys or {}
  local frames = CollectKnownUnitFrames()
  for frame in pairs(frames) do
    local name, exact = GetFramePlayerName(frame)
    local flagged = name ~= nil and offenders[name] == true
    if name and not exact and not flagged then
      flagged = offenderKeys[string.lower(name)] == true or offenderKeys[NameKey(name)] == true
    end

    -- Етап 3: створити мітку лише за потреби, інакше сховати наявну.
    if flagged then
      ShowFrameMarker(frame, EnsureFrameMarker(frame), "FLAG")
    else
      HideFrameMarker(markers[frame])
    end
  end
  for frame, marker in pairs(markers) do
    if not frames[frame] then HideFrameMarker(marker) end
  end
end

function addon:ScheduleFrameMarkerUpdate(delay)
  delay = tonumber(delay) or 0.05
  if delay < 0.03 then delay = 0.03 end
  if self.RunDebounced then
    return self:RunDebounced("frame_marker_update", delay, function()
      if addon.UpdateFrameMarkers then addon:UpdateFrameMarkers() end
    end)
  end
  if self._frameMarkerUpdatePending then return end
  self._frameMarkerUpdatePending = true
  local function run()
    addon._frameMarkerUpdatePending = nil
    if addon.UpdateFrameMarkers then addon:UpdateFrameMarkers() end
  end
  if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
end

