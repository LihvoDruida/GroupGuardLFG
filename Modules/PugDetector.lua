-- GroupGuard LFG — Modules / Raid PUG Detector
local addonName, addon = ...

local C_Timer = C_Timer

local function SafeIsInRaid()
  if addon and addon.Safe and addon.Safe.IsInRaid then return addon.Safe.IsInRaid() end
  if not IsInRaid then return false end
  local ok, value = pcall(IsInRaid)
  return ok and value == true or false
end

local function SafeGroupCount()
  if addon and addon.GetGroupMemberCount then return addon:GetGroupMemberCount() end
  if not GetNumGroupMembers then return 0 end
  local ok, value = pcall(GetNumGroupMembers)
  return ok and tonumber(value) or 0
end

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

local function ShortName(name)
  if type(name) ~= "string" then return "" end
  return name:match("^([^-]+)") or name
end

local function FullNameFromUnit(unit)
  local Safe = addon and addon.Safe
  if Safe and Safe.UnitFullName then return Safe.UnitFullName(unit) end
  return nil, nil, nil
end

local function ClassColor(classFile)
  if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
    return RAID_CLASS_COLORS[classFile]
  end
  return { r = 1, g = 0.82, b = 0.36 }
end

local function SafeText(value, fallback)
  if CanReadValue(value) and value ~= nil and value ~= "" then return tostring(value) end
  return fallback or "—"
end

local function SafeGetTime()
  if GetTime then
    local ok, value = pcall(GetTime)
    if ok and type(value) == "number" then return value end
  end
  return 0
end

local function SafeUnitGUID(unit)
  local Safe = addon and addon.Safe
  if Safe and Safe.UnitGUID then return Safe.UnitGUID(unit) end
  if UnitGUID then
    local ok, guid = pcall(UnitGUID, unit)
    if ok and CanReadValue(guid) and type(guid) == "string" and guid ~= "" then return guid end
  end
  return nil
end

local function ReadInspectItemLevel(unit)
  local value
  local Safe = addon and addon.Safe
  if C_PaperDollInfo and type(C_PaperDollInfo.GetInspectItemLevel) == "function" then
    local ok, result = pcall(C_PaperDollInfo.GetInspectItemLevel, unit)
    if ok then value = Safe and Safe.Number and Safe.Number(result, nil) or nil end
  end
  if (not value or value <= 0) and type(GetInspectItemLevel) == "function" then
    local ok, result = pcall(GetInspectItemLevel, unit)
    if ok then value = Safe and Safe.Number and Safe.Number(result, nil) or nil end
  end
  if value and value > 0 then return math.floor(value + 0.5) end
  return nil
end

local function CanRequestInspect(unit)
  if not unit then return false end
  local Safe = addon and addon.Safe
  if Safe and Safe.InCombatLockdown and Safe.InCombatLockdown() then return false end
  if Safe and Safe.UnitAffectingCombat and Safe.UnitAffectingCombat("player") then return false end
  if Safe and Safe.CanInspect and not Safe.CanInspect(unit) then return false end
  -- A background inspect would replace the player shown in an open inspect window.
  if InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown() then return false end
  return type(NotifyInspect) == "function"
end

local function FormatItemLevel(value, pending)
  value = tonumber(value)
  if value and value > 0 then return tostring(math.floor(value + 0.5)) end
  if pending then return "…" end
  return "—"
end

function addon:GetPugItemLevel(unit, fullName)
  self._pugIlvlCache = self._pugIlvlCache or {}
  local key = fullName or unit
  local guid = SafeUnitGUID(unit)
  local cache = key and self._pugIlvlCache[key] or nil
  local now = SafeGetTime()

  if cache and cache.itemLevel and (now - (cache.time or 0)) < 900 then
    return cache.itemLevel, false
  end

  local live = ReadInspectItemLevel(unit)
  if live and key then
    self._pugIlvlCache[key] = { itemLevel = live, guid = guid, time = now }
    return live, false
  end

  if not key or not CanRequestInspect(unit) then
    return cache and cache.itemLevel or nil, false
  end

  cache = cache or {}
  local requestedAt = tonumber(cache.requestedAt or 0) or 0
  if (now - requestedAt) > 20 and (now - (self._lastPugInspectRequest or 0)) > 1.5 then
    cache.requestedAt = now
    cache.guid = guid
    self._pugIlvlCache[key] = cache
    self._lastPugInspectRequest = now
    pcall(NotifyInspect, unit)
    return nil, true
  end

  return cache.itemLevel, true
end

local function EnsurePugInspectEvents()
  if addon._pugInspectFrame then return end
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("INSPECT_READY")
  frame:SetScript("OnEvent", function(_, _, guid)
    -- The GUID can be secret in 12.x; comparing it unguarded is an error.
    guid = addon:SafeText(guid)
    if not guid or not addon._pugIlvlCache then return end
    for i = 1, SafeGroupCount() do
      local unit = "raid" .. i
      local unitGuid = SafeUnitGUID(unit)
      if unitGuid and unitGuid == guid then
        local fullName = FullNameFromUnit(unit)
        local ilvl = ReadInspectItemLevel(unit)
        if fullName and ilvl then
          addon._pugIlvlCache[fullName] = { itemLevel = ilvl, guid = guid, time = SafeGetTime() }
          if addon.PugWindow and addon.PugWindow:IsShown() and addon.RefreshPugWindow then
            if C_Timer and C_Timer.After then
              C_Timer.After(0.05, function()
                if addon.PugWindow and addon.PugWindow:IsShown() then addon:RefreshPugWindow() end
              end)
            else
              addon:RefreshPugWindow()
            end
          end
        end
        break
      end
    end
  end)
  addon._pugInspectFrame = frame
end

function addon:CanManagePugRemoval()
  if self.PlayerCanManageGroup then return self:PlayerCanManageGroup() end
  return false
end

local function PugRoleText(unit)
  local role = "NONE"
  local Safe = addon.Safe
  if Safe and Safe.GroupRole then
    role = Safe.GroupRole(unit) or "NONE"
  end
  if role == "TANK" then return "Tank" end
  if role == "HEALER" then return "Heal" end
  if role == "DAMAGER" then return "DPS" end
  return "—"
end

local function WipeRows(rows)
  if not rows then return end
  for _, row in ipairs(rows) do row:Hide() end
end

function addon:ScanRaidPugs()
  local result = {}
  local total = 0

  if not SafeIsInRaid() then
    return result, { inRaid = false, total = 0 }
  end

  if self.RebuildFriendCache then self:RebuildFriendCache(not self._friendCache) end
  if self.RebuildGuildCache then self:RebuildGuildCache(not self._guildCache) end

  local num = SafeGroupCount()
  total = num

  for i = 1, num do
    local unit = "raid" .. i
    local Safe = self.Safe
    if Safe and Safe.UnitExists and Safe.UnitExists(unit) then
      local fullName, shortName, realm = FullNameFromUnit(unit)
      if fullName and not (Safe.UnitIsUnit and Safe.UnitIsUnit(unit, "player")) then
        -- 12.1: GetGuildInfo rejects compound unit tokens; Safe.GuildName filters them.
        local guildName
        local Safe = addon.Safe
        if Safe and Safe.GuildName then
          guildName = Safe.GuildName(unit)
        end

        local isGuild = false
        if self.IsGuildUnit then isGuild = self:IsGuildUnit(unit, guildName) and true or false end
        if not isGuild and self.IsGuildMemberName then isGuild = self:IsGuildMemberName(fullName) and true or false end

        local isFriend = false
        if self.IsFriendName then isFriend = self:IsFriendName(fullName) and true or false end

        if not isGuild and not isFriend then
          -- 12.1: UnitClass returns secrets for units with a secret identity.
          local className, classFile
          if Safe and Safe.UnitClass then
            className, classFile = Safe.UnitClass(unit)
          end

          local online = Safe.UnitIsConnected and Safe.UnitIsConnected(unit) or false

          local subgroup = Safe.GetRaidSubgroup and Safe.GetRaidSubgroup(i) or nil

          local itemLevel, itemLevelPending = self:GetPugItemLevel(unit, fullName)

          result[#result + 1] = {
            unit = unit,
            index = i,
            name = shortName or fullName,
            fullName = fullName,
            realm = realm,
            className = SafeText(className, "—"),
            classFile = classFile,
            guildName = SafeText(guildName, "—"),
            role = PugRoleText(unit),
            subgroup = subgroup,
            itemLevel = itemLevel,
            itemLevelPending = itemLevelPending,
            online = online,
          }
        end
      end
    end
  end

  table.sort(result, function(a, b)
    local ag = tonumber(a.subgroup or 99) or 99
    local bg = tonumber(b.subgroup or 99) or 99
    if ag ~= bg then return ag < bg end
    return tostring(a.name or "") < tostring(b.name or "")
  end)

  return result, { inRaid = true, total = total }
end

local function CreateHeaderText(parent, text, width, point, rel, relPoint, x, y)
  local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  fs:SetText(text or "")
  fs:SetWidth(width or 80)
  fs:SetJustifyH("LEFT")
  fs:SetPoint(point, rel, relPoint, x or 0, y or 0)
  return fs
end


local PUG_COL = {
  NUM_X = 8,  NUM_W = 22,
  ACTION_X = 34, ACTION_W = 22,
  NAME_X = 64, NAME_W = 172,
  CLASS_X = 244, CLASS_W = 88,
  ROLE_X = 340, ROLE_W = 46,
  ILVL_X = 392, ILVL_W = 46,
  GUILD_X = 446, GUILD_W = 132,
  GROUP_X = 586, GROUP_W = 30,
  ROW_W = 620,
}

local function CreateRow(parent, index)
  local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
  row:SetSize(PUG_COL.ROW_W, 24)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 26))
  row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
  if index % 2 == 0 then
    row:SetBackdropColor(1, 0.82, 0.36, 0.035)
  else
    row:SetBackdropColor(0, 0, 0, 0.08)
  end
  row:Hide()

  row.num = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  row.num:SetPoint("LEFT", row, "LEFT", PUG_COL.NUM_X, 0)
  row.num:SetWidth(PUG_COL.NUM_W)
  row.num:SetJustifyH("LEFT")

  row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", row, "LEFT", PUG_COL.NAME_X, 0)
  row.name:SetWidth(PUG_COL.NAME_W)
  row.name:SetJustifyH("LEFT")

  row.class = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  row.class:SetPoint("LEFT", row, "LEFT", PUG_COL.CLASS_X, 0)
  row.class:SetWidth(PUG_COL.CLASS_W)
  row.class:SetJustifyH("LEFT")

  row.role = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  row.role:SetPoint("LEFT", row, "LEFT", PUG_COL.ROLE_X, 0)
  row.role:SetWidth(PUG_COL.ROLE_W)
  row.role:SetJustifyH("LEFT")

  row.ilvl = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  row.ilvl:SetPoint("LEFT", row, "LEFT", PUG_COL.ILVL_X, 0)
  row.ilvl:SetWidth(PUG_COL.ILVL_W)
  row.ilvl:SetJustifyH("LEFT")

  row.guild = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  row.guild:SetPoint("LEFT", row, "LEFT", PUG_COL.GUILD_X, 0)
  row.guild:SetWidth(PUG_COL.GUILD_W)
  row.guild:SetJustifyH("LEFT")

  row.group = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  row.group:SetPoint("LEFT", row, "LEFT", PUG_COL.GROUP_X, 0)
  row.group:SetWidth(PUG_COL.GROUP_W)
  row.group:SetJustifyH("LEFT")

  row.kick = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  row.kick:SetSize(PUG_COL.ACTION_W, 20)
  row.kick:SetPoint("LEFT", row, "LEFT", PUG_COL.ACTION_X, 0)
  row.kick:SetText("×")
  if row.kick.SetHitRectInsets then row.kick:SetHitRectInsets(0, 0, 0, 0) end
  row.kick:SetScript("OnEnter", function(btn)
    if not GameTooltip then return end
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:AddLine(addon:Tr("PUG_KICK"), 1, 0.82, 0.36)
    GameTooltip:AddLine(addon:Tr("PUG_KICK_TOOLTIP"), 0.86, 0.82, 0.72, true)
    if not addon:CanManagePugRemoval() then
      GameTooltip:AddLine(addon:Tr("NO_REMOVE_PERMISSION"), 1, 0.25, 0.2, true)
    end
    GameTooltip:Show()
  end)
  row.kick:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)
  row.kick:SetScript("OnClick", function(btn)
    local data = btn:GetParent() and btn:GetParent().pugData
    if not data then return end

    if not addon:CanManagePugRemoval() then
      print((addon.printPrefix or "GroupGuard LFG:"), addon:Tr("NO_REMOVE_PERMISSION"))
      return
    end

    local display = data.fullName or data.name or "?"
    if addon.UpdateBanner then
      addon:UpdateBanner(addon:Tr("PUG_KICKING_FMT", display), "", false, "ACTION", "")
    end

    if addon.KickNamesSequential then
      addon:KickNamesSequential({ { unit = data.unit, name = data.name, fullName = data.fullName } }, 0.15)
    elseif type(C_PartyInfo) == "table" and type(C_PartyInfo.UninviteUnit) == "function" then
      pcall(C_PartyInfo.UninviteUnit, data.fullName or data.name, nil, true)
    elseif type(UninviteUnit) == "function" then
      pcall(UninviteUnit, data.fullName or data.name)
    end

    btn:Disable()
    local function refreshOpen()
      if addon.PugWindow and addon.PugWindow:IsShown() then addon:RefreshPugWindow() end
    end
    if C_Timer and C_Timer.After then
      C_Timer.After(0.35, refreshOpen)
      C_Timer.After(1.10, refreshOpen)
    else
      refreshOpen()
    end
  end)

  return row
end

function addon:CreatePugWindow()
  if self.PugWindow then return self.PugWindow end
  EnsurePugInspectEvents()

  local f = CreateFrame("Frame", "GroupGuardLFG_PugWindow", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(700, 455)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetFrameLevel(270)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  f:Hide()

  if f.TitleText then f.TitleText:SetText(self:Tr("PUG_WINDOW_TITLE")) end

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -34)
  title:SetText(self:Tr("PUG_WINDOW_TITLE"))
  title:SetTextColor(1, 0.82, 0.36)
  f.title = title

  local count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -38, -38)
  count:SetText("")
  f.count = count

  local note = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  note:SetPoint("RIGHT", f, "RIGHT", -38, 0)
  note:SetJustifyH("LEFT")
  note:SetText(self:Tr("PUG_WINDOW_NOTE"))
  f.note = note

  local header = CreateFrame("Frame", nil, f)
  header:SetSize(PUG_COL.ROW_W, 22)
  header:SetPoint("TOPLEFT", f, "TOPLEFT", 34, -92)
  f.header = header

  CreateHeaderText(header, "#", PUG_COL.NUM_W, "LEFT", header, "LEFT", PUG_COL.NUM_X, 0)
  CreateHeaderText(header, "", PUG_COL.ACTION_W, "LEFT", header, "LEFT", PUG_COL.ACTION_X, 0)
  CreateHeaderText(header, self:Tr("PUG_COL_NAME"), PUG_COL.NAME_W, "LEFT", header, "LEFT", PUG_COL.NAME_X, 0)
  CreateHeaderText(header, self:Tr("PUG_COL_CLASS"), PUG_COL.CLASS_W, "LEFT", header, "LEFT", PUG_COL.CLASS_X, 0)
  CreateHeaderText(header, self:Tr("PUG_COL_ROLE"), PUG_COL.ROLE_W, "LEFT", header, "LEFT", PUG_COL.ROLE_X, 0)
  CreateHeaderText(header, self:Tr("PUG_COL_ILVL"), PUG_COL.ILVL_W, "LEFT", header, "LEFT", PUG_COL.ILVL_X, 0)
  CreateHeaderText(header, self:Tr("PUG_COL_GUILD"), PUG_COL.GUILD_W, "LEFT", header, "LEFT", PUG_COL.GUILD_X, 0)
  CreateHeaderText(header, self:Tr("PUG_COL_GROUP"), PUG_COL.GROUP_W, "LEFT", header, "LEFT", PUG_COL.GROUP_X, 0)
  local line = header:CreateTexture(nil, "BORDER")
  line:SetColorTexture(1, 0.82, 0.36, 0.16)
  line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, -2)
  line:SetSize(PUG_COL.ROW_W, 1)

  local scroll = CreateFrame("ScrollFrame", "GroupGuardLFG_PugScroll", f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
  scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -56, 72)

  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(PUG_COL.ROW_W, 260)
  scroll:SetScrollChild(child)
  f.scroll = scroll
  f.child = child
  f.rows = {}

  local empty = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  empty:SetPoint("CENTER", scroll, "CENTER", 0, 6)
  empty:SetWidth(PUG_COL.ROW_W - 20)
  empty:SetJustifyH("CENTER")
  empty:SetText("")
  empty:Hide()
  f.empty = empty

  local actionBar = CreateFrame("Frame", nil, f)
  actionBar:SetSize(340, 24)
  actionBar:SetPoint("BOTTOM", f, "BOTTOM", 0, 26)
  f.actionBar = actionBar

  local printBtn = CreateFrame("Button", nil, actionBar, "UIPanelButtonTemplate")
  printBtn:SetSize(102, 24)
  printBtn:SetPoint("LEFT", actionBar, "LEFT", 0, 0)
  printBtn:SetText(self:Tr("PUG_PRINT"))
  printBtn:SetScript("OnClick", function() addon:PrintRaidPugs() end)
  f.printBtn = printBtn

  local refresh = CreateFrame("Button", nil, actionBar, "UIPanelButtonTemplate")
  refresh:SetSize(102, 24)
  refresh:SetPoint("LEFT", printBtn, "RIGHT", 12, 0)
  refresh:SetText(self:Tr("PUG_REFRESH"))
  refresh:SetScript("OnClick", function() addon:RefreshPugWindow() end)
  f.refresh = refresh

  local close = CreateFrame("Button", nil, actionBar, "UIPanelButtonTemplate")
  close:SetSize(102, 24)
  close:SetPoint("LEFT", refresh, "RIGHT", 12, 0)
  close:SetText(CLOSE or "Close")
  close:SetScript("OnClick", function() f:Hide() end)
  f.close = close

  self.PugWindow = f
  return f
end

function addon:RefreshPugWindow()
  local f = self.PugWindow or self:CreatePugWindow()
  local pugs, meta = self:ScanRaidPugs()
  WipeRows(f.rows)

  if not meta or not meta.inRaid then
    f.count:SetText(self:Tr("PUG_COUNT_FMT", 0, 0))
    f.empty:SetText(self:Tr("PUG_RAID_ONLY"))
    f.empty:Show()
    f.child:SetWidth(PUG_COL.ROW_W)
    f.child:SetHeight(260)
    return
  end

  f.count:SetText(self:Tr("PUG_COUNT_FMT", #pugs, meta.total or 0))

  if #pugs == 0 then
    f.empty:SetText(self:Tr("PUG_EMPTY"))
    f.empty:Show()
    f.child:SetWidth(PUG_COL.ROW_W)
    f.child:SetHeight(260)
    return
  end

  f.empty:Hide()
  f.child:SetWidth(PUG_COL.ROW_W)
  f.child:SetHeight(math.max(260, #pugs * 26))

  local inspectPending = false
  for i, pug in ipairs(pugs) do
    if pug.itemLevelPending then inspectPending = true end
    local row = f.rows[i]
    if not row then
      row = CreateRow(f.child, i)
      f.rows[i] = row
    end

    local classColor = ClassColor(pug.classFile)
    local canKick = self:CanManagePugRemoval()
    row.pugData = pug
    row.num:SetText(tostring(i))
    row.name:SetText(pug.fullName or pug.name or "?")
    row.name:SetTextColor(classColor.r or 1, classColor.g or 0.82, classColor.b or 0.36)
    row.class:SetText(pug.className or "—")
    row.role:SetText(pug.role or "—")
    row.ilvl:SetText(FormatItemLevel(pug.itemLevel, pug.itemLevelPending))
    row.guild:SetText(pug.guildName or "—")
    row.group:SetText(pug.subgroup and tostring(pug.subgroup) or "—")
    row:SetAlpha(pug.online and 1 or 0.48)
    if row.kick then
      local enabled = canKick and pug.online
      row.kick:Show()
      row.kick:SetEnabled(enabled)
      row.kick:SetAlpha(enabled and 1 or 0.55)
      if row.kick.SetBackdropColor then
        if enabled then
          row.kick:SetBackdropColor(0.42, 0.06, 0.05, 0.82)
          row.kick:SetBackdropBorderColor(0.90, 0.24, 0.18, 0.92)
        else
          row.kick:SetBackdropColor(0.18, 0.08, 0.07, 0.62)
          row.kick:SetBackdropBorderColor(0.45, 0.20, 0.16, 0.72)
        end
      end
      if row.kick.text then row.kick.text:SetTextColor(enabled and 1.0 or 0.72, enabled and 0.74 or 0.50, enabled and 0.58 or 0.44) end
    end
    row:Show()
  end

  -- Inspects go out one at a time, 1.5 s apart. The refresh after INSPECT_READY
  -- comes sooner than that, so without this pass only the first player ever got
  -- an item level and the rest stayed on "…".
  if inspectPending and C_Timer and C_Timer.After and self.RunDebounced then
    self:RunDebounced("pug_inspect_next", 1.6, function()
      if addon.PugWindow and addon.PugWindow:IsShown() then addon:RefreshPugWindow() end
    end)
  end
end

function addon:ShowPugWindow()
  local f = self.PugWindow or self:CreatePugWindow()
  self:RefreshPugWindow()
  f:Show()
end

function addon:TogglePugWindow()
  local f = self.PugWindow or self:CreatePugWindow()
  if f:IsShown() then
    f:Hide()
  else
    self:ShowPugWindow()
  end
end

function addon:PrintRaidPugs()
  local pugs, meta = self:ScanRaidPugs()
  if not meta or not meta.inRaid then
    print((self.printPrefix or "GroupGuard LFG:"), self:Tr("PUG_RAID_ONLY"))
    return
  end

  print((self.printPrefix or "GroupGuard LFG:"), self:Tr("PUG_COUNT_FMT", #pugs, meta.total or 0))
  if #pugs == 0 then
    print((self.printPrefix or "GroupGuard LFG:"), self:Tr("PUG_EMPTY"))
    return
  end

  for i, pug in ipairs(pugs) do
    print(addon:Tr("PUG_PRINT_ROW", i, pug.fullName or pug.name or "?", pug.className or "—", pug.role or "—", FormatItemLevel(pug.itemLevel, pug.itemLevelPending), pug.guildName or "—"))
  end
end

SLASH_GROUPGUARDLFGPUGS1 = "/ggpugs"
SLASH_GROUPGUARDLFGPUGS2 = "/raidpugs"
SlashCmdList.GROUPGUARDLFGPUGS = function()
  if not addon.db and addon.EnsureDB then addon:EnsureDB() end
  addon:TogglePugWindow()
end
