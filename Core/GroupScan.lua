-- GroupGuard LFG — Core / Group Scan
local addonName, addon = ...

local function SafeIsInRaid()
  if addon and addon.Safe and addon.Safe.IsInRaid then return addon.Safe.IsInRaid() end
  if not IsInRaid then return false end
  local ok, value = pcall(IsInRaid)
  return ok and value == true or false
end

local function SafeIsInGroup()
  if addon and addon.Safe and addon.Safe.IsInGroup then return addon.Safe.IsInGroup() end
  if not IsInGroup then return false end
  local ok, value = pcall(IsInGroup)
  return ok and value == true or false
end

local function SafeGroupCount()
  if addon and addon.GetGroupMemberCount then return addon:GetGroupMemberCount() end
  if not GetNumGroupMembers then return 0 end
  local ok, value = pcall(GetNumGroupMembers)
  return ok and tonumber(value) or 0
end

function addon:ShouldShowAlertsNow()
  if self:IsDisabledNow() then return false end
  if not (SafeIsInGroup() or SafeIsInRaid()) then return false end
  return true
end

-- Returns true only when this player is reported for the first time.
function addon:NotifyGroupDetected(name, guild)
  if self:IsDisabledNow() then return false end

  self._alertedNames = self._alertedNames or {}
  local key = name or ""

  -- During startup/reload and active actions we only update silent pending state.
  -- Do NOT mark _alertActive or _alertedNames here; otherwise the alert can be swallowed
  -- forever after ReloadUI if the offender is still present.
  if self.ShouldSuppressAlerts and self:ShouldSuppressAlerts("group_detected") then
    self._suppressedGroupAlert = { name = name, guild = guild, at = GetTime and GetTime() or 0 }
    return false
  end

  -- If we already alerted for this name, restore active state without repeating sound/banner.
  if self._alertedNames[key] then
    self._alertActive = true
    return false
  end

  self._alertedNames[key] = true
  self._alertActive = true
  self:PlayAlertSound()
  self:FlashScreen()
  self:ShowBanner(name or self:Tr("DETECTED_MATCH"), guild or "", false, "DETECTED", self:Tr("DEFAULT_DETAIL"))
  return true
end

function addon:CheckGroup()
  -- A previous incomplete roster must not keep retrying after it has resolved.
  self._needsRecheck = false
  if self:IsDisabledNow() then
    return false
  end

  -- Етап 1: чи дозволено перевірку для поточного типу групи.
  if SafeIsInRaid() then
    if not (self.db and self.db.show_in_raid) then return false end
  elseif SafeIsInGroup() then
    if not (self.db and self.db.show_in_party) then return false end
  else
    return false
  end

  -- Етап 2: межі складу.
  local inRaid = SafeIsInRaid()
  local unitPrefix = inRaid and "raid" or "party"
  -- GetNumGroupMembers includes the player in a party: party5 never exists.
  local count = SafeGroupCount()
  local num = math.max(0, math.min(inRaid and count or (count - 1), inRaid and 40 or 4))
  local sawNil = false

  -- Етап 3: перший збіг, про який ще не повідомляли, завершує перевірку. Уже
  -- відомий порушник не повинен приховувати нового.
  local alerted = self._alertedNames or {}
  local knownName, knownField, knownGuild
  for i = 1, num do
    local unit = unitPrefix .. i
    local Safe = self.Safe
    local fullName, name, server
    if Safe and Safe.UnitFullName then fullName, name, server = Safe.UnitFullName(unit) end
    if not name then
      sawNil = true
    -- raidN includes the player; their own name must never trigger a warning
    -- or the automatic leave.
    elseif not (Safe.UnitIsUnit and Safe.UnitIsUnit(unit, "player")) then
      local guild_name = nil
      if self.Safe and self.Safe.GuildName then
        guild_name = self.Safe.GuildName(unit)
      end
      local realmForExempt
      if not (self.IsForeverClient and self:IsForeverClient()) then
        realmForExempt = server or (self.SafeText and self:SafeText(self.realm_name) or self.realm_name)
      end
      -- Friends and guild members from other realms are cached as Name-Realm.
      local ignoreSocial = self:ShouldIgnoreFilteredUnit(unit, fullName or name, guild_name)
      if not ignoreSocial and not self:IsExemptUnit(name, realmForExempt, guild_name) then
        if self.db.scan_group_names and self:IsFlaggedText(name) then
          if not alerted[name] then return true, name, "name", nil end
          knownName, knownField, knownGuild = knownName or name, knownField or "name", knownGuild
        end
        if self.db.scan_group_guilds and guild_name and self:IsFlaggedText(guild_name) then
          if not alerted[name] then return true, name, "guild", guild_name end
          if not knownName then knownName, knownField, knownGuild = name, "guild", guild_name end
        end
      end
    end
  end

  -- Етап 4: сервер ще не віддав частину імен — потрібна повторна перевірка.
  if sawNil then
    self._needsRecheck = true
  end

  if knownName then return true, knownName, knownField, knownGuild end
  return false
end
