-- GroupGuard LFG — Core / Social
local addonName, addon = ...

local function NormalizeRealm(realm)
  if type(realm) ~= "string" or realm == "" then return nil end
  -- GetNormalizedRealmName() drops spaces and hyphens, GetRealmName() keeps
  -- them. Early in login only the latter answers, so both must give one key.
  realm = realm:gsub("[%s%-]+", "")
  return string.lower(realm)
end

-- The player's realm never changes during a session, but this sat on every
-- name lookup and every roster entry (two pcalls each time).
local localRealmKey

local function LocalRealmKey()
  if localRealmKey then return localRealmKey end
  local realm
  if GetNormalizedRealmName then
    local ok, value = pcall(GetNormalizedRealmName)
    if ok then realm = value end
  end
  if (not realm or realm == "") and GetRealmName then
    local ok, value = pcall(GetRealmName)
    if ok then realm = value end
  end
  localRealmKey = NormalizeRealm(realm)
  return localRealmKey
end

local function SplitNameRealm(name)
  if type(name) ~= "string" or name == "" then return nil, nil end
  if addon and addon.IsForeverClient and addon:IsForeverClient() then
    local player = addon.NormalizePlayerNameForClient and addon:NormalizePlayerNameForClient(name) or (name:match("^([^-]+)%-(.+)$") or name)
    player = player and player:gsub("^%s+", ""):gsub("%s+$", "") or nil
    if not player or player == "" then return nil, nil end
    return player, nil
  end
  local player, realm = name:match("^([^-]+)%-(.+)$")
  if not player then player = name end
  player = player and player:gsub("^%s+", ""):gsub("%s+$", "") or nil
  realm = realm and realm:gsub("^%s+", ""):gsub("%s+$", "") or nil
  if not player or player == "" then return nil, nil end
  return player, realm
end

local function GGNameKey(name)
  local player, realm = SplitNameRealm(name)
  if not player then return nil end
  local realmKey = NormalizeRealm(realm)
  if realmKey then return string.lower(player) .. "-" .. realmKey end
  return string.lower(player)
end

local function GGShortNameKey(name)
  local player = SplitNameRealm(name)
  return player and string.lower(player) or nil
end

local function MayUseShortFallback(name)
  local _, realm = SplitNameRealm(name)
  local realmKey = NormalizeRealm(realm)
  return not realmKey or realmKey == LocalRealmKey()
end

function addon:NormalizeNameKey(name)
  return GGNameKey(name)
end

-- Exact identity of one player. "Bob" and "Bob-OwnRealm" are the same person;
-- "Bob-OtherRealm" is someone else. Actions against a player (kick, recheck)
-- must use this key and never a realmless short name.
function addon:GetIdentityKey(name)
  local player, realm = SplitNameRealm(name)
  if not player then return nil end
  local short = string.lower(player)
  local realmKey = NormalizeRealm(realm)
  if not realmKey or realmKey == LocalRealmKey() then return short end
  return short .. "-" .. realmKey
end

-- Full key plus the short (realmless) key when it may stand in for this name.
-- One split per name: the separate helpers above each split it again.
local function NameKeys(name)
  local player, realm = SplitNameRealm(name)
  if not player then return nil, nil end
  local short = string.lower(player)
  local realmKey = NormalizeRealm(realm)
  if not realmKey then return short, short end
  local key = short .. "-" .. realmKey
  if realmKey == LocalRealmKey() then return key, short end
  return key, nil
end

local function StoreKeys(cache, key, short, value)
  if key then cache[key] = value or true end
  if short then cache[short] = value or true end
end

local function CacheName(cache, name, value)
  local key, short = NameKeys(name)
  StoreKeys(cache, key, short, value)
end

local function CacheLookup(cache, name)
  if not cache then return nil end
  local key, short = NameKeys(name)
  if key and cache[key] ~= nil then return cache[key] end
  if short then return cache[short] end
  return nil
end

local function AddFriendName(cache, name)
  CacheName(cache, addon:SafeText(name), true)
end

-- 12.1 can disable the friend systems outright (parental controls, region
-- restrictions, or simply the legacy list being retired). Enumerating a
-- disabled system burns a pcall per index and always yields nothing, so each
-- source is asked whether it is live before being walked.
local function FriendSystemState()
  local anyDisabled = false
  if C_SocialRestrictions and type(C_SocialRestrictions.IsFriendsDisabled) == "function" then
    local ok, disabled = pcall(C_SocialRestrictions.IsFriendsDisabled)
    if ok and disabled == true then anyDisabled = true end
  end

  local legacy = true
  if C_FriendList and type(C_FriendList.IsLegacyFriendSystemEnabled) == "function" then
    local ok, enabled = pcall(C_FriendList.IsLegacyFriendSystemEnabled)
    if ok and enabled == false then legacy = false end
  end

  local battleNet = true
  if C_BattleNet and type(C_BattleNet.IsBattleNetFriendsListEnabled) == "function" then
    local ok, enabled = pcall(C_BattleNet.IsBattleNetFriendsListEnabled)
    if ok and enabled == false then battleNet = false end
  end

  if anyDisabled then return false, false, false end
  return true, legacy, battleNet
end

addon.GetFriendSystemState = FriendSystemState

function addon:RebuildFriendCache(force)
  local now = GetTime and GetTime() or 0
  if not force and self._friendCache and (self._friendCacheBuiltAt or 0) + 15 > now then return end

  local cache = {}
  local enabled, legacyEnabled, battleNetEnabled = FriendSystemState()
  if not enabled then
    self._friendCache = cache
    self._friendCacheBuiltAt = now
    return
  end

  local hasModernFriends = C_FriendList and type(C_FriendList.GetNumFriends) == "function" and type(C_FriendList.GetFriendInfoByIndex) == "function"
  if legacyEnabled and hasModernFriends then
    if C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
      local okN, n = pcall(C_FriendList.GetNumFriends)
      n = okN and self:SafeNumber(n, 0) or 0
      for i = 1, n do
        local ok, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
        if ok then
          if self:SafeCanAccessTable(info) then
            AddFriendName(cache, self:SafeText(self:SafeTableField(info, "name")))
          elseif type(info) == "string" then
            AddFriendName(cache, info)
          end
        end
      end
    end
  end

  -- Pre-Retail global API; skipped when the legacy list is switched off.
  if legacyEnabled and not hasModernFriends and GetNumFriends and GetFriendInfo then
    local okN, n = pcall(GetNumFriends)
    n = okN and tonumber(n) or 0
    for i = 1, n do
      local ok, name = pcall(GetFriendInfo, i)
      if ok then AddFriendName(cache, name) end
    end
  end

  -- The friend count is still the global BNGetNumFriends() on 12.x and Forever;
  -- C_BattleNet.GetNumFriends does not exist on any current client. Requiring
  -- it disabled this branch, and the legacy BNGetFriendGameAccountInfo branch
  -- below was removed in 8.x, so Battle.net friends were never collected.
  local getNumBNetFriends = (C_BattleNet and type(C_BattleNet.GetNumFriends) == "function" and C_BattleNet.GetNumFriends)
    or (type(BNGetNumFriends) == "function" and BNGetNumFriends) or nil
  local hasModernBNet = C_BattleNet and type(C_BattleNet.GetFriendNumGameAccounts) == "function" and type(C_BattleNet.GetFriendGameAccountInfo) == "function" and getNumBNetFriends ~= nil
  if battleNetEnabled and hasModernBNet then
    local okN, n = pcall(getNumBNetFriends)
    n = okN and self:SafeNumber(n, 0) or 0
    for i = 1, n do
      local okG, gameAccounts = pcall(C_BattleNet.GetFriendNumGameAccounts, i)
      gameAccounts = okG and self:SafeNumber(gameAccounts, 0) or 0
      for j = 1, gameAccounts do
        local ok, info = pcall(C_BattleNet.GetFriendGameAccountInfo, i, j)
        if ok and self:SafeCanAccessTable(info) then
          -- Only WoW characters on this same game project: a friend's Classic
          -- or other-game character must not whitelist a same-named stranger.
          local program = self:SafeText(self:SafeTableField(info, "clientProgram"))
          local project = self:SafeNumber(self:SafeTableField(info, "wowProjectID"), nil)
          local wowClient = (type(BNET_CLIENT_WOW) == "string" and BNET_CLIENT_WOW) or "WoW"
          local ourProject = self:SafeNumber(WOW_PROJECT_ID, nil)
          if (program == nil or program == wowClient) and (project == nil or ourProject == nil or project == ourProject) then
            local character = self:SafeText(self:SafeTableField(info, "characterName"))
            local realm = self:SafeText(self:SafeTableField(info, "realmName"))
            if character and realm and self.UsesRealmQualifiedPlayerNames and self:UsesRealmQualifiedPlayerNames() then
              -- Normalized realm names drop spaces and hyphens ("Azjol-Nerub" -> "AzjolNerub").
              AddFriendName(cache, character .. "-" .. (realm:gsub("[%s%-]", "")))
            else
              AddFriendName(cache, character)
            end
          end
        end
      end
    end
  end

  if battleNetEnabled and not hasModernBNet and BNGetNumFriends and BNGetNumFriendGameAccounts and BNGetFriendGameAccountInfo then
    local okN, n = pcall(BNGetNumFriends)
    n = okN and tonumber(n) or 0
    for i = 1, n do
      local okG, gameAccounts = pcall(BNGetNumFriendGameAccounts, i)
      gameAccounts = okG and tonumber(gameAccounts) or 0
      for j = 1, gameAccounts do
        local ok, _, _, _, characterName = pcall(BNGetFriendGameAccountInfo, i, j)
        if ok then AddFriendName(cache, characterName) end
      end
    end
  end

  self._friendCache = cache
  self._friendCacheBuiltAt = now
end

function addon:RebuildGuildCache(force)
  local now = GetTime and GetTime() or 0
  if not force and self._guildCache and (self._guildCacheBuiltAt or 0) + 30 > now then return end

  local cache = {}
  local rankIndexCache = {}
  local rankNameCache = {}
  local rankNameByIndex = {}

  local inGuild = self.Safe and self.Safe.IsInGuild and self.Safe.IsInGuild() or false
  if inGuild then self.Safe.RequestGuildRoster() end

  if GetNumGuildMembers and GetGuildRosterInfo then
    local okN, n = pcall(GetNumGuildMembers)
    n = okN and tonumber(n) or 0
    for i = 1, n do
      local ok, fullName, rankName, rankIndex = pcall(GetGuildRosterInfo, i)
      if ok then
        local key, short = NameKeys(self:SafeText(fullName))
        if key then
          StoreKeys(cache, key, short, true)
          rankIndex = tonumber(rankIndex)
          StoreKeys(rankIndexCache, key, short, rankIndex)
          StoreKeys(rankNameCache, key, short, type(rankName) == "string" and rankName or "")
          if rankIndex ~= nil and type(rankName) == "string" and rankName ~= "" then
            rankNameByIndex[rankIndex] = rankName
          end
        end
      end
    end
  end

  self._guildCache = cache
  self._guildRankIndexCache = rankIndexCache
  self._guildRankNameCache = rankNameCache
  self._guildRankNameByIndex = rankNameByIndex
  self._guildCacheBuiltAt = now
end

function addon:BuildNameSet(text)
  local set = {}
  if type(text) ~= "string" then return set end
  for raw in string.gmatch(text, "[^,;\n\r]+") do
    local name = string.gsub(raw or "", "^%s+", "")
    name = string.gsub(name, "%s+$", "")
    local key = GGNameKey(name)
    if key then set[key] = true end
    if MayUseShortFallback(name) then
      local short = GGShortNameKey(name)
      if short then set[short] = true end
    end
  end
  return set
end

function addon:GetRaidAssistSelectedRankSet()
  local text = self.db and self.db.raid_assist_selected_ranks or ""
  if self._raidAssistRankSet and self._raidAssistRankSetText == text then return self._raidAssistRankSet end

  local set = {}
  for part in string.gmatch(tostring(text or ""), "([^,]+)") do
    local n = tonumber((part or ""):match("^%s*(.-)%s*$"))
    if n ~= nil then set[n] = true end
  end

  self._raidAssistRankSet = set
  self._raidAssistRankSetText = text
  return set
end

function addon:GetRaidAssistSelectedRankText()
  local set = self:GetRaidAssistSelectedRankSet()
  local names = {}
  local opts = self:GetGuildRankOptions()
  for _, opt in ipairs(opts or {}) do
    if set[opt.index] then names[#names + 1] = opt.name end
  end
  if #names == 0 then return self:Tr("NONE_SELECTED") end
  return table.concat(names, ", ")
end

function addon:SetRaidAssistRankSelected(rankIndex, selected)
  rankIndex = tonumber(rankIndex)
  if rankIndex == nil then return end

  local set = self:GetRaidAssistSelectedRankSet()
  set[rankIndex] = selected and true or nil

  local keys = {}
  for idx in pairs(set) do keys[#keys + 1] = tonumber(idx) end
  table.sort(keys)

  local parts = {}
  for _, idx in ipairs(keys) do parts[#parts + 1] = tostring(idx) end

  self.db.raid_assist_selected_ranks = table.concat(parts, ",")
  self._raidAssistRankSetText = nil
  self._raidAssistRankSet = nil
end

function addon:GetGuildRankOptions()
  local inGuild = self.Safe and self.Safe.IsInGuild and self.Safe.IsInGuild() or false
  if inGuild then self.Safe.RequestGuildRoster() end
  if self.RebuildGuildCache then self:RebuildGuildCache(false) end

  local byIndex = {}

  if type(self._guildRankNameByIndex) == "table" then
    for idx, name in pairs(self._guildRankNameByIndex) do
      if tonumber(idx) ~= nil and type(name) == "string" and name ~= "" then
        byIndex[tonumber(idx)] = name
      end
    end
  end

  if GuildControlGetNumRanks and GuildControlGetRankName then
    local okN, n = pcall(GuildControlGetNumRanks)
    n = okN and tonumber(n) or 0
    for i = 1, n do
      local okName, rName = pcall(GuildControlGetRankName, i)
      -- GuildControlGetRankName can be 1-based while roster rankIndex is 0-based.
      local idx = i - 1
      if okName and type(rName) == "string" and rName ~= "" then
        byIndex[idx] = byIndex[idx] or rName
      end
    end
  end

  local result = {}
  for idx, name in pairs(byIndex) do
    result[#result + 1] = { index = tonumber(idx), name = tostring(name) }
  end
  table.sort(result, function(a, b) return (a.index or 0) < (b.index or 0) end)
  return result
end

function addon:IsSelectedRaidAssistRankIndex(rankIndex)
  rankIndex = tonumber(rankIndex)
  if rankIndex == nil then return false end
  local set = self:GetRaidAssistSelectedRankSet()
  return set and set[rankIndex] and true or false
end

function addon:IsManualRaidAssistName(name)
  local key = GGNameKey(name)
  if not key then return false end
  self._raidAssistManualSetText = self._raidAssistManualSetText or nil
  local text = self.db and self.db.raid_assist_manual_names or ""
  if not self._raidAssistManualSet or self._raidAssistManualSetText ~= text then
    self._raidAssistManualSet = self:BuildNameSet(text)
    self._raidAssistManualSetText = text
  end
  if not self._raidAssistManualSet then return false end
  if self._raidAssistManualSet[key] then return true end
  local short = GGShortNameKey(name)
  return short and self._raidAssistManualSet[short] and true or false
end

-- Short Latin keywords such as "RL" must be whole words: as substrings they
-- also matched ordinary ranks ("Girls", "World") and promoted those members.
local function RankMatchesKeyword(rankName, keyword)
  if #keyword <= 3 and keyword:match("^%a+$") then
    return rankName:lower():find("%f[%a]" .. keyword:lower() .. "%f[%A]") ~= nil
  end
  return rankName:find(keyword, 1, true) ~= nil or rankName:lower():find(keyword:lower(), 1, true) ~= nil
end

function addon:IsGuildOfficerName(name)
  local key = GGNameKey(name)
  if not key then return false end
  self:RebuildGuildCache(false)

  local rankIndex = CacheLookup(self._guildRankIndexCache, name)
  local selectedText = self.db and tostring(self.db.raid_assist_selected_ranks or "") or ""
  if selectedText ~= "" then
    return self:IsSelectedRaidAssistRankIndex(rankIndex)
  end

  local maxRank = tonumber(self.db and self.db.raid_assist_officer_rank_max) or 2
  if maxRank < 0 then maxRank = 0 elseif maxRank > 9 then maxRank = 9 end
  if rankIndex ~= nil and tonumber(rankIndex) ~= nil and tonumber(rankIndex) <= maxRank then
    return true
  end

  local rankName = CacheLookup(self._guildRankNameCache, name)
  if type(rankName) == "string" and rankName ~= "" then
    local keywords = self.db and self.db.raid_assist_officer_keywords or ""
    for raw in string.gmatch(keywords, "[^,;\n\r]+") do
      local kw = string.gsub(raw or "", "^%s+", "")
      kw = string.gsub(kw, "%s+$", "")
      if kw ~= "" and RankMatchesKeyword(rankName, kw) then return true end
    end
  end
  return false
end

function addon:ShouldGiveRaidAssist(name)
  if not (self.db and self.db.raid_assist_enabled) then return false, nil end
  if self:IsManualRaidAssistName(name) then return true, "manual" end
  if self.db.raid_assist_guild_officers and self:IsGuildOfficerName(name) then return true, "officer" end
  return false, nil
end
function addon:IsGuildMemberName(name)
  if type(name) ~= "string" or name == "" then return false end
  self:RebuildGuildCache(false)
  return CacheLookup(self._guildCache, name) and true or false
end

function addon:IsFriendName(name)
  if type(name) ~= "string" or name == "" then return false end
  self:RebuildFriendCache(false)
  return CacheLookup(self._friendCache, name) and true or false
end

-- PERF: BN_FRIEND_INFO_CHANGED and GUILD_ROSTER_UPDATE fire constantly -- every
-- friend logging in, changing zone or going AFK, and every guild roster tick.
-- Forcing a full rebuild on each one walked the entire friend list (a pcall per
-- friend per game account) and the whole guild roster, often several times a
-- second, to produce the same table. Marking the caches stale collapses a burst
-- of events into a single rebuild on the next actual lookup.
-- kind: "friends", "guild" or nil for both.
function addon:InvalidateSocialCaches(kind)
  -- Zeroing the timestamp would NOT work: GetTime() is seconds since login, so
  -- during the first 15s the TTL check still passes and the stale cache is kept.
  -- Dropping the table itself is unambiguous.
  if kind ~= "guild" then self._friendCache, self._friendCacheBuiltAt = nil, 0 end
  if kind ~= "friends" then self._guildCache, self._guildCacheBuiltAt = nil, 0 end
end

local function SameEntries(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for key, value in pairs(a) do if b[key] ~= value then return false end end
  for key in pairs(b) do if a[key] == nil then return false end end
  return true
end

-- Rebuild one list and report whether anybody was added, removed or changed
-- rank. Friends going AFK or changing zone fire the same events as a new friend,
-- and each of them used to throw away every LFG verdict.
function addon:RefreshSocialCache(kind)
  local friends, guild, ranks = self._friendCache, self._guildCache, self._guildRankIndexCache
  self:InvalidateSocialCaches(kind)
  if kind == "friends" then
    self:RebuildFriendCache(true)
    return not SameEntries(friends, self._friendCache)
  end
  self:RebuildGuildCache(true)
  return not (SameEntries(guild, self._guildCache) and SameEntries(ranks, self._guildRankIndexCache))
end

function addon:IsGuildUnit(unit, guildName)
  if unit and UnitIsInMyGuild then
    local ok, v = pcall(UnitIsInMyGuild, unit)
    if ok and self:SafeBool(v) then return true end
  end

  if guildName and self.Safe and self.Safe.GuildName then
    local myGuild = self.Safe.GuildName("player")
    if myGuild and guildName == myGuild then
      return true
    end
  end

  return false
end

function addon:GetSocialDebugInfo()
  local friends, guild = 0, 0
  if type(self._friendCache) == "table" then for _ in pairs(self._friendCache) do friends = friends + 1 end end
  if type(self._guildCache) == "table" then for _ in pairs(self._guildCache) do guild = guild + 1 end end
  return {
    friends = friends,
    guild = guild,
    friendBuiltAt = self._friendCacheBuiltAt or 0,
    guildBuiltAt = self._guildCacheBuiltAt or 0,
  }
end

function addon:GetUnitSocialStatus(unit, name, guildName)
  if unit and self.Safe and self.Safe.UnitIsUnit and self.Safe.UnitIsUnit(unit, "player") then
    return nil
  end

  if name and self:IsFriendName(name) then
    return "FRIEND"
  end
  if self:IsGuildUnit(unit, guildName) or self:IsGuildMemberName(name) then
    return "GUILD"
  end
  return nil
end

function addon:ShouldIgnoreFilteredUnit(unit, name, guildName)
  local isFriend = name and self:IsFriendName(name) or false
  local isGuild = self:IsGuildUnit(unit, guildName) or (name and self:IsGuildMemberName(name) or false)

  if isFriend and self.db and self.db.social_ignore_friends then
    return true, "FRIEND"
  end
  if isGuild and self.db and self.db.social_ignore_guild then
    return true, "GUILD"
  end
  if isFriend then return false, "FRIEND" end
  if isGuild then return false, "GUILD" end
  return false, nil
end

function addon:ShouldIgnoreFilteredName(name)
  if self.db and self.db.social_ignore_friends and self:IsFriendName(name) then
    return true, "FRIEND"
  end
  if self.db and self.db.social_ignore_guild and self:IsGuildMemberName(name) then
    return true, "GUILD"
  end
  if self:IsFriendName(name) then return false, "FRIEND" end
  if self:IsGuildMemberName(name) then return false, "GUILD" end
  return false, nil
end

