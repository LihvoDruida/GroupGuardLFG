-- GroupGuard LFG — Modules / Inspect Queue
-- Item levels of raid members, collected as fast as the server allows.
--
-- WoW runs all addon Lua on one thread, so there is nothing to parallelize on
-- our side. The time goes into waiting: the client serves one inspect at a time
-- and the server silently drops requests that come too fast. The queue therefore
--   1. skips the inspect when the item level is already known,
--   2. sends the next request as soon as the previous answer is in,
--   3. adapts the pause: shorter while answers come, longer when one is lost.
local addonName, addon = ...
local unpack = unpack or table.unpack

local KNOWN_SECONDS = 900      -- how long an item level stays valid
local ANSWER_TIMEOUT = 2.5     -- no INSPECT_READY by then: the request was dropped
local MIN_GAP, MAX_GAP = 0.5, 3
local MAX_ATTEMPTS = 4
local GIVE_UP_SECONDS = 60
local MAX_KNOWN = 400

local known, knownCount = {}, 0   -- identity -> { itemLevel, time, source }
local queue, order = {}, {}       -- identity -> entry; order keeps the sequence
local active                      -- the entry that waits for INSPECT_READY
local gap = MIN_GAP
local pumpToken = 0

local function Now() return GetTime and GetTime() or 0 end

local function Remember(key, itemLevel, source)
  if not known[key] then
    if knownCount >= MAX_KNOWN then known, knownCount = {}, 0 end
    knownCount = knownCount + 1
  end
  known[key] = { itemLevel = math.floor(itemLevel + 0.5), time = Now(), source = source }
end

-- Applications already carry the item level. Most players in a formed raid came
-- through our own listing, so their value is there before they even join.
function addon:RememberApplicantItemLevel(name, itemLevel)
  local key = self:GetIdentityKey(name)
  itemLevel = self:SafeNumber(itemLevel, nil)
  if not key or not itemLevel or itemLevel <= 0 then return end
  local current = known[key]
  if current and current.source == "inspect" and Now() - current.time < KNOWN_SECONDS then return end
  Remember(key, itemLevel, "application")
end

function addon:GetInspectStats()
  return { known = knownCount, queued = #order, gap = gap }
end

local function ReadItemLevel(unit)
  local namespaced = type(C_PaperDollInfo) == "table" and C_PaperDollInfo.GetInspectItemLevel
  for _, read in ipairs({ namespaced or false, GetInspectItemLevel or false }) do
    if type(read) == "function" then
      local ok, value = pcall(read, unit)
      value = ok and addon:SafeNumber(value, nil) or nil
      if value and value > 0 then return value end
    end
  end
  return nil
end

-- Nothing may be inspected now, whoever it is.
local function IsPaused()
  if type(NotifyInspect) ~= "function" or addon:IsBusyNow() then return true end
  -- A background inspect would replace the player shown in an open inspect window.
  return InspectFrame and InspectFrame.IsShown and addon:SafeBool(InspectFrame:IsShown()) or false
end

-- Raid tokens shift when somebody leaves, so find the player again each time.
local function FindUnit(entry)
  local function matches(unit)
    local fullName = addon.Safe.UnitFullName(unit)
    return fullName ~= nil and addon:GetIdentityKey(fullName) == entry.key
  end
  if matches(entry.unit) then return entry.unit end
  for i = 1, addon:GetGroupMemberCount() do
    if matches("raid" .. i) then return "raid" .. i end
  end
  return nil
end

local function Drop(entry)
  queue[entry.key] = nil
  for i, item in ipairs(order) do
    if item == entry then table.remove(order, i); break end
  end
  if active == entry then active = nil end
end

local Pump
local function SchedulePump(delay)
  if not (C_Timer and C_Timer.After) then return end
  pumpToken = pumpToken + 1
  local token = pumpToken
  C_Timer.After(delay, function() if token == pumpToken then Pump() end end)
end

local function IsWanted()
  return addon.PugWindow ~= nil and addon.PugWindow:IsShown()
end

local function RefreshWindowSoon()
  addon:RunDebounced("pug_item_level", 0.15, function()
    if IsWanted() then addon:RefreshPugWindow() end
  end)
end

Pump = function()
  -- Етап 1: вікно закрите — нічого не запитувати у фоні.
  if not IsWanted() then queue, order, active = {}, {}, nil; return end
  if #order == 0 or IsPaused() then return end
  local now = Now()

  -- Етап 2: чекаємо на відповідь або визнаємо запит утраченим.
  if active then
    local left = active.sentAt + ANSWER_TIMEOUT - now
    if left > 0 then SchedulePump(left); return end
    active.notBefore = now + 5
    active = nil
    gap = math.min(MAX_GAP, gap * 2)
  end

  -- Етап 3: перший гравець, якого зараз можна оглянути.
  local wait
  for _, entry in ipairs({ unpack(order) }) do
    if entry.attempts >= MAX_ATTEMPTS then
      Drop(entry)
      addon._inspectFailed = addon._inspectFailed or {}
      addon._inspectFailed[entry.key] = now
      RefreshWindowSoon()
    elseif entry.notBefore <= now then
      local unit = FindUnit(entry)
      if not unit then
        Drop(entry)
      elseif addon.Safe.CanInspect(unit) then
        entry.unit, entry.guid = unit, addon.Safe.UnitGUID(unit)
        entry.attempts, entry.sentAt = entry.attempts + 1, now
        active = entry
        addon._lastPugInspectRequest = now
        pcall(NotifyInspect, unit)
        SchedulePump(ANSWER_TIMEOUT)
        return
      else
        entry.notBefore = now + 3 -- out of range; others go first
      end
    end
    if queue[entry.key] then wait = math.min(wait or 5, math.max(0.1, entry.notBefore - now)) end
  end
  if wait then SchedulePump(wait) end
end

local function OnInspectReady(_, _, guid)
  -- The GUID can be secret in 12.x; comparing it unguarded is an error.
  guid = addon:SafeText(guid)
  if not guid then return end

  -- Answers to other addons' requests are just as good.
  for i = 1, addon:GetGroupMemberCount() do
    local unit = "raid" .. i
    if addon.Safe.UnitGUID(unit) == guid then
      local fullName = addon.Safe.UnitFullName(unit)
      local key = fullName and addon:GetIdentityKey(fullName)
      local itemLevel = ReadItemLevel(unit)
      if key and itemLevel then
        Remember(key, itemLevel, "inspect")
        if queue[key] then Drop(queue[key]) end
        RefreshWindowSoon()
      end
      break
    end
  end

  -- Answered without usable data (items still loading): try again shortly.
  if active and active.guid == guid then active.notBefore = Now() + 2; active = nil end
  if not active then
    gap = math.max(MIN_GAP, gap * 0.8)
    SchedulePump(gap)
  end
end

-- Returns the item level (or nil) and whether it is still being collected.
function addon:GetPugItemLevel(unit, fullName)
  local key = fullName and self:GetIdentityKey(fullName)
  if not key then return nil, false end
  local now = Now()
  local entry = known[key]
  if entry and now - entry.time < KNOWN_SECONDS then return entry.itemLevel, false end

  local live = ReadItemLevel(unit)
  if live then
    Remember(key, live, "inspect")
    return known[key].itemLevel, false
  end

  local stale = entry and entry.itemLevel or nil
  local failedAt = self._inspectFailed and self._inspectFailed[key]
  if failedAt and now - failedAt < GIVE_UP_SECONDS then return stale, false end
  if not queue[key] then
    if IsPaused() or not self.Safe.CanInspect(unit) then return stale, false end
    if not self._inspectFrame then
      self._inspectFrame = CreateFrame("Frame")
      self._inspectFrame:RegisterEvent("INSPECT_READY")
      self._inspectFrame:SetScript("OnEvent", OnInspectReady)
    end
    queue[key] = { key = key, unit = unit, attempts = 0, notBefore = 0 }
    order[#order + 1] = queue[key]
  end
  if not active then SchedulePump(0) end
  return stale, true
end
