-- GroupGuard LFG — Modules / Applicant Enhancements
-- Adds the compact GroupGuard applicant column while keeping the default applicant list intact.
local addonName, addon = ...

-- An error raised inside a hooksecurefunc callback unwinds through the Blizzard
-- function that was hooked, so everything that function had left to do -- laying
-- out panels, showing tabs, filling rows -- silently never happens. Every hook
-- installed from this file goes through this guard instead.
local function GGHook(target, methodOrFunc, maybeFunc)
  if type(hooksecurefunc) ~= "function" then return false end
  local isGlobal = type(methodOrFunc) == "function"
  local fn = isGlobal and methodOrFunc or maybeFunc
  if type(fn) ~= "function" then return false end
  local label = isGlobal and tostring(target) or tostring(methodOrFunc)
  local guarded = (addon.WrapHookCallback and addon:WrapHookCallback(fn, label)) or fn
  local ok
  if isGlobal then
    ok = pcall(hooksecurefunc, target, guarded)
  else
    if addon.Safe and addon.Safe.CanAccessObject and not addon.Safe.CanAccessObject(target) then return false end
    ok = pcall(hooksecurefunc, target, methodOrFunc, guarded)
  end
  return ok and true or false
end

local C_Timer = C_Timer
local table_concat = table.concat
local math_floor = math.floor
local string_format = string.format

local ROLE_SHORT = { TANK = "T", HEALER = "H", DAMAGER = "DPS", NONE = "-" }
local APPLICATION_DONE = {
  cancelled = true,
  timedout = true,
  inviteaccepted = true,
  invitedeclined = true,
  declined = true,
  declined_full = true,
  declined_delisted = true,
  failed = true,
}

local GG_CONTEXT_COLUMN_WIDTH = 32
local GG_ROLE_ICON_SIZE = 14
local GG_ROLE_ICON_GAP = 1
local GG_ROLE_ICON_MAX_COUNT = 3
local GG_ROLE_COLUMN_WIDTH = (GG_ROLE_ICON_MAX_COUNT * GG_ROLE_ICON_SIZE) + ((GG_ROLE_ICON_MAX_COUNT - 1) * GG_ROLE_ICON_GAP) + 4
local GG_ILVL_MIN_WIDTH = 34
local GG_ILVL_MAX_WIDTH = 38
local GG_RATING_MIN_WIDTH = 44
local GG_RATING_MAX_WIDTH = 52
local GG_MIN_NAME_COLUMN_WIDTH = 72
local GG_ABSOLUTE_MIN_NAME_COLUMN_WIDTH = 48
local GG_ROLE_HEADER_TEXT = "Role"
local GG_CONTEXT_HEADER_TEXT = "GG"
local GG_CONTEXT_EMPTY = ""

local GG_LAYOUT_REASONS = {
  OK = "ok",
  DISABLED = "disabled",
  MISSING_NAME = "missing-name-header",
  MISSING_ROLE = "missing-role-header",
  MISSING_ILVL = "missing-ilvl-header",
  MISSING_ROW_ROLE_ICONS = "missing-row-role-icons",
  UNRECOGNIZED_ROLE_ICONS = "unrecognized-role-icons",
  UNMEASURABLE = "unmeasurable-header-grid",
  INSUFFICIENT = "insufficient-header-width",
}

-- ActivityID -> Raider.IO raid id/difficulty.
-- Difficulty follows Raider.IO progress values: 1 normal, 2 heroic, 3 mythic.
-- Kept local and read-only; no dependency on GroupFinderRio internals.
local RAID_ACTIVITY_MAP = {
  [1189] = { id = 14030, difficulty = 1 }, [1190] = { id = 14030, difficulty = 2 }, [1191] = { id = 14030, difficulty = 3 },
  [1235] = { id = 14663, difficulty = 1 }, [1236] = { id = 14663, difficulty = 2 }, [1237] = { id = 14663, difficulty = 3 },
  [1251] = { id = 14643, difficulty = 1 }, [1252] = { id = 14643, difficulty = 2 }, [1253] = { id = 14643, difficulty = 3 },
  [1505] = { id = 14980, difficulty = 1 }, [1506] = { id = 14980, difficulty = 2 }, [1504] = { id = 14980, difficulty = 3 },
  [1601] = { id = 15522, difficulty = 1 }, [1600] = { id = 15522, difficulty = 2 }, [1602] = { id = 15522, difficulty = 3 },
  [1617] = { id = 16178, difficulty = 1 }, [1618] = { id = 16178, difficulty = 2 }, [1619] = { id = 16178, difficulty = 3 },
  [1772] = { id = 16340, difficulty = 1 }, [1773] = { id = 16340, difficulty = 2 }, [1774] = { id = 16340, difficulty = 3 },
  [1775] = { id = 16340, difficulty = 1 }, [1776] = { id = 16340, difficulty = 2 }, [1777] = { id = 16340, difficulty = 3 },
  [1778] = { id = 16340, difficulty = 1 }, [1779] = { id = 16340, difficulty = 2 }, [1780] = { id = 16340, difficulty = 3 },
}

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

local function CanAccessTable(value)
  if addon and addon.Safe and addon.Safe.CanAccessTable then return addon.Safe.CanAccessTable(value) end
  if type(value) ~= "table" then return false end
  if type(canaccesstable) == "function" then
    local ok, allowed = pcall(canaccesstable, value)
    if not ok or allowed ~= true then return false end
  end
  if type(issecrettable) == "function" then
    local ok, secret = pcall(issecrettable, value)
    if not ok or secret == true then return false end
  end
  return true
end

local function TableField(t, key)
  if addon and addon.Safe and addon.Safe.TableField then return addon.Safe.TableField(t, key) end
  if not CanAccessTable(t) then return nil end
  local ok, value = pcall(function() return t[key] end)
  if ok and CanReadValue(value) then return value end
  return nil
end

local function FirstTableField(t, keys)
  for i = 1, #keys do
    local value = TableField(t, keys[i])
    if value ~= nil then return value end
  end
  return nil
end

local function SafeNumber(value, fallback)
  if addon and addon.Safe and addon.Safe.Number then return addon.Safe.Number(value, fallback) end
  if not CanReadValue(value) then return fallback end
  if type(value) == "number" then return value end
  local ok, n = pcall(tonumber, value)
  return ok and n or fallback
end

local function SafeText(value)
  if addon and addon.Safe and addon.Safe.Text then return addon.Safe.Text(value) end
  if not CanReadValue(value) then return nil end
  if type(value) == "string" then return value end
  local ok, result = pcall(tostring, value)
  if ok then return result end
  return nil
end

local function SafeBool(value)
  if addon and addon.Safe and addon.Safe.Bool then return addon.Safe.Bool(value) end
  if not CanReadValue(value) then return false end
  return value == true
end

local function ClampText(text, limit)
  text = SafeText(text) or ""
  limit = limit or 96
  if #text > limit then return text:sub(1, limit - 1) .. "…" end
  return text
end

local function FormatNumberCompact(n)
  n = SafeNumber(n, 0) or 0
  if n >= 1000 then return string_format("%.1fk", n / 1000) end
  return string_format("%.0f", n)
end

local function NormalizeRole(role, tank, healer, damage)
  role = SafeText(role)
  if role then role = role:upper() end
  if role == "DAMAGE" then role = "DAMAGER" end
  if role == "TANK" or role == "HEALER" or role == "DAMAGER" then return role end
  if SafeBool(tank) then return "TANK" end
  if SafeBool(healer) then return "HEALER" end
  if SafeBool(damage) then return "DAMAGER" end
  return "NONE"
end

local function GetSpecName(specID)
  specID = SafeNumber(specID, nil)
  if not specID or specID <= 0 or not GetSpecializationInfoByID then return nil end
  local values = { pcall(GetSpecializationInfoByID, specID) }
  if not values[1] then return nil end
  return SafeText(values[3]) or SafeText(values[2])
end

local function GetApplicantInfoSafe(applicantID)
  if addon and addon.LFG_API_GetApplicantInfo then
    return addon:LFG_API_GetApplicantInfo(applicantID)
  end
  return nil
end

local function GetApplicantsSafe()
  if addon and addon.LFG_API_GetApplicants then
    return addon:LFG_API_GetApplicants()
  end
  return {}
end

local function GetActiveEntryInfoSafe()
  if addon and addon.LFG_API_GetActiveEntryInfo then
    return addon:LFG_API_GetActiveEntryInfo()
  end
  if not (C_LFGList and C_LFGList.GetActiveEntryInfo) then return nil end
  local ok, entry = pcall(C_LFGList.GetActiveEntryInfo)
  return (ok and type(entry) == "table") and entry or nil
end

local function GetActivityInfoSafe(activityID)
  if addon and addon.LFG_API_GetActivityInfoTable then
    return addon:LFG_API_GetActivityInfoTable(activityID)
  end
  if C_LFGList and C_LFGList.GetActivityInfoTable then
    local ok, info = pcall(C_LFGList.GetActivityInfoTable, activityID)
    if ok and type(info) == "table" then return info end
  end
  return nil
end

local function GetActiveActivityIDs()
  local entry = GetActiveEntryInfoSafe()
  if type(entry) ~= "table" then return {}, nil end
  local ids, seen = {}, {}
  local function add(value)
    local id = SafeNumber(value, nil)
    if id and not seen[id] then
      seen[id] = true
      ids[#ids + 1] = id
    end
  end
  local function scan(value, depth)
    if (depth or 0) > 2 then return end
    local valueType = type(value)
    if valueType == "number" or valueType == "string" then
      if CanReadValue(value) then add(value) end
    elseif valueType == "table" and CanAccessTable(value) then
      local keys = { "activityID", "activityId", "id", "ID" }
      for i = 1, #keys do
        local candidate = addon.Safe and addon.Safe.TableField and addon.Safe.TableField(value, keys[i]) or nil
        local id = SafeNumber(candidate, nil)
        if id then add(id) break end
      end
      for _, child in pairs(value) do scan(child, (depth or 0) + 1) end
    end
  end
  scan(TableField(entry, "activityIDs"), 0)
  scan(TableField(entry, "activityIds"), 0)
  scan(TableField(entry, "activities"), 0)
  scan(TableField(entry, "activityInfo"), 0)
  add(FirstTableField(entry, { "activityID", "activityId" }))
  return ids, entry
end

local function GetActivityCategoryID(activityID, entry)
  local entryCat = SafeNumber(entry and entry.categoryID, nil)
  if entryCat ~= nil then return entryCat end
  activityID = SafeNumber(activityID, nil)
  local info = activityID and GetActivityInfoSafe(activityID) or nil
  return SafeNumber(info and info.categoryID, nil)
end

local function ActivityTextLooksLikeDungeon(text)
  text = SafeText(text)
  if not text then return false end
  local lower = text:lower()
  return lower:find("dungeon", 1, true) ~= nil
      or lower:find("mythic+", 1, true) ~= nil
      or lower:find("mythic plus", 1, true) ~= nil
      or lower:find("keystone", 1, true) ~= nil
      or lower:find("підзем", 1, true) ~= nil
      or lower:find("ключ", 1, true) ~= nil
end

local function ActivityTextLooksLikeRaid(text)
  text = SafeText(text)
  if not text then return false end
  local lower = text:lower()
  return lower:find("raid", 1, true) ~= nil
      or lower:find("рейд", 1, true) ~= nil
end

local function IsDungeonActivity(activityID, entry)
  activityID = SafeNumber(activityID, nil)
  local info = activityID and GetActivityInfoSafe(activityID) or nil
  if type(info) == "table" and SafeBool(info.isMythicPlusActivity) then return true end
  local cat = GetActivityCategoryID(activityID, entry)
  if cat ~= nil and GROUP_FINDER_CATEGORY_ID_DUNGEONS ~= nil and cat == GROUP_FINDER_CATEGORY_ID_DUNGEONS then return true end
  local text = info and (SafeText(info.fullName) or SafeText(info.shortName) or SafeText(info.name))
  return ActivityTextLooksLikeDungeon(text)
end

-- Blizzard defines a constant for dungeons (2) but none for raids (3), so the
-- category check never matched and raids were recognized only by their text.
local function RaidCategoryID()
  return GROUP_FINDER_CATEGORY_ID_RAIDS or 3
end

local function IsRaidActivity(activityID, entry)
  -- Prefer Blizzard's current activity metadata over the static Raider.IO map.  The
  -- map can go stale between seasons/PTR builds and previously caused Mythic+
  -- applicants to show raid-like values such as 1/1 in the GG column.
  activityID = SafeNumber(activityID, nil)
  local info = activityID and GetActivityInfoSafe(activityID) or nil
  local cat = GetActivityCategoryID(activityID, entry)
  if IsDungeonActivity(activityID, entry) then return false end
  if type(info) == "table" and SafeBool(info.isCurrentRaidActivity) then return true end
  if cat ~= nil and cat == RaidCategoryID() then return true end
  local text = info and (SafeText(info.fullName) or SafeText(info.shortName) or SafeText(info.name))
  if ActivityTextLooksLikeRaid(text) then return true end
  return activityID ~= nil and RAID_ACTIVITY_MAP[activityID] ~= nil
end

local DUNGEON_RUN_LEVEL_KEYS = {
  "bestRunLevel", "runLevel", "level", "bestLevel", "keystoneLevel", "mythicLevel", "bestKeystoneLevel", "bestMythicLevel"
}
local DUNGEON_MAP_SCORE_KEYS = {
  "mapScore", "dungeonScore", "score", "bestRunScore", "bestScore"
}
local DUNGEON_INCREMENT_KEYS = {
  "bestLevelIncrement", "levelIncrement", "increment"
}

local function ReadNumberDeep(t, keys, depth)
  if not CanAccessTable(t) or (depth or 0) > 3 then return nil end
  for _, key in ipairs(keys or {}) do
    local value = SafeNumber(t[key], nil)
    if value ~= nil then return value end
  end
  for _, value in pairs(t) do
    if type(value) == "table" then
      local nested = ReadNumberDeep(value, keys, (depth or 0) + 1)
      if nested ~= nil then return nested end
    end
  end
  return nil
end

local function ReadTextDeep(t, keys, depth)
  if not CanAccessTable(t) or (depth or 0) > 2 then return nil end
  for _, key in ipairs(keys or {}) do
    local value = SafeText(t[key])
    if value and value ~= "" then return value end
  end
  for _, value in pairs(t) do
    if type(value) == "table" then
      local nested = ReadTextDeep(value, keys, (depth or 0) + 1)
      if nested then return nested end
    end
  end
  return nil
end

local function NormalizeDungeonScoreInfo(scoreInfo, activityID, source)
  if type(scoreInfo) ~= "table" then return nil end
  local raw = type(scoreInfo.raw) == "table" and scoreInfo.raw or scoreInfo
  local runLevel = SafeNumber(scoreInfo.bestRunLevel, nil) or ReadNumberDeep(raw, DUNGEON_RUN_LEVEL_KEYS, 0) or 0
  local mapScore = SafeNumber(scoreInfo.mapScore, nil) or ReadNumberDeep(raw, DUNGEON_MAP_SCORE_KEYS, 0) or 0
  if runLevel <= 0 and mapScore <= 0 then return nil end
  return {
    mapScore = mapScore,
    mapName = SafeText(scoreInfo.mapName) or ReadTextDeep(raw, { "mapName", "dungeonName", "name" }, 0),
    bestRunLevel = runLevel,
    finishedSuccess = SafeBool(FirstTableField(scoreInfo, { "finishedSuccess", "wasTimed" }))
      or SafeBool(FirstTableField(raw, { "finishedSuccess", "wasTimed" })),
    bestLevelIncrement = SafeNumber(FirstTableField(scoreInfo, { "bestLevelIncrement", "levelIncrement" }), nil) or ReadNumberDeep(raw, DUNGEON_INCREMENT_KEYS, 0) or 0,
    activityID = SafeNumber(FirstTableField(scoreInfo, { "activityID", "activityId" }), nil) or activityID,
    source = source or SafeText(scoreInfo.source) or "blizzard",
    raw = raw,
  }
end

local function ReadApplicantBestDungeonScore(applicantID, memberIndex)
  if addon and addon.LFG_API_GetApplicantBestDungeonScore then
    return addon:LFG_API_GetApplicantBestDungeonScore(applicantID, memberIndex)
  end
  if not (C_LFGList and C_LFGList.GetApplicantBestDungeonScore) then return nil end
  local ok, result = pcall(C_LFGList.GetApplicantBestDungeonScore, applicantID, memberIndex)
  if ok then return NormalizeDungeonScoreInfo(result, nil, "blizzard-best") end
  return nil
end

local function ReadApplicantDungeonListingScore(applicantID, memberIndex)
  local activityIDs = GetActiveActivityIDs()
  local best

  -- Prefer the active listing value so the GG column stays relevant to the current group.
  for _, activityID in ipairs(activityIDs) do
    local scoreInfo
    if addon and addon.LFG_API_GetApplicantDungeonScoreForListing then
      scoreInfo = addon:LFG_API_GetApplicantDungeonScoreForListing(applicantID, memberIndex, activityID)
    elseif C_LFGList and C_LFGList.GetApplicantDungeonScoreForListing then
      local ok, result = pcall(C_LFGList.GetApplicantDungeonScoreForListing, applicantID, memberIndex, activityID)
      if ok then scoreInfo = NormalizeDungeonScoreInfo(result, activityID, "blizzard") end
    end
    scoreInfo = NormalizeDungeonScoreInfo(scoreInfo, activityID, "blizzard-listing") or scoreInfo
    if type(scoreInfo) == "table" then
      local run = SafeNumber(scoreInfo.bestRunLevel, 0) or 0
      local mapScore = SafeNumber(scoreInfo.mapScore, 0) or 0
      if run > 0 or mapScore > 0 then
        if not best or run > (best.bestRunLevel or 0) or (run == (best.bestRunLevel or 0) and mapScore > (best.mapScore or 0)) then
          best = scoreInfo
        end
      end
    end
  end

  -- Fallback when the exact listing value is unavailable.
  if not best or (SafeNumber(best.bestRunLevel, 0) or 0) <= 0 then
    local fallback = NormalizeDungeonScoreInfo(ReadApplicantBestDungeonScore(applicantID, memberIndex), nil, "blizzard-best")
    if fallback then best = fallback end
  end

  return best
end

local function ReadApplicantMemberStats(applicantID, memberIndex)
  if not (C_LFGList and C_LFGList.GetApplicantMemberStats) then return nil end
  local ok, stats = pcall(C_LFGList.GetApplicantMemberStats, applicantID, memberIndex)
  if ok and type(stats) == "table" then return stats end
  return nil
end

local RAID_PROGRESS_KILL_KEYS = { "kills", "killed", "numKilled", "numBossesKilled", "bossesKilled", "encountersKilled", "numEncountersDefeated", "encountersDefeated", "defeated" }
local RAID_PROGRESS_TOTAL_KEYS = { "total", "bossCount", "numBosses", "totalBosses", "encounterCount", "numEncounters", "totalEncounters", "max", "required" }

local function ReadFirstNumberField(t, keys)
  if not CanAccessTable(t) then return nil end
  for _, key in ipairs(keys or {}) do
    local raw = addon.Safe and addon.Safe.TableField and addon.Safe.TableField(t, key) or nil
    local value = SafeNumber(raw, nil)
    if value ~= nil then return value end
  end
  return nil
end

local function ExtractRaidProgressFromStats(stats, depth)
  if not CanAccessTable(stats) or (depth or 0) > 3 then return nil end
  local kills = ReadFirstNumberField(stats, RAID_PROGRESS_KILL_KEYS)
  local total = ReadFirstNumberField(stats, RAID_PROGRESS_TOTAL_KEYS)
  if kills ~= nil and total ~= nil and total > 0 and kills >= 0 and kills <= total then
    return { text = string_format("%d/%d", math_floor(kills), math_floor(total)), kills = kills, total = total, source = "blizzard-stats" }
  end
  for _, value in pairs(stats) do
    if type(value) == "table" then
      local nested = ExtractRaidProgressFromStats(value, (depth or 0) + 1)
      if nested then return nested end
    end
  end
  return nil
end

local function ReadBlizzardRaidProgress(applicantID, memberIndex)
  local stats = ReadApplicantMemberStats(applicantID, memberIndex)
  local progress = ExtractRaidProgressFromStats(stats, 0)
  if progress and progress.text then return progress end
  return nil
end

local function ReadApplicantMember(applicantID, index)
  local m = addon and addon.LFG_API_GetApplicantMemberInfo and addon:LFG_API_GetApplicantMemberInfo(applicantID, index) or nil
  if type(m) ~= "table" then return nil end

  m.name = SafeText(m.name)
  if not m.name then return nil end
  m.classFilename = SafeText(m.classFilename)
  m.localizedClass = SafeText(m.localizedClass)
  m.level = SafeNumber(m.level, nil)
  m.itemLevel = SafeNumber(m.itemLevel, nil)
  m.honorLevel = SafeNumber(m.honorLevel, nil)
  m.assignedRole = NormalizeRole(m.assignedRole, m.tank, m.healer, m.damage)
  m.relationship = SafeBool(m.relationship)
  m.dungeonScore = SafeNumber(m.dungeonScore, nil)
  m.pvpItemLevel = SafeNumber(m.pvpItemLevel, nil)
  m.factionGroup = SafeText(m.factionGroup)
  m.raceID = SafeNumber(m.raceID, nil)
  m.specID = SafeNumber(m.specID, nil)
  m.specName = GetSpecName(m.specID)
  m.isLeaver = SafeBool(m.isLeaver)
  -- Expensive listing score and stats are read lazily only when the GG column needs them.
  return m
end

local function ResolveApplicantIDFromElementData(ed)
  local Safe = addon and addon.Safe
  if not (Safe and Safe.CanAccessTable and Safe.CanAccessTable(ed) and Safe.TableField) then return nil end
  local keys = { "applicantID", "applicantId", "ApplicantID", "id", "ID" }
  for i = 1, #keys do
    local id = SafeNumber(Safe.TableField(ed, keys[i]), nil)
    if id then return id end
  end
  local nestedKeys = { "applicantInfo", "applicationInfo", "info", "data", "elementData" }
  for i = 1, #nestedKeys do
    local nested = Safe.TableField(ed, nestedKeys[i])
    if Safe.CanAccessTable(nested) then
      local id = ResolveApplicantIDFromElementData(nested)
      if id then return id end
    end
  end
  return nil
end

local function EnumerateApplicantRows()
  local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
  local sb = viewer and viewer.ScrollBox
  if not sb then return nil end
  if addon and addon.SafeEnumerateScrollBoxFrames then return addon:SafeEnumerateScrollBoxFrames(sb) end
  return nil
end

local function GetApplicantIDFromRow(frame)
  local Safe = addon and addon.Safe
  if not (Safe and Safe.CanAccessObject and Safe.CanAccessObject(frame)) then return nil end
  -- Blizzard's fields on the row and its parent win over our remembered ID,
  -- which can be one repaint behind on a recycled row.
  local keys = { "applicantID", "applicantId", "ApplicantID" }
  for i = 1, #keys do
    local id = SafeNumber(Safe.ObjectField and Safe.ObjectField(frame, keys[i]), nil)
    if id then return id end
  end

  local getParent = Safe.ObjectMethod and Safe.ObjectMethod(frame, "GetParent")
  if getParent then
    local okParent, parent = pcall(getParent, frame)
    if okParent and parent and Safe.CanAccessObject(parent) then
      for i = 1, #keys do
        local id = SafeNumber(Safe.ObjectField(parent, keys[i]), nil)
        if id then return id end
      end
    end
  end

  for _, key in ipairs({ "_ggLastApplicantID", "id", "ID" }) do
    local id = SafeNumber(Safe.ObjectField(frame, key), nil)
    if id then return id end
  end

  local ed = addon.SafeGetElementData and addon:SafeGetElementData(frame) or nil
  local fromData = ResolveApplicantIDFromElementData(ed)
  if fromData then return fromData end

  local rows = EnumerateApplicantRows()
  local apps = GetApplicantsSafe()
  if rows and apps and #apps > 0 then
    for index, row in ipairs(rows) do
      if row == frame then
        local id = SafeNumber(apps[index], nil)
        if id and GetApplicantInfoSafe(id) then return id end
      end
    end
  end
  return nil
end

local function IsFontString(obj)
  local Safe = addon and addon.Safe
  if not (Safe and Safe.CanAccessObject and Safe.CanAccessObject(obj)) then return false end
  return Safe.ObjectMethod(obj, "GetText") ~= nil and Safe.ObjectMethod(obj, "SetText") ~= nil
end

local function SafeGetText(fs)
  if not IsFontString(fs) then return nil end
  local method = addon.Safe.ObjectMethod(fs, "GetText")
  local ok, text = pcall(method, fs)
  if ok then return SafeText(text) end
  return nil
end

local function SafeSetText(fs, text)
  if not IsFontString(fs) then return false end
  local method = addon.Safe.ObjectMethod(fs, "SetText")
  if not method then return false end
  return pcall(method, fs, text or "")
end

local function StripLegacySuffix(text)
  text = SafeText(text)
  if not text or text == "" then return text end
  local pos = text:find(" · ", 1, true)
  if pos then return text:sub(1, pos - 1) end
  return text
end

local function ObjectMethod(obj, methodName)
  local Safe = addon and addon.Safe
  if Safe and Safe.ObjectMethod then return Safe.ObjectMethod(obj, methodName) end
  return nil
end

local function ObjectField(obj, key)
  local Safe = addon and addon.Safe
  if Safe and Safe.ObjectField then return Safe.ObjectField(obj, key) end
  return nil
end

local function SetObjectField(obj, key, value)
  local Safe = addon and addon.Safe
  if not (Safe and Safe.CanAccessObject and Safe.CanAccessObject(obj)) then return false end
  return pcall(function() obj[key] = value end)
end

local function HideFontString(fs)
  if IsFontString(fs) then
    SafeSetText(fs, "")
    local hide = ObjectMethod(fs, "Hide")
    if hide then pcall(hide, fs) end
  end
end

local function SafeSetSize(frame, width, height)
  local method = ObjectMethod(frame, "SetSize")
  return method and pcall(method, frame, width, height) or false
end

local function SafeSetWidth(frame, width)
  local method = ObjectMethod(frame, "SetWidth")
  return method and pcall(method, frame, width) or false
end

local function SafeClearAllPoints(frame)
  local method = ObjectMethod(frame, "ClearAllPoints")
  return method and pcall(method, frame) or false
end

local function SafeSetPoint(frame, ...)
  local method = ObjectMethod(frame, "SetPoint")
  return method and pcall(method, frame, ...) or false
end

local function SafeSetHeight(frame, height)
  local method = ObjectMethod(frame, "SetHeight")
  return method and pcall(method, frame, height) or false
end

local function SafeSetFrameLevel(frame, level)
  local method = ObjectMethod(frame, "SetFrameLevel")
  return method and pcall(method, frame, level) or false
end

local function SafeGetFrameLevel(frame)
  local method = ObjectMethod(frame, "GetFrameLevel")
  if not method then return nil end
  local ok, value = pcall(method, frame)
  return ok and SafeNumber(value, nil) or nil
end

local function SafeEnableMouse(frame, enabled)
  local value = enabled and true or false
  for _, methodName in ipairs({ "EnableMouse", "SetMouseClickEnabled", "SetMouseMotionEnabled" }) do
    local method = ObjectMethod(frame, methodName)
    if method then pcall(method, frame, value) end
  end
end

local function SafeSetBackdrop(frame, backdrop)
  local method = ObjectMethod(frame, "SetBackdrop")
  return method and pcall(method, frame, backdrop) or false
end

local function SafeSetBackdropColor(frame, r, g, b, a)
  local method = ObjectMethod(frame, "SetBackdropColor")
  if method then pcall(method, frame, r, g, b, a) end
end

local function SafeSetBackdropBorderColor(frame, r, g, b, a)
  local method = ObjectMethod(frame, "SetBackdropBorderColor")
  if method then pcall(method, frame, r, g, b, a) end
end

local function SafeCreateFrame(kind, name, parent, template)
  if type(CreateFrame) ~= "function" then return nil end
  if parent and addon.Safe and addon.Safe.CanAccessObject and not addon.Safe.CanAccessObject(parent) then return nil end
  local ok, frame = pcall(CreateFrame, kind or "Frame", name, parent, template)
  if not ok then return nil end
  if addon.Safe and addon.Safe.CanAccessObject and not addon.Safe.CanAccessObject(frame) then return nil end
  return frame
end

local FindItemLevelFontString
local SafeGetHeightValue

local function CanPositionObject(obj)
  return ObjectMethod(obj, "GetLeft") ~= nil and ObjectMethod(obj, "GetRight") ~= nil
end

local function SafeGetLeft(obj)
  local method = ObjectMethod(obj, "GetLeft")
  if not method then return nil end
  local ok, value = pcall(method, obj)
  return ok and SafeNumber(value, nil) or nil
end

local function SafeGetRight(obj)
  local method = ObjectMethod(obj, "GetRight")
  if not method then return nil end
  local ok, value = pcall(method, obj)
  return ok and SafeNumber(value, nil) or nil
end

local function SafeGetWidthValue(obj)
  local method = ObjectMethod(obj, "GetWidth")
  if not method then return nil end
  local ok, value = pcall(method, obj)
  return ok and SafeNumber(value, nil) or nil
end

-- GetLeft()/GetRight()/GetWidth() are expressed in the *object's own* coordinate
-- space. The column headers live on the ApplicationViewer while the applicant
-- rows live inside the ScrollBox, so both are normalized to screen units.
local function SafeGetEffectiveScale(obj)
  local method = ObjectMethod(obj, "GetEffectiveScale")
  if method then
    local ok, value = pcall(method, obj)
    value = ok and SafeNumber(value, nil) or nil
    if value and value > 0 then return value end
  end
  return 1
end

local function ScreenLeft(obj)
  local value = SafeGetLeft(obj)
  if not value then return nil end
  return value * SafeGetEffectiveScale(obj)
end

local function ScreenRight(obj)
  local value = SafeGetRight(obj)
  if not value then return nil end
  return value * SafeGetEffectiveScale(obj)
end

local function SafeSetDrawLayer(region, layer, sublevel)
  local method = ObjectMethod(region, "SetDrawLayer")
  if method then pcall(method, region, layer, sublevel or 0) end
end

local function SafeShow(region)
  local method = ObjectMethod(region, "Show")
  if method then pcall(method, region) end
end

local function SafeGetObjectType(obj)
  local method = ObjectMethod(obj, "GetObjectType")
  if method then
    local ok, kind = pcall(method, obj)
    if ok then return SafeText(kind) end
  end
  return nil
end

local function SafeGetName(obj)
  local method = ObjectMethod(obj, "GetName")
  if method then
    local ok, name = pcall(method, obj)
    if ok then return SafeText(name) end
  end
  return nil
end

local function IsRegionShown(obj)
  local method = ObjectMethod(obj, "IsShown")
  if method then
    local ok, shown = pcall(method, obj)
    if ok then return SafeBool(shown) end
  end
  return true
end

local function GetRegionTextureHint(obj)
  if not obj then return nil end
  local parts = {}
  if type(obj.GetAtlas) == "function" then
    local ok, atlas = pcall(obj.GetAtlas, obj)
    atlas = ok and SafeText(atlas) or nil
    if atlas then parts[#parts + 1] = atlas end
  end
  if type(obj.GetTexture) == "function" then
    local ok, texture = pcall(obj.GetTexture, obj)
    texture = ok and SafeText(texture) or nil
    if texture then parts[#parts + 1] = texture end
  end
  local name = SafeGetName(obj)
  if name then parts[#parts + 1] = name end
  return #parts > 0 and table_concat(parts, " "):lower() or nil
end

local function GuessRolePriorityFromText(text)
  text = SafeText(text)
  if not text then return nil end
  text = text:lower()
  if text:find("tank", 1, true) then return 1 end
  if text:find("heal", 1, true) or text:find("healer", 1, true) then return 2 end
  if text:find("damage", 1, true) or text:find("damager", 1, true) or text:find("dps", 1, true) then return 3 end
  return nil
end

local function IsLikelyRoleRegion(obj)
  if not CanPositionObject(obj) or IsFontString(obj) or not IsRegionShown(obj) then return false end
  local width = SafeGetWidthValue(obj)
  local height = SafeGetHeightValue(obj)
  if width and (width < 8 or width > 32) then return false end
  if height and (height < 8 or height > 32) then return false end

  local kind = SafeGetObjectType(obj)
  local hint = GetRegionTextureHint(obj)
  if hint then
    if hint:find("role", 1, true) or hint:find("tank", 1, true) or hint:find("heal", 1, true) or hint:find("dps", 1, true) or hint:find("damager", 1, true) or hint:find("lfgrole", 1, true) or hint:find("ui%-lfg%-icon%-roles") then
      return true
    end
  end
  if kind == "Texture" then return true end
  if type(obj.GetNormalTexture) == "function" or type(obj.GetTexture) == "function" then return true end
  return false
end

local function AddRoleIconCandidate(list, seen, obj, priority, source)
  if not IsLikelyRoleRegion(obj) or seen[obj] then return end
  local width = SafeGetWidthValue(obj)
  local height = SafeGetHeightValue(obj)
  if width and (width < 8 or width > 32) then return end
  if height and (height < 8 or height > 32) then return end
  seen[obj] = true
  list[#list + 1] = {
    region = obj,
    priority = priority or GuessRolePriorityFromText(source) or GuessRolePriorityFromText(GetRegionTextureHint(obj)) or 50,
    source = source,
    left = SafeGetLeft(obj) or 0,
  }
end

local function DetectRoleIconsForApplicantRow(frame)
  if not frame then return nil, GG_LAYOUT_REASONS.MISSING_ROW_ROLE_ICONS end
  local icons = {}

  -- Blizzard_GroupFinder exposes the applicant role buttons through stable
  -- parent keys (RoleIcon1..RoleIcon3).  Use them directly instead of scanning
  -- regions by size/texture: the geometric scan picked up unrelated art, and
  -- iterating the frame table with pairs() is no longer safe in 12.x because of
  -- private script objects.
  for index = 1, GG_ROLE_ICON_MAX_COUNT do
    local obj = ObjectField(frame, "RoleIcon" .. index)
    if obj and CanPositionObject(obj) and IsRegionShown(obj) then
      icons[#icons + 1] = obj
    end
  end

  if #icons == 0 then
    -- Legacy/other clients: still only explicit, named keys.
    local orderedKeys = {
      { "TankIcon", 1 }, { "TankRoleIcon", 1 }, { "RoleIconTank", 1 },
      { "HealerIcon", 2 }, { "HealIcon", 2 }, { "HealerRoleIcon", 2 }, { "RoleIconHealer", 2 },
      { "DamagerIcon", 3 }, { "DamageIcon", 3 }, { "DPSIcon", 3 }, { "DpsIcon", 3 }, { "RoleIconDamager", 3 },
      { "RoleIcon", 50 }, { "RoleTexture", 50 }, { "RoleIconTexture", 50 },
    }
    local seen = {}
    local candidates = {}
    for _, item in ipairs(orderedKeys) do
      local obj = ObjectField(frame, item[1])
      if obj and not seen[obj] and CanPositionObject(obj) and IsRegionShown(obj) and not IsFontString(obj) then
        seen[obj] = true
        candidates[#candidates + 1] = { region = obj, priority = item[2], left = SafeGetLeft(obj) or 0 }
      end
    end
    table.sort(candidates, function(a, b)
      if a.priority ~= b.priority then return a.priority < b.priority end
      return (a.left or 0) < (b.left or 0)
    end)
    for _, entry in ipairs(candidates) do icons[#icons + 1] = entry.region end
  end

  if #icons == 0 then return nil, GG_LAYOUT_REASONS.MISSING_ROW_ROLE_ICONS end
  if #icons > GG_ROLE_ICON_MAX_COUNT then return nil, GG_LAYOUT_REASONS.UNRECOGNIZED_ROLE_ICONS end
  return icons, nil
end

local function FindRoleRegion(frame)
  local icons = DetectRoleIconsForApplicantRow(frame)
  return type(icons) == "table" and icons[1] or nil
end

-- Resolve the stock data font strings by parent key only.  The previous
-- implementation fell back to "find any region whose digits land in range",
-- which happily returned the Mythic+ rating font string for the iLvl column
-- (and vice versa) and produced the swapped/garbled numbers in the grid.
local function FindFontStringByKeys(frame, keys)
  if not frame then return nil end
  for _, key in ipairs(keys) do
    local fs = ObjectField(frame, key)
    if IsFontString(fs) then return fs end
  end
  return nil
end

local ILVL_FONTSTRING_KEYS = {
  "ItemLevel", "ItemLevelText", "Ilvl", "iLvl", "ILvl",
  "ItemLevelFontString", "PlayerItemLevel", "PlayerItemLevelText",
}
local RATING_FONTSTRING_KEYS = {
  "Rating", "RatingText", "Score", "ScoreText", "DungeonScore", "DungeonScoreText",
}

FindItemLevelFontString = function(frame)
  return FindFontStringByKeys(frame, ILVL_FONTSTRING_KEYS)
end

local function FindRatingFontString(frame)
  return FindFontStringByKeys(frame, RATING_FONTSTRING_KEYS)
end


local function FindHeaderFontStringByText(parent, texts)
  if not parent then return nil end
  local wanted = {}
  for _, text in pairs(texts or {}) do
    if text and text ~= "" then wanted[text:lower()] = true end
  end
  local function checkObject(obj)
    if IsFontString(obj) then
      local text = SafeGetText(obj)
      if text and wanted[text:lower()] then return obj end
    end
    local getText = ObjectMethod(obj, "GetText")
    if getText then
      local ok, text = pcall(getText, obj)
      text = ok and SafeText(text) or nil
      if text and wanted[text:lower()] then return obj end
    end
    local getRegions = ObjectMethod(obj, "GetRegions")
    if getRegions then
      local ok, regions = pcall(function() return { getRegions(obj) } end)
      if ok then
        for _, region in ipairs(regions) do
          local found = checkObject(region)
          if found then return found end
        end
      end
    end
    return nil
  end
  local found = checkObject(parent)
  if found then return found end
  local getChildren = ObjectMethod(parent, "GetChildren")
  if getChildren then
    local ok, children = pcall(function() return { getChildren(parent) } end)
    if ok then
      for _, child in ipairs(children) do
        found = checkObject(child)
        if found then return found end
      end
    end
  end
  return nil
end

local function GetHeaderOwner(fs)
  if not fs then return nil end
  local getType = ObjectMethod(fs, "GetObjectType")
  if getType then
    local ok, kind = pcall(getType, fs)
    kind = ok and SafeText(kind) or nil
    if kind and kind ~= "FontString" then return fs end
  end
  local getParent = ObjectMethod(fs, "GetParent")
  if getParent then
    local ok, parent = pcall(getParent, fs)
    if ok and addon.Safe.CanAccessObject(parent) then return parent end
  end
  return nil
end

local APPLICANT_LAYOUT_RESTORE = setmetatable({}, { __mode = "k" })

local function ClampNumber(value, minValue, maxValue, fallback)
  value = SafeNumber(value, fallback)
  if value == nil then value = fallback or minValue end
  if minValue and value < minValue then return minValue end
  if maxValue and value > maxValue then return maxValue end
  return value
end

SafeGetHeightValue = function(obj)
  local method = ObjectMethod(obj, "GetHeight")
  if not method then return nil end
  local ok, value = pcall(method, obj)
  return ok and SafeNumber(value, nil) or nil
end

local function SafeGetNumPoints(obj)
  local method = ObjectMethod(obj, "GetNumPoints")
  if not method then return 0 end
  local ok, value = pcall(method, obj)
  return ok and (SafeNumber(value, 0) or 0) or 0
end

-- IMPORTANT: only geometry is ever saved/restored here.
--
-- The previous version also captured GetText() and wrote it back on restore.
-- ScrollBox rows are recycled, and the saved state survived until the next
-- restore, so a row could be handed a *different* applicant and then have the
-- previous applicant's item level / rating pushed back onto it after Blizzard
-- had already filled in the correct numbers.  That is the "shifted data" in the
-- applicant grid.  Blizzard owns the text of its own font strings; we only
-- move them.
local function SaveObjectLayout(obj)
  if not obj or APPLICANT_LAYOUT_RESTORE[obj] then return end
  -- An object with no anchors yet has not been laid out by Blizzard. Recording
  -- that as its "pristine" state meant a later restore cleared every point and
  -- put nothing back, so the header silently vanished for the rest of the
  -- session. Saving is deferred until real geometry exists.
  local pointCount = SafeGetNumPoints(obj)
  if pointCount < 1 then return end

  local isFontString = IsFontString(obj)
  local state = {
    isFontString = isFontString,
    points = {},
  }
  -- Blizzard's applicant font strings auto-size to their text.  Writing a
  -- measured width back on restore froze them at whatever the previous value
  -- happened to be and truncated longer numbers, so only frames keep a size.
  if not isFontString then
    state.width = SafeGetWidthValue(obj)
    state.height = SafeGetHeightValue(obj)
  end
  local getPoint = ObjectMethod(obj, "GetPoint")
  if getPoint then
    for i = 1, pointCount do
      local ok, point, relativeTo, relativePoint, xOfs, yOfs = pcall(getPoint, obj, i)
      if ok and point then
        state.points[#state.points + 1] = { point, relativeTo, relativePoint, xOfs or 0, yOfs or 0 }
      end
    end
  end
  -- If every GetPoint call failed we still know nothing usable; storing an
  -- empty state would strand the object unanchored on restore.
  if #state.points < 1 then return end
  APPLICANT_LAYOUT_RESTORE[obj] = state
end

local function RestoreObjectLayout(obj)
  local state = obj and APPLICANT_LAYOUT_RESTORE[obj]
  if not state then return end
  -- Only drop the current anchors when there are saved ones to put back.
  if not state.points or #state.points < 1 then
    APPLICANT_LAYOUT_RESTORE[obj] = nil
    return
  end
  SafeClearAllPoints(obj)
  if state.isFontString then
    -- Hand auto-sizing back to the font string.
    SafeSetWidth(obj, 0)
    SafeSetHeight(obj, 0)
  elseif state.width and state.height and ObjectMethod(obj, "SetSize") then
    SafeSetSize(obj, state.width, state.height)
  else
    if state.width then SafeSetWidth(obj, state.width) end
    if state.height then SafeSetHeight(obj, state.height) end
  end
  for _, point in ipairs(state.points or {}) do
    SafeSetPoint(obj, point[1], point[2], point[3], point[4], point[5])
  end
  APPLICANT_LAYOUT_RESTORE[obj] = nil
end

local function SetApplicantLayoutReason(viewer, reason)
  if viewer then viewer._ggApplicantColumnLayoutReason = reason or GG_LAYOUT_REASONS.DISABLED end
end

-- UX: the GG column shows values like "+10" or "3/8" with no explanation
-- anywhere in the UI.  APPLICANT_CONTEXT_COLUMN_TOOLTIP already existed in
-- both locales but was never wired up, so the header now answers "what is
-- this column?" on hover.  Motion only: clicks still pass through, matching
-- Blizzard's own (disabled) column header buttons.
local function EnableHeaderTooltip(frame)
  if not frame or not (addon.Safe and addon.Safe.CanAccessObject and addon.Safe.CanAccessObject(frame)) then return end
  if ObjectField(frame, "_ggHeaderTooltipHooked") == true then return end
  if not SetObjectField(frame, "_ggHeaderTooltipHooked", true) then return end
  local click = ObjectMethod(frame, "SetMouseClickEnabled")
  local motion = ObjectMethod(frame, "SetMouseMotionEnabled")
  local enable = ObjectMethod(frame, "EnableMouse")
  if click then pcall(click, frame, false) end
  if motion then pcall(motion, frame, true) elseif enable then pcall(enable, frame, true) end
  local hookScript = ObjectMethod(frame, "HookScript")
  if not hookScript then return end
  pcall(hookScript, frame, "OnEnter", function(self)
    if not GameTooltip or type(GameTooltip.SetOwner) ~= "function" then return end
    local title = (addon and addon.Tr and addon:Tr("APPLICANT_CONTEXT_COLUMN")) or GG_CONTEXT_HEADER_TEXT
    local body = addon and addon.Tr and addon:Tr("APPLICANT_CONTEXT_COLUMN_TOOLTIP") or nil
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(title, 1.0, 0.82, 0.0)
    if body and body ~= "APPLICANT_CONTEXT_COLUMN_TOOLTIP" then
      GameTooltip:AddLine(body, 0.86, 0.86, 0.86, true)
    end
    GameTooltip:Show()
  end)
  pcall(hookScript, frame, "OnLeave", function()
    if GameTooltip and type(GameTooltip.Hide) == "function" then pcall(GameTooltip.Hide, GameTooltip) end
  end)
end

local function StyleApplicantContextHeaderFrame(frame, templateUsed)
  if not frame then return end
  SafeEnableMouse(frame, false)
  EnableHeaderTooltip(frame)
  -- Prefer the native column style when available.
  if not templateUsed then
    SafeSetBackdrop(frame, {
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true,
      tileSize = 8,
      edgeSize = 8,
      insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    SafeSetBackdropColor(frame, 0.07, 0.07, 0.07, 0.88)
    SafeSetBackdropBorderColor(frame, 0.42, 0.42, 0.42, 0.95)
  end
end

local function EnsureApplicantContextHeaderFrame(viewer)
  if not viewer then return nil end
  local frame = ObjectField(viewer, "_ggContextHeaderFrame")
  if frame then return frame end

  local templates = { "LFGListApplicationViewerColumnHeaderTemplate", "LFGListColumnHeaderButtonTemplate", "LFGListColumnHeaderTemplate", "WhoFrameColumnHeaderTemplate", "ColumnHeaderButtonTemplate", "ColumnHeaderTemplate", "BackdropTemplate" }
  local templateUsed = nil
  for _, template in ipairs(templates) do
    frame = SafeCreateFrame("Button", nil, viewer, template)
    if frame then
      templateUsed = template ~= "BackdropTemplate" and template or nil
      break
    end
  end
  if not frame then
    frame = SafeCreateFrame("Button", nil, viewer, nil)
  end
  if not frame then return nil end

  SetObjectField(viewer, "_ggContextHeaderFrame", frame)
  StyleApplicantContextHeaderFrame(frame, templateUsed)
  SafeSetSize(frame, GG_CONTEXT_COLUMN_WIDTH, 20)
  local baseLevel = SafeGetFrameLevel(viewer) or 1
  SafeSetFrameLevel(frame, baseLevel + 8)

  local frameText = ObjectField(frame, "Text")
  local label = IsFontString(frameText) and frameText or nil
  local getFontString = ObjectMethod(frame, "GetFontString")
  if not label and getFontString then
    local ok, fontString = pcall(getFontString, frame)
    if ok and IsFontString(fontString) then label = fontString end
  end
  local createFontString = ObjectMethod(frame, "CreateFontString")
  if not label and createFontString then
    local ok, created = pcall(createFontString, frame, nil, "OVERLAY", "GameFontNormalSmall")
    if ok then label = created end
  end
  if label then
    SetObjectField(viewer, "_ggContextHeader", label)
    local justifyH = ObjectMethod(label, "SetJustifyH"); if justifyH then pcall(justifyH, label, "CENTER") end
    local justifyV = ObjectMethod(label, "SetJustifyV"); if justifyV then pcall(justifyV, label, "MIDDLE") end
    local setColor = ObjectMethod(label, "SetTextColor"); if setColor then pcall(setColor, label, 1.0, 0.82, 0.0) end
    SafeSetDrawLayer(label, "OVERLAY", 7)
    SafeClearAllPoints(label)
    SafeSetPoint(label, "CENTER", frame, "CENTER", 0, 0)
  end

  return frame
end

local function SetHeaderText(header, owner, text)
  text = text or ""
  if IsFontString(header) then
    SafeSetText(header, text)
    if type(header.SetJustifyH) == "function" then pcall(header.SetJustifyH, header, "CENTER") end
  elseif header and type(header.SetText) == "function" then
    pcall(header.SetText, header, text)
  end
  if owner then
    if owner.Text and IsFontString(owner.Text) then
      SafeSetText(owner.Text, text)
      if type(owner.Text.SetJustifyH) == "function" then pcall(owner.Text.SetJustifyH, owner.Text, "CENTER") end
    end
    if owner.Label and IsFontString(owner.Label) then
      SafeSetText(owner.Label, text)
      if type(owner.Label.SetJustifyH) == "function" then pcall(owner.Label.SetJustifyH, owner.Label, "CENTER") end
    end
    if type(owner.SetText) == "function" then pcall(owner.SetText, owner, text) end
  end
end

local function GetHeaderHeight(owner, fallback)
  if owner and type(owner.GetHeight) == "function" then
    local ok, h = pcall(owner.GetHeight, owner)
    h = ok and SafeNumber(h, nil) or nil
    if h and h > 0 then return h end
  end
  return fallback or 18
end

local function CanUseHeaderOwner(owner, viewer)
  if not owner or owner == viewer then return false end
  if type(owner.SetPoint) ~= "function" or type(owner.ClearAllPoints) ~= "function" or type(owner.SetWidth) ~= "function" then return false end
  local left, right = SafeGetLeft(owner), SafeGetRight(owner)
  return left ~= nil and right ~= nil and right > left
end

local function MakeHeaderRecord(viewer, header)
  local owner = GetHeaderOwner(header)
  if owner == viewer then owner = nil end
  return { text = header, owner = owner }
end

local function HeaderRecordIsValid(record, viewer, required)
  if not record or not CanUseHeaderOwner(record.owner, viewer) then return not required end
  return true
end

local RestoreHeaderRecord

-- Prefer the stable Blizzard parent keys; the localized-label search is only a
-- fallback for older/modified clients.  Matching on text also matched headers
-- that were currently hidden, which is why a Rating column was reserved on
-- listings that have no rating at all.
local function MakeHeaderRecordFromButton(viewer, button, fallbackTexts)
  if not (button and CanUseHeaderOwner(button, viewer)) then
    return MakeHeaderRecord(viewer, FindHeaderFontStringByText(viewer, fallbackTexts))
  end
  local label = button.Label
  if not IsFontString(label) and type(button.GetFontString) == "function" then
    local ok, fs = pcall(button.GetFontString, button)
    if ok and IsFontString(fs) then label = fs end
  end
  return { text = IsFontString(label) and label or nil, owner = button }
end

local function ResolveApplicantColumnHeaders(viewer)
  if not viewer then return nil, GG_LAYOUT_REASONS.UNMEASURABLE end
  local ratingShown = viewer.RatingColumnHeader ~= nil and IsRegionShown(viewer.RatingColumnHeader) or false
  local cached = viewer._ggApplicantHeaderRefs
  if cached and cached.ratingShown == ratingShown
    and HeaderRecordIsValid(cached.name, viewer, true) and HeaderRecordIsValid(cached.role, viewer, true)
    and HeaderRecordIsValid(cached.ilvl, viewer, true) and HeaderRecordIsValid(cached.rating, viewer, false) then
    return cached, nil
  end

  local refs = {
    ratingShown = ratingShown,
    name = MakeHeaderRecordFromButton(viewer, viewer.NameColumnHeader, { NAME, "Name", "Ім'я", "Ім’я", "Імя" }),
    role = MakeHeaderRecordFromButton(viewer, viewer.RoleColumnHeader, { ROLE, "Role", "R", "Роль" }),
    ilvl = MakeHeaderRecordFromButton(viewer, viewer.ItemLevelColumnHeader, { ITEM_LEVEL_ABBR, "iLvl", "ilvl", "ILvl", "Item Level", "Рівень предметів" }),
    rating = nil,
  }
  if ratingShown then
    refs.rating = MakeHeaderRecordFromButton(viewer, viewer.RatingColumnHeader, { RATING, "Rating", "Score", "Рейтинг" })
  elseif viewer.RatingColumnHeader == nil then
    -- Unknown client layout: fall back to the text search.
    local byText = MakeHeaderRecord(viewer, FindHeaderFontStringByText(viewer, { RATING, "Rating", "Score", "Рейтинг" }))
    if byText and byText.owner and IsRegionShown(byText.owner) then refs.rating = byText end
  end

  viewer._ggApplicantColumnFound = {
    name = refs.name and refs.name.owner ~= nil,
    role = refs.role and refs.role.owner ~= nil,
    ilvl = refs.ilvl and refs.ilvl.owner ~= nil,
    rating = refs.rating and refs.rating.owner ~= nil,
  }

  if not HeaderRecordIsValid(refs.name, viewer, true) then return nil, GG_LAYOUT_REASONS.MISSING_NAME end
  if not HeaderRecordIsValid(refs.role, viewer, true) then return nil, GG_LAYOUT_REASONS.MISSING_ROLE end
  if not HeaderRecordIsValid(refs.ilvl, viewer, true) then return nil, GG_LAYOUT_REASONS.MISSING_ILVL end
  if not HeaderRecordIsValid(refs.rating, viewer, false) then refs.rating = nil end

  -- The column set changed (e.g. Rating appeared/disappeared).  Give the old
  -- headers their stock geometry back before we adopt the new set, otherwise
  -- a dropped header would keep our width and anchor forever.
  local previous = viewer._ggApplicantHeaderRefs
  if previous and previous ~= refs then
    RestoreHeaderRecord(previous.name)
    RestoreHeaderRecord(previous.role)
    RestoreHeaderRecord(previous.ilvl)
    RestoreHeaderRecord(previous.rating)
  end

  viewer._ggApplicantHeaderRefs = refs
  return refs, nil
end

local function SaveHeaderRecord(record)
  if not record then return end
  SaveObjectLayout(record.owner)
  SaveObjectLayout(record.text)
  if record.owner then
    SaveObjectLayout(record.owner.Text)
    SaveObjectLayout(record.owner.Label)
  end
end

RestoreHeaderRecord = function(record)
  if not record then return end
  RestoreObjectLayout(record.owner)
  RestoreObjectLayout(record.text)
  if record.owner then
    RestoreObjectLayout(record.owner.Text)
    RestoreObjectLayout(record.owner.Label)
  end
end

local function RestoreApplicantHeaderGrid(viewer)
  if not viewer then return end
  local refs = viewer._ggApplicantHeaderRefs
  if refs then
    RestoreHeaderRecord(refs.name)
    RestoreHeaderRecord(refs.role)
    RestoreHeaderRecord(refs.ilvl)
    RestoreHeaderRecord(refs.rating)
  end
  viewer._ggApplicantColumnLayout = nil
  viewer._ggHeaderSignature = nil
  viewer._ggRoleStackEnabled = nil
  viewer._ggRoleIconRows = nil
  viewer._ggMaxRoleIconsDetected = nil
  viewer._ggRoleStackFallbackReason = nil
  RestoreObjectLayout(viewer._ggContextHeader)
  RestoreObjectLayout(viewer._ggContextHeaderFrame)
  if viewer._ggContextHeader and type(viewer._ggContextHeader.Hide) == "function" then pcall(viewer._ggContextHeader.Hide, viewer._ggContextHeader) end
  if viewer._ggContextHeaderFrame and type(viewer._ggContextHeaderFrame.Hide) == "function" then pcall(viewer._ggContextHeaderFrame.Hide, viewer._ggContextHeaderFrame) end
end

local function HideApplicantContextHeader(viewer, reason)
  viewer = viewer or (LFGListFrame and LFGListFrame.ApplicationViewer)
  if not viewer then return end
  reason = reason or GG_LAYOUT_REASONS.DISABLED
  RestoreApplicantHeaderGrid(viewer)
  SetApplicantLayoutReason(viewer, reason)
  if reason == GG_LAYOUT_REASONS.MISSING_ROW_ROLE_ICONS or reason == GG_LAYOUT_REASONS.UNRECOGNIZED_ROLE_ICONS then
    viewer._ggRoleStackFallbackReason = reason
  end
end

local function ReflowApplicantColumnHeaders(viewer, headerFrame)
  if not (viewer and headerFrame) then return false end

  local refs, reason = ResolveApplicantColumnHeaders(viewer)
  if not refs then
    HideApplicantContextHeader(viewer, reason or GG_LAYOUT_REASONS.UNMEASURABLE)
    return false
  end

  local nameOwner, roleOwner, ilvlOwner = refs.name.owner, refs.role.owner, refs.ilvl.owner
  local ratingOwner = refs.rating and refs.rating.owner or nil
  if not (CanUseHeaderOwner(nameOwner, viewer) and CanUseHeaderOwner(roleOwner, viewer) and CanUseHeaderOwner(ilvlOwner, viewer)) then
    HideApplicantContextHeader(viewer, GG_LAYOUT_REASONS.UNMEASURABLE)
    return false
  end

  local nameLeft = SafeGetLeft(nameOwner)
  local lastRight = ratingOwner and SafeGetRight(ratingOwner) or SafeGetRight(ilvlOwner)
  if not (nameLeft and lastRight and lastRight > nameLeft) then
    HideApplicantContextHeader(viewer, GG_LAYOUT_REASONS.UNMEASURABLE)
    return false
  end

  local ilvlMeasured = SafeGetWidthValue(ilvlOwner) or ((SafeGetRight(ilvlOwner) or 0) - (SafeGetLeft(ilvlOwner) or 0))
  local ratingMeasured = ratingOwner and (SafeGetWidthValue(ratingOwner) or ((SafeGetRight(ratingOwner) or 0) - (SafeGetLeft(ratingOwner) or 0))) or nil
  local ilvlWidth = ClampNumber(ilvlMeasured, GG_ILVL_MIN_WIDTH, GG_ILVL_MAX_WIDTH, 36)
  local ratingWidth = ratingOwner and ClampNumber(ratingMeasured, GG_RATING_MIN_WIDTH, GG_RATING_MAX_WIDTH, 48) or 0
  local roleWidth = GG_ROLE_COLUMN_WIDTH
  local ggWidth = GG_CONTEXT_COLUMN_WIDTH
  local available = lastRight - nameLeft
  local fixedWidth = roleWidth + ggWidth + ilvlWidth + ratingWidth
  local nameWidth = math_floor(available - fixedWidth)

  -- The GG column is part of the requested core applicant grid, not an optional
  -- decoration that should disappear on narrow Blizzard headers.  Compact the
  -- numeric columns first, then drop only optional Rating, and only disable the
  -- layout when the measured header strip is physically too small to keep
  -- Name/R/GG/iLvl separate.
  if nameWidth < GG_MIN_NAME_COLUMN_WIDTH then
    ilvlWidth = GG_ILVL_MIN_WIDTH
    ggWidth = math.min(ggWidth, 32)
    ratingWidth = ratingOwner and GG_RATING_MIN_WIDTH or 0
    fixedWidth = roleWidth + ggWidth + ilvlWidth + ratingWidth
    nameWidth = math_floor(available - fixedWidth)
  end

  if ratingOwner and nameWidth < GG_MIN_NAME_COLUMN_WIDTH then
    ratingOwner = nil
    if refs.rating then refs.rating = nil end
    ratingWidth = 0
    fixedWidth = roleWidth + ggWidth + ilvlWidth
    nameWidth = math_floor(available - fixedWidth)
  end

  if nameWidth < GG_ABSOLUTE_MIN_NAME_COLUMN_WIDTH then
    HideApplicantContextHeader(viewer, GG_LAYOUT_REASONS.INSUFFICIENT)
    return false
  end

  SaveHeaderRecord(refs.name)
  SaveHeaderRecord(refs.role)
  SaveHeaderRecord(refs.ilvl)
  SaveHeaderRecord(refs.rating)
  SaveObjectLayout(headerFrame)
  SaveObjectLayout(viewer._ggContextHeader)

  local headerHeight = GetHeaderHeight(roleOwner, GetHeaderHeight(ilvlOwner, 18))
  local ok = true
  ok = SafeSetWidth(nameOwner, nameWidth) and ok
  ok = SafeSetWidth(roleOwner, roleWidth) and ok
  ok = SafeSetSize(headerFrame, ggWidth, headerHeight) and ok
  ok = SafeSetWidth(ilvlOwner, ilvlWidth) and ok
  if ratingOwner then ok = SafeSetWidth(ratingOwner, ratingWidth) and ok end

  SafeClearAllPoints(roleOwner)
  ok = SafeSetPoint(roleOwner, "LEFT", nameOwner, "RIGHT", 0, 0) and ok
  SafeClearAllPoints(headerFrame)
  ok = SafeSetPoint(headerFrame, "LEFT", roleOwner, "RIGHT", 0, 0) and ok
  SafeClearAllPoints(ilvlOwner)
  ok = SafeSetPoint(ilvlOwner, "LEFT", headerFrame, "RIGHT", 0, 0) and ok
  if ratingOwner then
    SafeClearAllPoints(ratingOwner)
    ok = SafeSetPoint(ratingOwner, "LEFT", ilvlOwner, "RIGHT", 0, 0) and ok
  end

  -- The stock Role header keeps Blizzard's own localized label; overwriting it
  -- with a hardcoded English string broke non-enUS clients and forced us to
  -- restore text we do not own.
  SetHeaderText(viewer._ggContextHeader, headerFrame, GG_CONTEXT_HEADER_TEXT)

  if not ok then
    HideApplicantContextHeader(viewer, GG_LAYOUT_REASONS.UNMEASURABLE)
    return false
  end

  -- Widths above are in the header's own coordinate space (that is what
  -- SetWidth expects).  The column bands, however, are consumed by applicant
  -- rows that live under the ScrollBox and may sit at a different effective
  -- scale, so they are stored in screen units and converted back per row.
  local headerScale = SafeGetEffectiveScale(nameOwner)
  local nameScreenLeft = nameLeft * headerScale
  local function Band(offset, width)
    return { left = nameScreenLeft + (offset * headerScale), right = nameScreenLeft + ((offset + width) * headerScale) }
  end
  local roleLeft = nameWidth
  local ggLeft = roleLeft + roleWidth
  local ilvlLeft = ggLeft + ggWidth
  local ratingLeft = ilvlLeft + ilvlWidth
  viewer._ggApplicantColumnLayout = {
    reason = GG_LAYOUT_REASONS.OK,
    nameOwner = nameOwner,
    roleOwner = roleOwner,
    ggOwner = headerFrame,
    ilvlOwner = ilvlOwner,
    ratingOwner = ratingOwner,
    widths = { name = nameWidth, role = roleWidth, gg = ggWidth, ilvl = ilvlWidth, rating = ratingOwner and ratingWidth or 0 },
    columns = {
      name = Band(0, nameWidth),
      role = Band(roleLeft, roleWidth),
      gg = Band(ggLeft, ggWidth),
      ilvl = Band(ilvlLeft, ilvlWidth),
      rating = ratingOwner and Band(ratingLeft, ratingWidth) or nil,
    },
  }
  viewer._ggApplicantColumnLayoutReason = GG_LAYOUT_REASONS.OK
  viewer._ggApplicantColumnFound = { name = true, role = true, ilvl = true, rating = ratingOwner ~= nil }
  viewer._ggRoleStackEnabled = nil
  viewer._ggRoleIconRows = 0
  viewer._ggMaxRoleIconsDetected = 0
  viewer._ggRoleStackFallbackReason = nil
  return true
end

-- Column bands are screen units; SetPoint offsets are in the row's own units.
local function ColumnOffsets(row, column)
  local rowScreenLeft = ScreenLeft(row)
  if not rowScreenLeft then return nil end
  local scale = SafeGetEffectiveScale(row)
  return (column.left - rowScreenLeft) / scale, (column.right - rowScreenLeft) / scale
end

local function PositionRegionUnderColumn(region, row, column)
  if not (region and row and column) then return false end
  local left, right = ColumnOffsets(row, column)
  if not left then return false end
  SaveObjectLayout(region)
  SafeClearAllPoints(region)
  return SafeSetPoint(region, "CENTER", row, "LEFT", (left + right) / 2, 0)
end

local function PositionFontStringUnderColumn(fs, row, column, padding)
  if not (IsFontString(fs) and row and column) then return false end
  local left, right = ColumnOffsets(row, column)
  if not left then return false end
  padding = padding or 2
  if (right - left) <= (padding * 2) then return false end
  SaveObjectLayout(fs)
  SafeClearAllPoints(fs)
  -- Two horizontal anchors already define the width; calling SetSize as well
  -- froze the font string and truncated longer values such as a 4-digit rating.
  SafeSetHeight(fs, 0)
  local ok = true
  ok = SafeSetPoint(fs, "LEFT", row, "LEFT", left + padding, 0) and ok
  ok = SafeSetPoint(fs, "RIGHT", row, "LEFT", right - padding, 0) and ok
  local justifyH = ObjectMethod(fs, "SetJustifyH"); if justifyH then pcall(justifyH, fs, "CENTER") end
  if type(fs.SetWordWrap) == "function" then pcall(fs.SetWordWrap, fs, false) end
  return ok
end

local function EnsureRoleIconStack(row, layout)
  if not (row and layout and layout.columns and layout.columns.role) then return nil end
  local stack = row._ggRoleStack
  if not stack then
    stack = SafeCreateFrame("Frame", nil, row, nil)
    if not stack then return nil end
    row._ggRoleStack = stack
    SafeEnableMouse(stack, false)
  end

  local left, right = ColumnOffsets(row, layout.columns.role)
  if not left then return nil end
  local height = SafeGetHeightValue(row) or 18
  SaveObjectLayout(stack)
  SafeSetSize(stack, math.max(1, right - left), height)
  SafeClearAllPoints(stack)
  SafeSetPoint(stack, "CENTER", row, "LEFT", (left + right) / 2, 0)
  local baseLevel = SafeGetFrameLevel(row) or 1
  SafeSetFrameLevel(stack, baseLevel + 2)
  SafeShow(stack)
  return stack
end

local function RestoreRoleIconStack(row)
  if not row then return end
  if type(row._ggRoleIcons) == "table" then
    for _, icon in ipairs(row._ggRoleIcons) do
      RestoreObjectLayout(icon)
    end
  end
  RestoreObjectLayout(row._ggRoleStack)
  if row._ggRoleStack and type(row._ggRoleStack.Hide) == "function" then pcall(row._ggRoleStack.Hide, row._ggRoleStack) end
  row._ggRoleStack = nil
  row._ggRoleIcons = nil
  row._ggRoleIconCount = nil
end

local function PositionRoleIconStack(row, icons, layout)
  if not (row and type(icons) == "table" and #icons > 0 and layout and layout.columns and layout.columns.role) then
    return false, GG_LAYOUT_REASONS.MISSING_ROW_ROLE_ICONS
  end
  if #icons > GG_ROLE_ICON_MAX_COUNT then return false, GG_LAYOUT_REASONS.UNRECOGNIZED_ROLE_ICONS end

  local stack = EnsureRoleIconStack(row, layout)
  if not stack then return false, GG_LAYOUT_REASONS.UNMEASURABLE end

  local count = #icons
  local totalWidth = (count * GG_ROLE_ICON_SIZE) + ((count - 1) * GG_ROLE_ICON_GAP)
  if totalWidth > GG_ROLE_COLUMN_WIDTH - 4 then return false, GG_LAYOUT_REASONS.UNRECOGNIZED_ROLE_ICONS end
  local startX = -(totalWidth / 2) + (GG_ROLE_ICON_SIZE / 2)

  row._ggRoleIcons = {}
  for index, icon in ipairs(icons) do
    SaveObjectLayout(icon)
    row._ggRoleIcons[#row._ggRoleIcons + 1] = icon
    SafeSetSize(icon, GG_ROLE_ICON_SIZE, GG_ROLE_ICON_SIZE)
    SafeClearAllPoints(icon)
    SafeSetPoint(icon, "CENTER", stack, "CENTER", startX + ((index - 1) * (GG_ROLE_ICON_SIZE + GG_ROLE_ICON_GAP)), 0)
    SafeSetDrawLayer(icon, "OVERLAY", 5)
    -- Do not call Show() here: Blizzard hides RoleIcon2/RoleIcon3 for
    -- single-role applicants, and force-showing them displayed empty/stale
    -- role art in the Role column.
  end
  row._ggRoleIconCount = count
  return true, nil
end

local function RestoreRowColumnLayout(row)
  if not row then return end
  RestoreRoleIconStack(row)
  RestoreObjectLayout(row._ggRoleRegion)
  RestoreObjectLayout(row._ggStockIlvlFS)
  RestoreObjectLayout(row._ggStockRatingFS)
  RestoreObjectLayout(row._ggContextColumnFS)
  row._ggRoleRegion = nil
  row._ggColumnReflowApplied = nil
end

local function PositionApplicantRowColumns(row, contextFS)
  local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
  local layout = viewer and viewer._ggApplicantColumnLayout
  if not (row and layout and layout.reason == GG_LAYOUT_REASONS.OK and layout.columns and IsFontString(contextFS)) then return false end

  local roleIcons, roleReason = DetectRoleIconsForApplicantRow(row)
  local ilvlFS = FindItemLevelFontString(row)
  local ratingFS = FindRatingFontString(row)
  local ok = true

  -- Role-icon stacking is an enhancement, not a hard requirement for the GG column.
  -- Some Blizzard rows expose the role texture through unnamed regions or move it after
  -- the first layout pass; disabling the whole GG grid in that case restores the stock
  -- Name/Role/iLvl layout and makes the GG column disappear. Keep the measured header
  -- grid active and only skip the stack when icons cannot be detected safely.
  if roleIcons then
    local stackOk, stackReason = PositionRoleIconStack(row, roleIcons, layout)
    if stackOk then
      if viewer then
        viewer._ggRoleStackEnabled = true
        viewer._ggRoleIconRows = (viewer._ggRoleIconRows or 0) + 1
        if (row._ggRoleIconCount or 0) > (viewer._ggMaxRoleIconsDetected or 0) then viewer._ggMaxRoleIconsDetected = row._ggRoleIconCount or 0 end
        viewer._ggRoleStackFallbackReason = nil
      end
    else
      RestoreRoleIconStack(row)
      if viewer then
        viewer._ggRoleStackFallbackReason = stackReason or GG_LAYOUT_REASONS.UNRECOGNIZED_ROLE_ICONS
      end
    end
  else
    RestoreRoleIconStack(row)
    if viewer then
      viewer._ggRoleStackFallbackReason = roleReason or GG_LAYOUT_REASONS.MISSING_ROW_ROLE_ICONS
    end
  end

  ok = PositionFontStringUnderColumn(contextFS, row, layout.columns.gg, 2) and ok
  if ilvlFS then
    row._ggStockIlvlFS = ilvlFS
    ok = PositionFontStringUnderColumn(ilvlFS, row, layout.columns.ilvl, 2) and ok
  end
  if ratingFS and layout.columns.rating then
    row._ggStockRatingFS = ratingFS
    ok = PositionFontStringUnderColumn(ratingFS, row, layout.columns.rating, 2) and ok
  elseif ratingFS then
    -- No Rating column in this listing: leave the stock font string exactly
    -- where Blizzard put it instead of parking it on top of iLvl.
    RestoreObjectLayout(ratingFS)
    row._ggStockRatingFS = nil
  end
  row._ggColumnReflowApplied = ok and true or nil
  return ok
end

local function EnsureApplicantContextHeader()
  local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
  if not (viewer and addon and addon.db and addon.db.applicant_context_progress) then
    HideApplicantContextHeader(viewer)
    return
  end

  local headerFrame = EnsureApplicantContextHeaderFrame(viewer)
  if not headerFrame then return end
  local fs = viewer._ggContextHeader
  local label = (addon and addon.Tr and addon:Tr("APPLICANT_CONTEXT_COLUMN")) or GG_CONTEXT_HEADER_TEXT
  SafeSetText(fs, label)
  if headerFrame.Text and IsFontString(headerFrame.Text) then SafeSetText(headerFrame.Text, label) end
  if type(headerFrame.SetText) == "function" then pcall(headerFrame.SetText, headerFrame, label) end

  -- Re-measure whenever the strip could have moved instead of blindly trusting
  -- a short time window: a stale layout is exactly what shifts row values.
  local signature = table_concat({
    tostring(math_floor((SafeGetWidthValue(viewer) or 0) + 0.5)),
    tostring(math_floor((SafeGetLeft(viewer) or 0) + 0.5)),
    tostring(math_floor((SafeGetEffectiveScale(viewer) * 1000) + 0.5)),
    (viewer.RatingColumnHeader and IsRegionShown(viewer.RatingColumnHeader)) and "r1" or "r0",
  }, "|")
  if viewer._ggApplicantColumnLayout and viewer._ggHeaderSignature == signature then
    SafeShow(headerFrame)
    SafeShow(fs)
    return
  end

  if ReflowApplicantColumnHeaders(viewer, headerFrame) then
    viewer._ggHeaderSignature = signature
    SafeShow(headerFrame)
    SafeShow(fs)
  else
    -- ReflowApplicantColumnHeaders already restored stock columns and stored the exact fallback reason.
    return
  end
end

local function EnsureRowContextColumn(frame)
  if not frame or not (addon and addon.db and addon.db.applicant_context_progress) then return nil end
  local fs = ObjectField(frame, "_ggContextColumnFS")
  if not IsFontString(fs) then
    local createFontString = ObjectMethod(frame, "CreateFontString")
    if not createFontString then return nil end
    local ok, created = pcall(createFontString, frame, nil, "OVERLAY", "GameFontNormalSmall")
    if not ok or not created then return nil end
    fs = created
    SetObjectField(frame, "_ggContextColumnFS", fs)
    local justifyH = ObjectMethod(fs, "SetJustifyH"); if justifyH then pcall(justifyH, fs, "CENTER") end
    local setColor = ObjectMethod(fs, "SetTextColor"); if setColor then pcall(setColor, fs, 1.0, 0.82, 0.0) end
    SafeSetDrawLayer(fs, "OVERLAY", 6)
  end

  if not PositionApplicantRowColumns(frame, fs) then
    -- No fallback positioning: if the Blizzard header grid cannot be measured,
    -- the GG column must stay hidden instead of overlapping Role/iLvl.
    HideFontString(fs)
    return nil
  end
  return fs
end

local function CleanupLegacyApplicantDecorations(frame)
  if not frame then return end
  RestoreRowColumnLayout(frame)
  local detail = frame._ggApplicantDetailLine
  if IsFontString(detail) then HideFontString(detail) end
  frame._ggApplicantDetailLine = nil
  if IsFontString(frame._ggContextColumnFS) then HideFontString(frame._ggContextColumnFS) end
  if IsFontString(frame._ggStockNameFS) then
    local current = SafeGetText(frame._ggStockNameFS)
    local clean = StripLegacySuffix(current)
    if clean and current ~= clean then SafeSetText(frame._ggStockNameFS, clean) end
  end
  if IsFontString(frame._ggStockIlvlFS) then
    local current = SafeGetText(frame._ggStockIlvlFS)
    local clean = StripLegacySuffix(current)
    if clean and current ~= clean then SafeSetText(frame._ggStockIlvlFS, clean) end
  end
  -- We never overwrite the stock Rating text any more, so there is nothing to
  -- put back; just drop the references.
  frame._ggStockRatingFS = nil
  frame._ggOriginalRatingText = nil
  frame._ggRatingOverridden = nil
  frame._ggContextMetric = nil
  -- Advance, never reset: a reset token restarts at 1 and matches the delayed
  -- pass of the previous applicant, which then wrote its value on this row.
  frame._ggMetricToken = (frame._ggMetricToken or 0) + 1
  frame._ggStockNameFS = nil
  frame._ggStockIlvlFS = nil
  frame._ggApplicantDetailParent = nil
  frame._ggApplicantDetailMembers = nil
  frame._ggOriginalHeights = nil
  frame._ggAppliedHeightExtras = nil
end

local function TooltipOwnerIs(frame)
  if not frame or not GameTooltip or type(GameTooltip.GetOwner) ~= "function" then return false end
  local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
  return ok and owner == frame
end

local function TooltipHasGroupGuardSection()
  if not GameTooltip or type(GameTooltip.NumLines) ~= "function" then return false end
  local ok, count = pcall(GameTooltip.NumLines, GameTooltip)
  if not ok or type(count) ~= "number" then return false end
  for i = 1, count do
    local fs = _G and _G["GameTooltipTextLeft" .. i]
    if IsFontString(fs) then
      local text = SafeGetText(fs)
      if text and text:find("GroupGuard", 1, true) then return true end
    end
  end
  return false
end

local function AddTooltipLine(text, r, g, b)
  text = SafeText(text)
  if not text or text == "" or not GameTooltip then return end
  GameTooltip:AddLine(text, r or 0.86, g or 0.86, b or 0.86, true)
end

local function AddTooltipDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
  left = SafeText(left)
  right = SafeText(right)
  if not left or left == "" or not right or right == "" or not GameTooltip or type(GameTooltip.AddDoubleLine) ~= "function" then return end
  GameTooltip:AddDoubleLine(left, right, lr or 0.86, lg or 0.86, lb or 0.86, rr or 1.0, rg or 0.82, rb or 0.36)
end

function addon:LFG_BuildApplicantSummary(applicantID)
  applicantID = SafeNumber(applicantID, nil)
  if not applicantID then return nil end
  local info = GetApplicantInfoSafe(applicantID)
  if not info then return nil end
  local num = SafeNumber(info.numMembers, 1) or 1
  if num < 1 then num = 1 elseif num > 5 then num = 5 end

  local roles = { TANK = 0, HEALER = 0, DAMAGER = 0, NONE = 0 }
  local bestScore, bestItemLevel, bestPvpItemLevel = 0, 0, 0
  local bestRunLevel, bestRunIncrement, bestRunTimed = 0, 0, false
  local itemLevelTotal, itemLevelCount = 0, 0
  local leavers = 0
  local minLevel, maxLevel = nil, nil
  local members = {}

  local function addMember(m)
    members[#members + 1] = m
    local role = m.assignedRole or "NONE"
    if roles[role] == nil then role = "NONE" end
    roles[role] = roles[role] + 1

    local score = SafeNumber(m.dungeonScore, 0) or 0
    if score > bestScore then bestScore = score end
    local ilvl = SafeNumber(m.itemLevel, 0) or 0
    if ilvl > 0 then
      if ilvl > bestItemLevel then bestItemLevel = ilvl end
      itemLevelTotal = itemLevelTotal + ilvl
      itemLevelCount = itemLevelCount + 1
    end
    local pvp = SafeNumber(m.pvpItemLevel, 0) or 0
    if pvp > bestPvpItemLevel then bestPvpItemLevel = pvp end
    local lvl = SafeNumber(m.level, nil)
    if lvl then
      minLevel = (not minLevel or lvl < minLevel) and lvl or minLevel
      maxLevel = (not maxLevel or lvl > maxLevel) and lvl or maxLevel
    end
    if m.isLeaver == true then leavers = leavers + 1 end
    -- GG context runs are intentionally not calculated here; this summary is used by tooltips/stats.
  end

  for i = 1, num do
    local m = ReadApplicantMember(applicantID, i)
    if type(m) == "table" then addMember(m) end
  end

  return {
    applicantID = applicantID,
    numMembers = num,
    loadedMembers = #members,
    roles = roles,
    bestScore = bestScore,
    bestItemLevel = bestItemLevel,
    avgItemLevel = itemLevelCount > 0 and (itemLevelTotal / itemLevelCount) or 0,
    bestPvpItemLevel = bestPvpItemLevel,
    bestRunLevel = bestRunLevel,
    bestRunIncrement = bestRunIncrement,
    bestRunTimed = bestRunTimed,
    itemLevelCount = itemLevelCount,
    leavers = leavers,
    minLevel = minLevel,
    maxLevel = maxLevel,
    members = members,
    comment = SafeText(info.comment),
    status = SafeText(info.applicationStatus or info.status),
    pendingStatus = SafeText(info.pendingApplicationStatus),
    displayOrderID = SafeNumber(info.displayOrderID, nil),
  }
end

local function GetApplicantMemberName(member)
  member = type(member) == "table" and member or nil
  return member and SafeText(member.name) or nil
end

local function NormalizeNameKey(text)
  text = SafeText(text)
  if not text then return nil end
  text = text:lower()
  text = text:gsub("%b()", " ")
  text = text:gsub("[%p%c]", " ")
  text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  text = text:gsub("normal", ""):gsub("heroic", ""):gsub("mythic", ""):gsub("raid finder", "")
  text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return text ~= "" and text or nil
end

local function DetectDifficultyFromText(text)
  text = SafeText(text)
  if not text then return nil end
  local lower = text:lower()
  if lower:find("mythic", 1, true) or lower:find("міф", 1, true) then return 3 end
  if lower:find("heroic", 1, true) or lower:find("гер", 1, true) then return 2 end
  if lower:find("normal", 1, true) or lower:find("норм", 1, true) then return 1 end
  return nil
end

local function GetActiveRaidContext()
  local activityIDs, entry = GetActiveActivityIDs()
  local context = { difficulty = nil, nameKey = nil, zone = nil }
  for _, activityID in ipairs(activityIDs) do
    if IsDungeonActivity(activityID, entry) then return context end
    local info = GetActivityInfoSafe(activityID)
    local text = info and (SafeText(info.fullName) or SafeText(info.shortName) or SafeText(info.name))
    if text then
      context.difficulty = context.difficulty or DetectDifficultyFromText(text)
      context.nameKey = context.nameKey or NormalizeNameKey(text)
    end
    local mapped = RAID_ACTIVITY_MAP[activityID]
    if mapped and IsRaidActivity(activityID, entry) then
      context.zone = mapped
      context.difficulty = context.difficulty or mapped.difficulty
    end
  end
  -- 12.1: a censored listing hands back placeholder text for name/comment, so
  -- deriving difficulty or a zone key from it would be guesswork. activityID
  -- above is never censored and stays the reliable source.
  local entryCensored = addon.LFG_IsActiveEntryCensored and addon:LFG_IsActiveEntryCensored(entry) or false
  local title = (not entryCensored) and entry
    and (SafeText(entry.name) or SafeText(entry.questName) or SafeText(entry.comment))
    or nil
  if title then
    context.difficulty = context.difficulty or DetectDifficultyFromText(title)
    context.nameKey = context.nameKey or NormalizeNameKey(title)
  end
  return context
end

local function ReadRaiderIORaidProgress(member)
  if type(member) ~= "table" or not _G.RaiderIO or type(_G.RaiderIO.GetProfile) ~= "function" then return nil end
  local raidContext = GetActiveRaidContext()
  if type(raidContext) ~= "table" or (not raidContext.zone and not raidContext.nameKey) then return nil end

  local name = GetApplicantMemberName(member)
  if not name then return nil end
  local faction = SafeText(member.factionGroup)
  local ok, profile = pcall(_G.RaiderIO.GetProfile, name, faction)
  if not ok or type(profile) ~= "table" then return nil end
  local raidProfile = type(profile.raidProfile) == "table" and profile.raidProfile or nil
  local progressList = raidProfile and raidProfile.raidProgress
  if type(progressList) ~= "table" then return nil end

  local wantedID = raidContext.zone and SafeNumber(raidContext.zone.id, nil) or nil
  local wantedDifficulty = (raidContext.zone and SafeNumber(raidContext.zone.difficulty, nil)) or SafeNumber(raidContext.difficulty, nil)
  local wantedNameKey = raidContext.nameKey
  local bestMain, bestAny
  for _, raid in pairs(progressList) do
    local raidInfo = type(raid.raid) == "table" and raid.raid or nil
    local raidID = SafeNumber(raidInfo and raidInfo.id, nil)
    local raidNameKey = NormalizeNameKey(raidInfo and (raidInfo.name or raidInfo.shortName or raidInfo.slug))
    local idMatches = wantedID and raidID and raidID == wantedID
    local nameMatches = wantedNameKey and raidNameKey and (wantedNameKey == raidNameKey or wantedNameKey:find(raidNameKey, 1, true) or raidNameKey:find(wantedNameKey, 1, true))
    if idMatches or nameMatches then
      local total = SafeNumber(raidInfo and raidInfo.bossCount, nil)
      local kills = nil
      if type(raid.progress) == "table" then
        for _, diff in ipairs(raid.progress) do
          if wantedDifficulty and SafeNumber(diff and diff.difficulty, nil) == wantedDifficulty then
            kills = SafeNumber(diff.kills, 0) or 0
            break
          end
        end
        if kills == nil and not wantedDifficulty then
          local highest = raid.progress[#raid.progress]
          kills = SafeNumber(highest and highest.kills, nil)
        end
      end
      if total and total > 0 and kills ~= nil then
        local result = { text = string_format("%d/%d", kills, total), kills = kills, total = total, source = idMatches and "raiderio" or "raiderio-name", main = SafeBool(raid.isMainProgress) }
        bestAny = bestAny or result
        if result.main then bestMain = bestMain or result else return result end
      end
    end
  end
  return bestMain or bestAny
end

local function BuildApplicantContextMetric(applicantID, memberIdx)
  applicantID = SafeNumber(applicantID, nil)
  memberIdx = SafeNumber(memberIdx, 1) or 1
  if not applicantID then return nil end

  local activityIDs, entry = GetActiveActivityIDs()
  local member = ReadApplicantMember(applicantID, memberIdx)
  if not member and memberIdx ~= 1 then member = ReadApplicantMember(applicantID, 1) end
  -- WoW LFG applicant member indexes are 1-based; never probe member index 0.
  if not member then return nil end

  local raidMode = false
  local dungeonMode = false
  if #activityIDs == 0 then
    local cat = SafeNumber(entry and entry.categoryID, nil)
    dungeonMode = cat ~= nil and GROUP_FINDER_CATEGORY_ID_DUNGEONS ~= nil and cat == GROUP_FINDER_CATEGORY_ID_DUNGEONS
    raidMode = cat ~= nil and cat == RaidCategoryID()
  else
    for _, activityID in ipairs(activityIDs) do
      if IsDungeonActivity(activityID, entry) then dungeonMode = true end
      if IsRaidActivity(activityID, entry) then raidMode = true end
    end
  end

  if dungeonMode then
    local score = nil
    local tried = {}
    local candidates = { memberIdx, 1 }
    for _, idx in ipairs(candidates) do
      idx = SafeNumber(idx, nil)
      if idx ~= nil and not tried[idx] then
        tried[idx] = true
        score = ReadApplicantDungeonListingScore(applicantID, idx)
        if type(score) == "table" and ((SafeNumber(score.bestRunLevel, 0) or 0) > 0 or (SafeNumber(score.mapScore, 0) or 0) > 0) then break end
      end
    end

    -- In dungeon/keystone listings the GG column is meant to answer: "what has
    -- this applicant done for the dungeon we are listing?"  Do not show the
    -- generic overall M+ rating here; it made the column misleading and still
    -- failed to show the requested +key value.  Prefer the run level for the
    -- active activity, then map score, then best run fallback if Blizzard does
    -- not expose the exact listing value yet.
    local mapScore = type(score) == "table" and (SafeNumber(score.mapScore, 0) or 0) or 0
    local run = type(score) == "table" and (SafeNumber(score.bestRunLevel, 0) or 0) or 0
    local source = type(score) == "table" and (SafeText(score.source) or "blizzard-key") or "blizzard-key"
    if run > 0 then
      return { text = "+" .. tostring(math_floor(run)), level = run, rating = mapScore, source = source }, member
    end
    if mapScore > 0 then
      return { text = FormatNumberCompact(mapScore), rating = mapScore, source = source .. "-score" }, member
    end
  end

  if raidMode then
    local blizzardProgress = ReadBlizzardRaidProgress(applicantID, memberIdx) or (memberIdx ~= 1 and ReadBlizzardRaidProgress(applicantID, 1) or nil)
    if blizzardProgress and blizzardProgress.text then return blizzardProgress, member end
    local raidProgress = ReadRaiderIORaidProgress(member)
    if raidProgress and raidProgress.text then return raidProgress, member end
    return nil, member
  end

  return nil, member
end


local function AddLeaverFlagToMetric(metric, applicantID, memberIdx, member)
  member = member or ReadApplicantMember(applicantID, memberIdx or 1)
  if not member and memberIdx ~= 1 then member = ReadApplicantMember(applicantID, 1) end
  if member and member.isLeaver then
    if metric and metric.text and metric.text ~= "" then
      metric.text = metric.text .. " ⚠"
      metric.leaver = true
      return metric
    end
    return { text = "⚠", source = "blizzard", leaver = true }
  end
  return metric
end

local function ApplyApplicantContextMetric(frame, applicantID, memberIdx)
  if not frame then return end
  EnsureApplicantContextHeader()
  local fs = EnsureRowContextColumn(frame)
  if not fs then return end
  -- Re-run after the row value exists so header and values share one grid.
  EnsureApplicantContextHeader()
  HideFontString(fs)
  if not (addon and addon.db and addon.db.applicant_context_progress) then return end

  -- The stock Rating column is never rewritten by GroupGuard.

  applicantID = SafeNumber(applicantID, nil) or SafeNumber(frame._ggLastApplicantID, nil) or GetApplicantIDFromRow(frame)
  memberIdx = SafeNumber(memberIdx, nil) or SafeNumber(frame._ggLastMemberIdx, nil) or SafeNumber(frame.memberIdx, nil) or 1
  local metric, member = BuildApplicantContextMetric(applicantID, memberIdx)
  metric = AddLeaverFlagToMetric(metric, applicantID, memberIdx, member)
  if not metric or not metric.text or metric.text == "" then return nil end

  frame._ggContextMetric = metric
  SafeSetText(fs, metric.text)
  if metric.leaver and (metric.text == "⚠" or metric.text:find("⚠", 1, true)) then
    if type(fs.SetTextColor) == "function" then pcall(fs.SetTextColor, fs, 1.0, 0.36, 0.22) end
  else
    local setColor = ObjectMethod(fs, "SetTextColor"); if setColor then pcall(setColor, fs, 1.0, 0.82, 0.0) end
  end
  if type(fs.Show) == "function" then pcall(fs.Show, fs) end
  return metric
end

local function ScheduleApplicantContextMetric(frame, applicantID, memberIdx)
  if not frame then return end
  applicantID = SafeNumber(applicantID, nil) or SafeNumber(frame._ggLastApplicantID, nil)
  memberIdx = SafeNumber(memberIdx, nil) or SafeNumber(frame._ggLastMemberIdx, nil) or 1
  local metric = ApplyApplicantContextMetric(frame, applicantID, memberIdx)
  if metric and metric.text and metric.text ~= "" then return end

  -- One late pass is enough for Blizzard applicant data that arrives after the row update.
  frame._ggMetricToken = (frame._ggMetricToken or 0) + 1
  local token = frame._ggMetricToken
  if C_Timer and C_Timer.After then
    C_Timer.After(0.16, function()
      if frame._ggMetricToken == token then
        ApplyApplicantContextMetric(frame, applicantID, memberIdx)
      end
    end)
  end
end

local function BuildMinimalTooltipLines(self, summary)
  if type(summary) ~= "table" then return nil end
  local lines = {}
  local loaded = summary.loadedMembers or 0
  local total = summary.numMembers or loaded or 1
  local roles = summary.roles or {}

  if total > 1 or loaded > 1 then
    lines[#lines + 1] = self:Tr("APPLICANT_TOOLTIP_PARTY", roles.TANK or 0, roles.HEALER or 0, roles.DAMAGER or 0, loaded, total)
  end

  if (summary.leavers or 0) > 0 then
    lines[#lines + 1] = self:Tr("APPLICANT_TOOLTIP_LEAVER", summary.leavers or 0)
  end

  return #lines > 0 and lines or nil
end

-- Why this application is marked. Blizzard's member frames cover the row, so
-- the member tooltip is where the player actually looks.
local function BuildVerdictLines(self, appID)
  if not self.EvaluateApplicantFlag then return nil end
  local title, reasons, r, g, b
  if self:EvaluateApplicantFlag(appID) then
    title, reasons = self:Tr("TOOLTIP_MARKED"), self._lfgFlagReasons and self._lfgFlagReasons[appID]
    r, g, b = 1.0, 0.45, 0.35
  else
    local mode = self.LFG_EvaluateApplicantSocial and self:LFG_EvaluateApplicantSocial(appID)
    if not mode then return nil end
    title = self:Tr(mode == "FRIEND" and "TOOLTIP_FRIEND_APP" or "TOOLTIP_GUILD_APP")
    reasons = self._lfgSocialReasons and self._lfgSocialReasons[appID]
    if mode == "FRIEND" then r, g, b = 0.35, 0.72, 1.0 else r, g, b = 0.35, 1.0, 0.48 end
  end
  local lines = { title }
  if self.db.lfg_tooltip_reasons and type(reasons) == "table" then
    for i = 1, math.min(#reasons, 4) do lines[#lines + 1] = "• " .. tostring(reasons[i]) end
  end
  return lines, r, g, b
end

local function RenderApplicantSummaryTooltip(self, row, appID)
  if not (self.db and self.db.lfg_tooltips and self.db.applicant_summary_tooltips) then return end
  if not row or not GameTooltip or not TooltipOwnerIs(row) then return end
  appID = SafeNumber(appID, nil) or SafeNumber(row._ggLastApplicantID, nil) or GetApplicantIDFromRow(row)
  if not appID then return end

  local shown = true
  if type(GameTooltip.IsShown) == "function" then
    local okShown, isShown = pcall(GameTooltip.IsShown, GameTooltip)
    shown = okShown and isShown or false
  end
  if not shown or TooltipHasGroupGuardSection() then return end

  local summary = self:LFG_BuildApplicantSummary(appID)
  local lines = BuildMinimalTooltipLines(self, summary)
  local verdict, vr, vg, vb = BuildVerdictLines(self, appID)
  if not lines and not verdict then return end

  GameTooltip:AddLine(" ")
  AddTooltipDoubleLine("GroupGuard", self:Tr("APPLICANT_TOOLTIP_SUPPLEMENT"), 1.0, 0.82, 0.36, 0.70, 0.70, 0.70)
  for _, line in ipairs(verdict or {}) do AddTooltipLine(line, vr, vg, vb) end
  for _, line in ipairs(lines or {}) do
    AddTooltipLine(line, 0.95, 0.88, 0.62)
  end
  GameTooltip:Show()
end

function addon:LFG_AppendApplicantSummaryTooltip(row, appID)
  RenderApplicantSummaryTooltip(self, row, appID)
end

function addon:LFG_RequestApplicantSummaryTooltip(row)
  if not row then return end
  local appID = SafeNumber(ObjectField(row, "_ggLastApplicantID"), nil) or GetApplicantIDFromRow(row)
  if not appID then return end
  local token = {}
  if not SetObjectField(row, "_ggTooltipToken", token) then return end
  local function tryAppend()
    if ObjectField(row, "_ggTooltipToken") == token and TooltipOwnerIs(row) then
      RenderApplicantSummaryTooltip(addon, row, appID)
    end
  end
  -- Wait briefly so other tooltip addons can finish first.
  if C_Timer and C_Timer.After then
    C_Timer.After(0.08, tryAppend)
  else
    tryAppend()
  end
end

local function HookApplicantTooltipFrame(frame)
  if not frame or not (addon.Safe and addon.Safe.CanAccessObject and addon.Safe.CanAccessObject(frame)) then return end
  if ObjectField(frame, "_ggApplicantTooltipHooked") == true then return end
  local hookScript = ObjectMethod(frame, "HookScript")
  if not hookScript or not SetObjectField(frame, "_ggApplicantTooltipHooked", true) then return end
  pcall(hookScript, frame, "OnEnter", function(f)
    if addon and addon.LFG_RequestApplicantSummaryTooltip then addon:LFG_RequestApplicantSummaryTooltip(f) end
  end)
  pcall(hookScript, frame, "OnLeave", function(f)
    if f then SetObjectField(f, "_ggTooltipToken", nil) end
  end)
end

local function HookApplicantMemberFrame(frame)
  if not frame or not (addon.Safe and addon.Safe.CanAccessObject and addon.Safe.CanAccessObject(frame)) then return end
  CleanupLegacyApplicantDecorations(frame)
  HookApplicantTooltipFrame(frame)
  if ObjectField(frame, "_ggApplicantCleanHooked") == true then return end
  if not SetObjectField(frame, "_ggApplicantCleanHooked", true) then return end
  local hookScript = ObjectMethod(frame, "HookScript")
  if hookScript then
    pcall(hookScript, frame, "OnHide", CleanupLegacyApplicantDecorations)
    pcall(hookScript, frame, "OnShow", CleanupLegacyApplicantDecorations)
  end
end

function addon:LFG_ShowApplicantCard(memberFrame, applicantID, memberIdx)
  -- Compatibility entry point: no row replacement.
  if not memberFrame then return end
  local appID = SafeNumber(applicantID, nil) or SafeNumber(ObjectField(memberFrame, "_ggLastApplicantID"), nil) or GetApplicantIDFromRow(memberFrame)
  local stockMemberIdx = SafeNumber(ObjectField(memberFrame, "memberIdx"), 1) or 1
  local resolvedMemberIdx = SafeNumber(memberIdx, stockMemberIdx) or 1
  SetObjectField(memberFrame, "_ggLastApplicantID", appID)
  SetObjectField(memberFrame, "_ggLastMemberIdx", resolvedMemberIdx)
  HookApplicantMemberFrame(memberFrame)
  ScheduleApplicantContextMetric(memberFrame, appID, resolvedMemberIdx)
end

function addon:LFG_UpdateApplicantChip(row)
  if not row then return end
  CleanupLegacyApplicantDecorations(row)
  HookApplicantMemberFrame(row)
  local appID = GetApplicantIDFromRow(row)
  if appID then row._ggLastApplicantID = appID end
  if type(row.Members) == "table" then
    for memberIdx, memberFrame in pairs(row.Members) do
      if type(memberFrame) == "table" then
        memberFrame._ggLastApplicantID = appID or memberFrame._ggLastApplicantID
        memberFrame._ggLastMemberIdx = SafeNumber(memberFrame.memberIdx, memberIdx) or memberIdx
        HookApplicantMemberFrame(memberFrame)
        ScheduleApplicantContextMetric(memberFrame, memberFrame._ggLastApplicantID, memberFrame._ggLastMemberIdx)
      end
    end
  end
end

function addon:LFG_RefreshApplicantChips()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then return end
  local viewer = self.GetLFGApplicantViewer and self:GetLFGApplicantViewer()
  local shown = viewer and self:SafeObjectMethod(viewer, "IsShown")
  if shown then
    local ok, visible = pcall(shown, viewer)
    if not ok or not self:SafeBool(visible) then return end
  end
  local rows = EnumerateApplicantRows()
  if not rows then return end
  self._ggApplicantRows = self._ggApplicantRows or {}
  for _, row in ipairs(rows) do
    self._ggApplicantRows[row] = true
    self:LFG_UpdateApplicantChip(row)
  end
end

function addon:LFG_HideApplicantDecorations()
  if self._ggApplicantRows then
    for row in pairs(self._ggApplicantRows) do CleanupLegacyApplicantDecorations(row) end
  end
  if self._ggApplicantMemberFrames then
    for frame in pairs(self._ggApplicantMemberFrames) do CleanupLegacyApplicantDecorations(frame) end
  end
end

function addon:LFG_RefreshApplicantsAfterDone(applicantID)
  if not (self.db and self.db.applicant_auto_refresh_done) then return end
  if not applicantID or not (C_LFGList and C_LFGList.GetApplicantInfo and C_LFGList.RefreshApplicants) then return end
  local info = GetApplicantInfoSafe(applicantID)
  local status = info and SafeText(info.applicationStatus)
  if status and APPLICATION_DONE[status] then
    -- Several members of one application can finish in the same event burst.
    local function refresh()
      if addon.db and addon.db.applicant_auto_refresh_done and C_LFGList and type(C_LFGList.RefreshApplicants) == "function" then
        pcall(C_LFGList.RefreshApplicants)
      end
    end
    if self.RunDebounced then self:RunDebounced("applicants_done", 0.08, refresh) else refresh() end
  end
end

function addon:LFG_PrintApplicantStats()
  local applicants = GetApplicantsSafe()
  if #applicants == 0 then
    print((self.printPrefix or "GroupGuard LFG:"), self:Tr("APPLICANT_STATS_NO_ROWS"))
    return
  end
  local total, members, tanks, heals, dps, leavers, bestIlvl, bestScore = 0, 0, 0, 0, 0, 0, 0, 0
  for _, appID in ipairs(applicants) do
    local s = self:LFG_BuildApplicantSummary(appID)
    if s then
      total = total + 1
      members = members + (s.numMembers or 0)
      tanks = tanks + (s.roles.TANK or 0)
      heals = heals + (s.roles.HEALER or 0)
      dps = dps + (s.roles.DAMAGER or 0)
      leavers = leavers + (s.leavers or 0)
      if (s.bestItemLevel or 0) > bestIlvl then bestIlvl = s.bestItemLevel end
      if (s.bestScore or 0) > bestScore then bestScore = s.bestScore end
    end
  end
  print((self.printPrefix or "GroupGuard LFG:"), self:Tr("APPLICANT_STATS_FMT", total, members, tanks, heals, dps, leavers, bestIlvl, bestScore))
end

local function DumpValue(self, value)
  if not CanReadValue(value) then return self:Tr("DUMP_PROTECTED") end
  if type(value) == "table" then return self:Tr("DUMP_TABLE") end
  if type(value) == "boolean" then return value and self:Tr("DUMP_TRUE") or self:Tr("DUMP_FALSE") end
  if value == nil then return self:Tr("DUMP_NIL") end
  return ClampText(tostring(value), 80)
end

function addon:LFG_DumpApplicants()
  local prefix = self.printPrefix or "GroupGuard LFG:"
  local applicants = GetApplicantsSafe()
  print(prefix, self:Tr("APPLICANT_DUMP_HEADER", #applicants))
  if #applicants == 0 then return end
  for _, appID in ipairs(applicants) do
    local info = GetApplicantInfoSafe(appID)
    if info then
      print(prefix, self:Tr("APPLICANT_DUMP_APP", appID, DumpValue(self, info.applicationStatus), DumpValue(self, info.numMembers), DumpValue(self, info.comment)))
      local num = SafeNumber(info.numMembers, 1) or 1
      if num < 1 then num = 1 elseif num > 5 then num = 5 end
      for i = 1, num do
        local m = ReadApplicantMember(appID, i)
        if m then
          local metric = BuildApplicantContextMetric(appID, i)
          local run = metric and metric.level or nil
          local memberLabel = m.specName or m.assignedRole or "-"
          print(prefix, self:Tr("APPLICANT_DUMP_MEMBER", i, DumpValue(self, m.name), DumpValue(self, memberLabel), DumpValue(self, m.itemLevel), DumpValue(self, m.dungeonScore), DumpValue(self, run), DumpValue(self, metric and metric.text), DumpValue(self, m.isLeaver)))
        else
          print(prefix, self:Tr("APPLICANT_DUMP_MEMBER_MISSING", i))
        end
      end
    else
      print(prefix, self:Tr("APPLICANT_DUMP_APP_MISSING", appID))
    end
  end
end

function addon:LFG_InitApplicantEnhancements()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then
    if self.LFG_HideApplicantDecorations then self:LFG_HideApplicantDecorations() end
    return
  end
  local function schedule()
    EnsureApplicantContextHeader()
    if addon and addon.RunDebounced then
      addon:RunDebounced("applicant_minimal_hooks", 0.10, function() if addon.LFG_RefreshApplicantChips then addon:LFG_RefreshApplicantChips() end end)
    elseif C_Timer and C_Timer.After then
      C_Timer.After(0.10, function() if addon and addon.LFG_RefreshApplicantChips then addon:LFG_RefreshApplicantChips() end end)
    elseif addon and addon.LFG_RefreshApplicantChips then addon:LFG_RefreshApplicantChips() end
  end
  local function cleanupThenSchedule()
    if addon and addon.LFG_HideApplicantDecorations then addon:LFG_HideApplicantDecorations() end
    schedule()
  end

  local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
  local sb = viewer and viewer.ScrollBox
  if sb and addon.SafeObserveScrollBox then
    local function onFramesChanged(frames)
      for _, frame in ipairs(frames or {}) do HookApplicantMemberFrame(frame) end
      schedule()
    end
    addon:SafeObserveScrollBox(sb, "applicant_minimal_hooks", onFramesChanged, cleanupThenSchedule)
  end
  -- LFGListApplicationViewer_UpdateApplicants has never existed in Mainline;
  -- UpdateResults is the function that actually repaints the applicant list.
  if type(LFGListApplicationViewer_UpdateResults) == "function" and not self._ggHookedUpdateApplicants then
    self._ggHookedUpdateApplicants = true
    GGHook("LFGListApplicationViewer_UpdateResults", cleanupThenSchedule)
  end
  if type(LFGListApplicationViewer_UpdateApplicant) == "function" and not self._ggHookedUpdateApplicant then
    self._ggHookedUpdateApplicant = true
    GGHook("LFGListApplicationViewer_UpdateApplicant", function(applicantFrame, applicantID)
      if not addon or not applicantFrame then return end
      applicantID = SafeNumber(applicantID, nil) or GetApplicantIDFromRow(applicantFrame)
      if applicantID then applicantFrame._ggLastApplicantID = applicantID end
      HookApplicantMemberFrame(applicantFrame)
      if type(applicantFrame.Members) == "table" then
        for memberIdx, memberFrame in pairs(applicantFrame.Members) do
          if type(memberFrame) == "table" then
            memberFrame._ggLastApplicantID = applicantID or memberFrame._ggLastApplicantID
            memberFrame._ggLastMemberIdx = SafeNumber(memberFrame.memberIdx, memberIdx) or memberIdx
            HookApplicantMemberFrame(memberFrame)
            ScheduleApplicantContextMetric(memberFrame, memberFrame._ggLastApplicantID, memberFrame._ggLastMemberIdx)
          end
        end
      end
    end)
  end
  if type(LFGListApplicationViewer_UpdateApplicantMember) == "function" and not self._ggHookedUpdateApplicantMember then
    self._ggHookedUpdateApplicantMember = true
    GGHook("LFGListApplicationViewer_UpdateApplicantMember", function(memberFrame, applicantID, memberIdx)
      if not addon or not memberFrame then return end
      addon._ggApplicantMemberFrames = addon._ggApplicantMemberFrames or {}
      addon._ggApplicantMemberFrames[memberFrame] = true
      memberFrame._ggLastApplicantID = SafeNumber(applicantID, nil) or memberFrame._ggLastApplicantID
      memberFrame._ggLastMemberIdx = SafeNumber(memberIdx, memberFrame.memberIdx or 1) or 1
      HookApplicantMemberFrame(memberFrame)
      ScheduleApplicantContextMetric(memberFrame, memberFrame._ggLastApplicantID, memberFrame._ggLastMemberIdx)
    end)
  end
  schedule()
end

SLASH_GROUPGUARDLFGAPPS1 = "/ggapps"
SlashCmdList.GROUPGUARDLFGAPPS = function(msg)
  msg = SafeText(msg) or ""
  msg = msg:lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "dump" then
    if addon and addon.LFG_DumpApplicants then addon:LFG_DumpApplicants() end
  elseif addon and addon.LFG_PrintApplicantStats then
    addon:LFG_PrintApplicantStats()
  end
end
