-- GroupGuard LFG — search filters for Retail 12.x and WoW Forever
-- Two independent filter blocks:
--   1) dungeon groups: role needs AND roles already present
--   2) solo players: class AND role AND level (OR inside class/role sets)
-- Each category is independent: an empty block leaves that category unchanged.
-- Unknown data required by an active block is excluded until readable.
local addonName, addon = ...

local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local tinsert = table.insert
local table_sort = table.sort

local DUNGEON_CATEGORY_ID = 2
local ROLE_ORDER = { "TANK", "HEALER", "DAMAGER" }
local ROLE_ATLAS = {
  TANK = "groupfinder-icon-role-micro-tank",
  HEALER = "groupfinder-icon-role-micro-heal",
  DAMAGER = "groupfinder-icon-role-micro-dps",
}
local ROLE_TEXT_KEY = {
  TANK = "LFG_FILTER_TANK",
  HEALER = "LFG_FILTER_HEALER",
  DAMAGER = "LFG_FILTER_DAMAGE",
}

local FILTER_BUTTON_SIZE = 16
local FILTER_BUTTON_ICON_SIZE = 16
local FILTER_BUTTON_VERTICAL_GAP = 5
local FILTER_PANEL_SIDE_GAP = 8
local FILTER_PANEL_SCREEN_MARGIN = 12
local FILTER_PANEL_MIN_SCALE = 0.75
local FOREVER_SIDE_TABS = { "ListingTab", "BrowsingTab", "WhoListingTab" }

local FILTER_ICON_TEXTURE = "Interface\\AddOns\\GroupGuardLFG\\Media\\filter_funnel.tga"

local function SafeShown(frame)
  local isShown = addon:SafeObjectMethod(frame, "IsShown")
  if not isShown then return false end
  local ok, shown = pcall(isShown, frame)
  return ok and addon:SafeCanRead(shown) and shown == true
end

local function SafeVisible(frame)
  local isVisible = addon:SafeObjectMethod(frame, "IsVisible")
  if isVisible then
    local ok, visible = pcall(isVisible, frame)
    if ok and addon:SafeCanRead(visible) then return visible == true end
  end
  return SafeShown(frame)
end

-- Compare in physical screen coordinates so frames at different UI scales
-- can share the same collision test. Only read the top-level frame bounds.
local function ScreenRect(frame)
  local getRect = addon:SafeObjectMethod(frame, "GetRect")
  local getScale = addon:SafeObjectMethod(frame, "GetEffectiveScale")
  if not getRect or not getScale then return nil end
  local ok, left, bottom, width, height = pcall(getRect, frame)
  if not ok then return nil end
  left, bottom = addon:SafeNumber(left), addon:SafeNumber(bottom)
  width, height = addon:SafeNumber(width), addon:SafeNumber(height)
  if not left or not bottom or not width or not height or width <= 0 or height <= 0 then return nil end
  local scaleOK, scale = pcall(getScale, frame)
  scale = scaleOK and addon:SafeNumber(scale)
  if not scale or scale <= 0 then return nil end
  return { left = left * scale, bottom = bottom * scale,
    right = (left + width) * scale, top = (bottom + height) * scale }, scale
end

local function Intersects(a, b)
  return a and b and a.left < b.right and a.right > b.left and a.bottom < b.top and a.top > b.bottom
end

local UIPANEL_AREAS = { "left", "center", "right", "doublewide", "fullscreen" }
local OVERLAP_WINDOWS = { "WorldMapFrame", "QuestMapFrame", "QuestLogFrame", "QuestLogPopupDetailFrame", "QuestFrame" }

local function CompetingWindowRects(root, browse)
  local rects, seen = {}, {}
  local function Add(frame)
    if not addon:SafeCanAccessObject(frame) or frame == root or frame == browse or seen[frame] or not SafeVisible(frame) then return end
    seen[frame] = true
    local rect = ScreenRect(frame)
    if rect then rects[#rects + 1] = rect end
  end
  for _, name in ipairs(OVERLAP_WINDOWS) do Add(_G[name]) end
  if type(GetUIPanel) == "function" then
    for _, area in ipairs(UIPANEL_AREAS) do
      local ok, frame = pcall(GetUIPanel, area)
      if ok and addon:SafeCanRead(frame) then Add(frame) end
    end
  end
  return rects
end

local function IntersectsAny(rect, otherRects)
  for _, other in ipairs(otherRects) do
    if Intersects(rect, other) then return true end
  end
  return false
end

local function HasAnySelected(tbl)
  if type(tbl) ~= "table" then return false end
  for _, value in pairs(tbl) do
    if value == true then return true end
  end
  return false
end

local function SetContains(tbl, key)
  return type(tbl) == "table" and key ~= nil and tbl[key] == true
end

local function CountSelected(tbl)
  local count = 0
  if type(tbl) == "table" then
    for _, value in pairs(tbl) do if value == true then count = count + 1 end end
  end
  return count
end

local function NormalizeLevelRange(minLevel, maxLevel)
  minLevel = math.max(0, math.floor(tonumber(minLevel) or 0))
  maxLevel = math.max(0, math.floor(tonumber(maxLevel) or 0))
  if minLevel > 0 and maxLevel > 0 and minLevel > maxLevel then
    minLevel, maxLevel = maxLevel, minLevel
  end
  return minLevel, maxLevel
end

local function CopyArray(source)
  local out = {}
  if type(source) ~= "table" then return out end
  for i = 1, #source do out[i] = source[i] end
  return out
end

-- Retail filters run through Blizzard's own dungeon advanced filter
-- (C_LFGList.SaveAdvancedFilter), never by rewriting LFGListFrame.SearchPanel
-- results: rebuilding the native list from addon code taints its rows, and
-- tainted rows hit secret values (and blocked calls) in 12.x. The native filter
-- has no "has damage" flag and no per-player class/role/level filters.
local ADVANCED_FILTER_FIELDS = {
  { field = "needsTank", set = "lfg_filter_group_roles", role = "TANK" },
  { field = "needsHealer", set = "lfg_filter_group_roles", role = "HEALER" },
  { field = "needsDamage", set = "lfg_filter_group_roles", role = "DAMAGER" },
  { field = "hasTank", set = "lfg_filter_group_has_roles", role = "TANK" },
  { field = "hasHealer", set = "lfg_filter_group_has_roles", role = "HEALER" },
}

function addon:LFGFilters_UsesNativeAdvancedFilter()
  if self.IsForeverClient and self:IsForeverClient() then return false end
  return self.HasClientCapability and self:HasClientCapability("lfgAdvancedFilter") or false
end

local function RetailSupportsFilter(set, role)
  if set == "lfg_filter_group_roles" then return true end
  if set == "lfg_filter_group_has_roles" then return role == "TANK" or role == "HEALER" end
  return false
end

local function CountSupportedRetail(db)
  local count = 0
  for _, entry in ipairs(ADVANCED_FILTER_FIELDS) do
    local values = db and db[entry.set]
    if type(values) == "table" and values[entry.role] == true then count = count + 1 end
  end
  return count
end

function addon:LFGFilters_GetActiveBlocks()
  if not self.db or self.db.lfg_filters_enabled == false then return false, false end
  if not (self.IsForeverClient and self:IsForeverClient()) then
    return CountSupportedRetail(self.db) > 0, false
  end
  local groups = HasAnySelected(self.db.lfg_filter_group_roles) or HasAnySelected(self.db.lfg_filter_group_has_roles)
  local players = HasAnySelected(self.db.lfg_filter_player_roles)
      or HasAnySelected(self.db.lfg_filter_player_classes)
      or (tonumber(self.db.lfg_filter_player_min_level) or 0) > 0
      or (tonumber(self.db.lfg_filter_player_max_level) or 0) > 0
  return groups, players
end

function addon:LFGFilters_HasActiveFilters()
  local groups, players = self:LFGFilters_GetActiveBlocks()
  return groups or players
end

function addon:LFGFilters_NeedsPresentation()
  if not self.db then return false end
  if self:LFGFilters_HasActiveFilters() then return true end
  -- Highlights and addon tooltip details also require our own rows. Disabling
  -- filtering/social ordering must never reactivate native-row decoration.
  return self.IsForeverClient and self:IsForeverClient() and (
    self.db.lfg_filter_social_priority ~= false or self.db.lfg_highlight == true or self.db.lfg_tooltips == true)
end

function addon:LFGFilters_GetAvailableClasses()
  local out, seen = {}, {}

  -- Prefer the client API over the static class ordering. Forever shares a lot
  -- of the modern runtime, so a global class list can contain classes that are
  -- not actually available on that game flavor.
  if type(GetNumClasses) == "function" and type(GetClassInfo) == "function" then
    local okCount, count = pcall(GetNumClasses)
    count = okCount and tonumber(count) or 0
    for i = 1, count do
      local ok, name, classFile = pcall(GetClassInfo, i)
      if ok and type(classFile) == "string" and classFile ~= "" and not seen[classFile] then
        out[#out + 1] = { file = classFile, name = type(name) == "string" and name or classFile }
        seen[classFile] = true
      end
    end
  end

  if #out == 0 and type(CLASS_SORT_ORDER) == "table" then
    for _, classFile in ipairs(CLASS_SORT_ORDER) do
      if type(classFile) == "string" and classFile ~= "" and not seen[classFile] then
        local localized = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile])
          or (LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[classFile])
          or classFile
        out[#out + 1] = { file = classFile, name = localized }
        seen[classFile] = true
      end
    end
  end
  return out
end

function addon:LFGFilters_IsDungeonResult(info, searchFrame)
  if type(info) ~= "table" then return false end
  local activityIDs = info.activityIDs
  local unavailable = false
  if type(activityIDs) == "table" then
    for _, activityID in ipairs(activityIDs) do
      local activity = self.LFG_API_GetActivityInfoTable and self:LFG_API_GetActivityInfoTable(activityID) or nil
      if activity and (activity.useDungeonRoleExpectations == true or activity.categoryID == DUNGEON_CATEGORY_ID) then return true end
      if not activity or activity.categoryID == nil then unavailable = true end
    end
    if #activityIDs > 0 and not unavailable then return false end
  end

  -- Fallback for a client that withholds activityIDs but exposes the current category.
  local categoryID = searchFrame and self:SafeNumber(self:SafeObjectField(searchFrame, "categoryID"), nil) or nil
  if categoryID then return categoryID == DUNGEON_CATEGORY_ID end
  if searchFrame and searchFrame.CategoryDropdown and type(searchFrame.CategoryDropdown.GetValue) == "function" then
    local ok, value = pcall(searchFrame.CategoryDropdown.GetValue, searchFrame.CategoryDropdown)
    value = ok and self:SafeNumber(value, nil) or nil
    if value then return value == DUNGEON_CATEGORY_ID end
  end
  return nil
end

function addon:LFGFilters_GroupNeedsRole(resultID, role, info)
  if not (self.HasClientCapability and self:HasClientCapability("lfgSearchMemberCounts")) then return nil end
  local counts = self.LFG_API_GetSearchResultMemberCounts and self:LFG_API_GetSearchResultMemberCounts(resultID) or nil
  if type(counts) ~= "table" then return nil end

  local remainingKey = role .. "_REMAINING"
  local remaining = tonumber(counts[remainingKey])
  if remaining ~= nil then return remaining > 0 end

  -- Forever exposes *_REMAINING today, but keep a safe fallback for adjacent
  -- clients/backports that only expose current role counts.
  local current = tonumber(counts[role])
  if current == nil then return nil end

  local maxPlayers = 5
  if info and type(info.activityIDs) == "table" and info.activityIDs[1] then
    local activity = self.LFG_API_GetActivityInfoTable and self:LFG_API_GetActivityInfoTable(info.activityIDs[1]) or nil
    local maximum = activity and (tonumber(activity.maxNumPlayers) or tonumber(activity.maxPlayers))
    if maximum and maximum > 0 then maxPlayers = maximum end
  end
  if not (self.IsForeverClient and self:IsForeverClient()) then
    local target = role == "DAMAGER" and (maxPlayers >= 3 and math.max(1, maxPlayers - 2) or 3) or 1
    return current < target
  end
  -- Missing a role is not an open slot in an already full party. Do not
  -- invent 1/1/3 targets for activities with a different party size.
  if info and info.numMembers and info.numMembers >= maxPlayers then return false end
  if maxPlayers ~= 5 then return nil end
  local target = role == "DAMAGER" and 3 or 1
  return current < target
end

function addon:LFGFilters_GroupHasRole(resultID, role)
  if not (self.HasClientCapability and self:HasClientCapability("lfgSearchMemberCounts")) then return nil end
  local counts = self.LFG_API_GetSearchResultMemberCounts and self:LFG_API_GetSearchResultMemberCounts(resultID) or nil
  if type(counts) ~= "table" then return nil end

  local current = tonumber(counts[role])
  if current ~= nil then return current > 0 end

  local leaderKey = "LEADER_ROLE_" .. role
  if counts[leaderKey] == true then return true end
  if not (self.IsForeverClient and self:IsForeverClient()) and counts[leaderKey] ~= nil then return false end
  -- A leader who is not a healer does not establish the roles of teammates.
  return nil
end

function addon:LFGFilters_MatchesGroupBlock(resultID, info, strict)
  local needsSelected = self.db and self.db.lfg_filter_group_roles
  local hasSelected = self.db and self.db.lfg_filter_group_has_roles
  if not HasAnySelected(needsSelected) and not HasAnySelected(hasSelected) then return true end

  -- Dungeon role selections are combinations, not alternatives. Tank + Healer
  -- means BOTH conditions must be true. Strict Forever filtering requires
  -- positive evidence; missing/secret composition data is not a match yet.
  local unavailable = false
  for _, role in ipairs(ROLE_ORDER) do
    if needsSelected and needsSelected[role] == true then
      local needs = self:LFGFilters_GroupNeedsRole(resultID, role, info)
      if strict and needs == nil then unavailable = true end
      if needs ~= nil and not needs then return false end
    end
    if hasSelected and hasSelected[role] == true then
      local hasRole = self:LFGFilters_GroupHasRole(resultID, role)
      if strict and hasRole == nil then unavailable = true end
      if hasRole ~= nil and not hasRole then return false end
    end
  end

  if unavailable then return false, "composition unavailable" end
  return true
end

function addon:LFGFilters_PlayerHasRole(playerInfo, selectedRoles)
  if not HasAnySelected(selectedRoles) then return true end
  if type(playerInfo) ~= "table" then return nil end

  local roles = playerInfo.lfgRoles
  -- Forever's solo listing advertises lfgRoles. assignedRole can remain
  -- DAMAGER even when the player explicitly listed only as a healer/tank.
  if self.IsForeverClient and self:IsForeverClient() then
    if type(roles) ~= "table" then return nil end
    local unavailable = false
    for _, entry in ipairs({ { "TANK", "tank" }, { "HEALER", "healer" }, { "DAMAGER", "dps" } }) do
      if selectedRoles[entry[1]] then
        local flag = roles[entry[2]]
        if flag == true then return true end
        if flag == nil then unavailable = true end
      end
    end
    if unavailable then return nil end
    return false
  end
  local assigned = playerInfo.assignedRole
  if type(assigned) == "string" and SetContains(selectedRoles, assigned) then return true end

  if type(roles) == "table" then
    if selectedRoles.TANK and roles.tank == true then return true end
    if selectedRoles.HEALER and roles.healer == true then return true end
    if selectedRoles.DAMAGER and roles.dps == true then return true end
    return false
  end
  if type(assigned) == "string" and assigned ~= "" and assigned ~= "NONE" then return false end
  return nil
end

function addon:LFGFilters_MatchesPlayerBlock(resultID, strict)
  local classes = self.db and self.db.lfg_filter_player_classes
  local roles = self.db and self.db.lfg_filter_player_roles
  local minLevel, maxLevel = NormalizeLevelRange(
    self.db and self.db.lfg_filter_player_min_level,
    self.db and self.db.lfg_filter_player_max_level
  )
  local classActive = HasAnySelected(classes)
  local roleActive = HasAnySelected(roles)
  local levelActive = minLevel > 0 or maxLevel > 0
  if not classActive and not roleActive and not levelActive then return true end

  if not (self.HasClientCapability and self:HasClientCapability("lfgSearchPlayerInfo")) then return not strict, "player API unavailable" end
  local player = self.LFG_API_GetSearchResultPlayerInfo and self:LFG_API_GetSearchResultPlayerInfo(resultID, 1) or nil
  if type(player) ~= "table" then return not strict, "player unavailable" end

  local classMatches, unavailable = true, false
  if classActive then
    local classFile = player.classFilename or player.classFileName or player.classFile
    if type(classFile) ~= "string" then
      if strict then unavailable = true else classMatches = false end
    else classMatches = classes[classFile] == true end
  end

  local roleMatches = self:LFGFilters_PlayerHasRole(player, roles)
  if roleMatches == nil then unavailable = strict; roleMatches = true end

  local levelMatches = true
  if levelActive then
    local level = tonumber(player.level)
    if level then
      if minLevel > 0 and level < minLevel then levelMatches = false end
      if maxLevel > 0 and level > maxLevel then levelMatches = false end
    elseif strict then
      unavailable = true
    end
  end

  if not (classMatches and roleMatches and levelMatches) then return false end
  if unavailable then return false, "player fields unavailable" end
  return true
end

function addon:LFGFilters_ResultMatches(resultID, searchFrame)
  if not self:LFGFilters_HasActiveFilters() then return true end
  local forever = self.IsForeverClient and self:IsForeverClient()
  resultID = self:SafeNumber(resultID, nil)
  if not resultID then return not forever end

  local info = self.LFG_API_GetSearchResultInfo and self:LFG_API_GetSearchResultInfo(resultID) or nil
  if type(info) ~= "table" then return not forever end

  if forever then
    if info.hasSelf == true then return true end
    local groups, players = self:LFGFilters_GetActiveBlocks()
    local members = tonumber(info.numMembers)
    if not members or members < 1 then return false end
    if members == 1 then
      if not players then return true end
      return self:LFGFilters_MatchesPlayerBlock(resultID, true)
    end
    if not groups then return true end
    local dungeon = self:LFGFilters_IsDungeonResult(info, searchFrame)
    if dungeon == nil then return false, "activity unavailable" end
    if not dungeon then return true end
    return self:LFGFilters_MatchesGroupBlock(resultID, info, true)
  end

  -- Keep the established Mainline behavior; its one-member group listings are
  -- not Forever's separate solo-player category.
  if info.hasSelf == true then return true end

  local numMembers = tonumber(info.numMembers)
  if not numMembers then return true end

  if numMembers <= 1 then
    return self:LFGFilters_MatchesPlayerBlock(resultID)
  end

  if (HasAnySelected(self.db and self.db.lfg_filter_group_roles)
      or HasAnySelected(self.db and self.db.lfg_filter_group_has_roles))
      and self:LFGFilters_IsDungeonResult(info, searchFrame) then
    return self:LFGFilters_MatchesGroupBlock(resultID, info)
  end
  return true
end

local function GetForeverDividerTypes()
  local types = _G.LFGVanillaBrowseDividerType
  if type(types) == "table" then
    return types.CategorySolo or 1, types.CategoryGroup or 2
  end
  return 1, 2
end

function addon:LFGFilters_GetSocialPriority(resultID, info)
  if type(info) ~= "table" then return 2 end
  if info.hasSelf == true then return 0 end
  if not self.db or self.db.lfg_filter_social_priority == false then return 2 end

  if (tonumber(info.numBNetFriends) or 0) > 0
      or (tonumber(info.numCharFriends) or 0) > 0
      or (tonumber(info.numGuildMates) or 0) > 0 then
    return 1
  end

  local function isSocial(name)
    if type(name) ~= "string" or name == "" then return false end
    if self.IsFriendName and self:IsFriendName(name) then return true end
    if self.IsGuildMemberName and self:IsGuildMemberName(name) then return true end
    return false
  end

  local leader = self.LFG_API_GetSearchResultLeaderInfo and self:LFG_API_GetSearchResultLeaderInfo(resultID) or nil
  if type(leader) == "table" and isSocial(leader.name) then return 1 end

  if tonumber(info.numMembers) == 1 then
    local player = self.LFG_API_GetSearchResultPlayerInfo and self:LFG_API_GetSearchResultPlayerInfo(resultID, 1) or nil
    if type(player) == "table" and isSocial(player.name) then return 1 end
  end
  return 2
end

function addon:LFGFilters_GetForeverPresentationState(resultID, searchFrame, index, nativeNodes)
  local info = self.LFG_API_GetSearchResultInfo and self:LFG_API_GetSearchResultInfo(resultID) or nil
  if type(info) ~= "table" then
    return { show = false, category = nil, priority = 2, index = index or 0, dataReason = "missing" }, nil
  end
  if type(info.numMembers) ~= "number" or info.numMembers < 1 then
    return { show = false, category = nil, priority = 2, index = index or 0, dataReason = "unreadable" }, info
  end

  local show, dataReason = true, nil
  if self:LFGFilters_HasActiveFilters() then show, dataReason = self:LFGFilters_ResultMatches(resultID, searchFrame) end
  if show and (info.hasSelf == nil or info.isDelisted == nil or not info.leaderName or info.leaderName == "") then
    dataReason = "actions unavailable"
  end

  local soloDivider, groupDivider = GetForeverDividerTypes()
  local numMembers = tonumber(info.numMembers)
  local category = numMembers and (numMembers <= 1 and soloDivider or groupDivider) or nil
  if info.hasSelf == true then category = nil end
  local nativeData = nativeNodes and self:SafeObjectField(nativeNodes[resultID], "data")
  local nativeIndex = nativeData and self:SafeNumber(self:SafeTableField(nativeData, "index"), nil)
  return {
    show = show == true,
    category = category,
    priority = self:LFGFilters_GetSocialPriority(resultID, info),
    index = nativeIndex or index or 0,
    dataReason = dataReason,
  }, info
end

local function SamePresentationState(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  return a.show == b.show and a.category == b.category and a.priority == b.priority and a.dataReason == b.dataReason
end

local function SortPresentationElements(elements, socialPriorityEnabled)
  if #elements < 2 then return end
  table_sort(elements, function(a, b)
    if socialPriorityEnabled and a.priority ~= b.priority then return a.priority < b.priority end
    return a.index < b.index
  end)
end

-- Build our own visual provider. Even a presentation-only replacement of the
-- native ScrollBox provider taints Blizzard row initialization and can leave
-- native rows tainted on subsequent updates. Visual nodes and rendering belong
-- to the independent GroupGuard view. Selection uses original native nodes
-- through the public SelectionBehavior API only.
function addon:LFGFilters_ApplyForeverPresentation(searchFrame)
  if not searchFrame or searchFrame ~= _G.LFGBrowseFrame then return false end
  if self._ggForeverBrowseOccluded or self._ggForeverVisibilityRetry then
    self._ggForeverRefreshPending = false
    return false
  end
  local needsPresentation = self:LFGFilters_NeedsPresentation()
  if searchFrame.searching or searchFrame.searchFailed or not SafeVisible(searchFrame)
      or not needsPresentation then
    local reason = not SafeVisible(searchFrame) and "browse hidden"
        or not needsPresentation and "presentation disabled"
        or searchFrame.searching and "search in progress" or "search failed"
    if self.ForeverBrowse_Hide then self:ForeverBrowse_Hide(reason) end
    self._ggForeverPresentationProvider = nil
    self._ggForeverResultSource = nil
    self._ggForeverRefreshPending = false
    self._ggForeverPresentationError = nil
    self:LFGFilters_UpdateStatusText()
    return false
  end
  -- No fallback to searchFrame.ScrollBox: invoking its native initializers in
  -- addon context is the source of the secret-width warning.
  local scrollBox = self.ForeverBrowse_GetScrollBox and self:ForeverBrowse_GetScrollBox(searchFrame)
  if not scrollBox or type(CreateTreeDataProvider) ~= "function" then
    self:LFGFilters_ReportPresentationError("GroupGuard results view is unavailable")
    return false
  end

  -- The native provider contains the IDs Blizzard actually presented, in
  -- client order. A separate API read can already reflect another response.
  local nativeNodes, nativeProvider, results = self:ForeverBrowse_GetNativeNodes()
  local total = self:SafeNumber(self:SafeObjectField(searchFrame, "totalResults"))
  if not results and not nativeProvider and total == 0 then results = {} end
  if not results or (#results == 0 and total and total > 0) then
    if self.ForeverBrowse_Hide then self:ForeverBrowse_Hide("native results unavailable") end
    self._ggForeverResultSource = nil
    self._ggForeverPresentationProvider = nil
    self._ggForeverRefreshPending = false
    self:LFGFilters_UpdateStatusText()
    return false
  end

  local soloDivider, groupDivider = GetForeverDividerTypes()
  local useDividers = _G.LFGVANILLA_SETTING_BROWSE_SHOW_COLLAPSIBLE_CATEGORIES ~= false
  local dataProvider = CreateTreeDataProvider()
  local visibleCount = 0
  local unavailableCount = 0

  -- Forever search results are not guaranteed to arrive grouped by result type.
  -- Keep one bucket per native category and emit each divider at most once.
  local flatElements = {}
  local groupElements = {}
  local soloElements = {}
  local uncategorizedElements = {}
  local seenResultIDs = {}
  local stateByResult = {}

  for index = 1, #results do
    local resultID = self:SafeNumber(results[index], nil)
    if resultID and not seenResultIDs[resultID] then
      seenResultIDs[resultID] = true
      local state = self:LFGFilters_GetForeverPresentationState(resultID, searchFrame, index, nativeNodes)
      if state.dataReason then unavailableCount = unavailableCount + 1 end
      stateByResult[resultID] = state
      if state.show then
        local element = { index = state.index, resultID = resultID, category = useDividers and state.category or nil, priority = state.priority }

        visibleCount = visibleCount + 1
        flatElements[#flatElements + 1] = element

        if state.category == groupDivider then
          groupElements[#groupElements + 1] = element
        elseif state.category == soloDivider then
          soloElements[#soloElements + 1] = element
        else
          uncategorizedElements[#uncategorizedElements + 1] = element
        end
      end
    end
  end

  local socialPriorityEnabled = self.db and self.db.lfg_filter_social_priority ~= false
  SortPresentationElements(groupElements, socialPriorityEnabled)
  SortPresentationElements(soloElements, socialPriorityEnabled)
  SortPresentationElements(uncategorizedElements, socialPriorityEnabled)
  SortPresentationElements(flatElements, socialPriorityEnabled)

  if useDividers then
    -- Preserve the client's category order too: it puts players first while
    -- in a party. Explicit social priority changes order only within a section.
    for _, element in ipairs(uncategorizedElements) do
      dataProvider:Insert(element)
    end

    local sections = { { divider = groupDivider, elements = groupElements }, { divider = soloDivider, elements = soloElements } }
    for _, section in ipairs(sections) do
      section.index = math.huge
      for _, element in ipairs(section.elements) do section.index = math.min(section.index, element.index) end
    end
    table_sort(sections, function(a, b) return a.index < b.index end)
    for _, section in ipairs(sections) do
      if #section.elements > 0 then
        local subtree = dataProvider:Insert({ index = nil, dividerType = section.divider })
        for _, element in ipairs(section.elements) do subtree:Insert(element) end
        if self._ggForeverBrowseView and self._ggForeverBrowseView.collapsed[section.divider] then subtree:SetCollapsed(true) end
      end
    end
  else
    -- With Blizzard category dividers disabled, retain the original result order.
    for _, element in ipairs(flatElements) do dataProvider:Insert(element) end
  end

  -- Visual selection mirrors the standard controller. Once the new filter
  -- state is installed, it clears filtered-out selections through the native API.
  local ownView = self._ggForeverBrowseView
  if ownView and ownView.selectedResultID then
    local state = stateByResult[ownView.selectedResultID]
    if not state or not state.show then ownView.selectedResultID = nil end
  end

  local retain = _G.ScrollBoxConstants and _G.ScrollBoxConstants.RetainScrollPosition or nil
  self._ggForeverPresentationError = nil
  self._ggForeverProviderApplying = true
  local ok, err = pcall(scrollBox.SetDataProvider, scrollBox, dataProvider, retain)
  self._ggForeverProviderApplying = false
  if not ok or self._ggForeverPresentationError then
    self:LFGFilters_ReportPresentationError(err or self._ggForeverPresentationError)
    return false
  end

  self._ggForeverPresentationState = stateByResult
  self._ggForeverRefreshPending = false

  -- Native totalResults intentionally remains untouched. This status only
  -- describes the filtered presentation and is never consumed by Search().
  self._ggForeverVisibleResults = visibleCount
  self._ggForeverPresentationProvider = dataProvider
  self._ggForeverPresentationResults = results
  self._ggForeverNativeResultsRef = self:SafeObjectField(searchFrame, "results")
  self._ggForeverNativeProviderRef = nativeProvider
  self._ggForeverResultSource = nativeProvider and "native provider" or "native empty"
  self._ggForeverRawTotalResults = total or #results
  self._ggForeverUnavailableResults = unavailableCount
  if self.ForeverBrowse_Show and not self:ForeverBrowse_Show(visibleCount) then return false end
  self:LFGFilters_UpdateStatusText()
  -- Restricted or late-arriving metadata may become readable without a new
  -- result event. Retry briefly, then wait for game events; never poll forever.
  local retries = self._ggForeverDataRetryCount or 0
  if unavailableCount > 0 and retries < 3 and C_Timer and type(C_Timer.After) == "function" then
    self._ggForeverDataRetryCount = retries + 1
    local token = self._ggForeverPresentationToken
    C_Timer.After(0.5 * (2 ^ retries), function()
      if addon._ggForeverPresentationToken ~= token or not SafeVisible(searchFrame)
          or not addon:LFGFilters_NeedsPresentation() then return end
      if addon.LFG_API_ClearCaches then addon:LFG_API_ClearCaches("search") end
      addon:LFGFilters_ScheduleForeverPresentation(searchFrame, true)
    end)
  elseif unavailableCount == 0 then
    self._ggForeverDataRetryCount = 0
  end
  return true
end

function addon:LFGFilters_ReportPresentationError(err)
  local message = self:SafeText(err, "GroupGuard browse rendering failed")
  if self.ForeverBrowse_Hide then self:ForeverBrowse_Hide("render error") end
  self._ggForeverPresentationProvider = nil
  self._ggForeverPresentationError = message
  self:LFGFilters_UpdateStatusText()
  if self._ggForeverLastReportedError ~= message then
    self._ggForeverLastReportedError = message
    print(self.printPrefix or "GroupGuard LFG:", self:Tr("LFG_FILTERS_RENDER_FAILED"), message)
    if self.ForeverSearch and self.ForeverSearch.Log then self.ForeverSearch.Log("Error", message, true) end
  end
end

-- Return a count only for our currently installed visual provider and result list.
function addon:LFGFilters_GetForeverVisibleCount()
  local browse = _G.LFGBrowseFrame
  if not browse or not SafeVisible(browse) then return nil, "browse hidden" end
  if self._ggForeverBrowseOccluded then return nil, "overlapping game window" end
  if browse.searching or self._ggForeverRefreshPending then return nil, "presentation pending" end
  if browse.searchFailed then return nil, "search failed" end
  if not self:LFGFilters_NeedsPresentation() then
    local results = self:SafeObjectField(browse, "results")
    if self:SafeCanAccessTable(results) then return #results end
    return nil, "native results unavailable"
  end
  if self._ggForeverNativeResultsRef ~= self:SafeObjectField(browse, "results") then return nil, "result list changed" end
  if self._ggForeverNativeProviderRef ~= self:ForeverBrowse_GetNativeProvider() then return nil, "native provider changed" end
  local ownView = self._ggForeverBrowseView
  local scrollBox = ownView and ownView.ScrollBox
  if ownView and not SafeVisible(ownView) then return nil, "presentation hidden" end
  if not scrollBox or type(scrollBox.GetDataProvider) ~= "function" then return nil, "provider unavailable" end
  local ok, provider = pcall(scrollBox.GetDataProvider, scrollBox)
  if not ok or provider ~= self._ggForeverPresentationProvider or provider == nil then return nil, "provider replaced" end
  return self._ggForeverVisibleResults
end

function addon:LFGFilters_ScheduleForeverPresentation(searchFrame, retry)
  searchFrame = searchFrame or _G.LFGBrowseFrame
  if not searchFrame or self._ggForeverBrowseOccluded then return end
  if not retry then self._ggForeverDataRetryCount = 0 end
  if self.ForeverBrowse_CloseMenu then self:ForeverBrowse_CloseMenu() end
  self._ggForeverRefreshPending = true
  if not SafeVisible(searchFrame) then return end

  self._ggForeverPresentationToken = (self._ggForeverPresentationToken or 0) + 1
  local token = self._ggForeverPresentationToken
  local function apply()
    if addon and addon._ggForeverPresentationToken == token then
      local ok, err = pcall(addon.LFGFilters_ApplyForeverPresentation, addon, searchFrame)
      if not ok then addon:LFGFilters_ReportPresentationError(err) end
    end
  end
  if C_Timer and type(C_Timer.After) == "function" then
    C_Timer.After(0, apply)
  else
    apply()
  end
end

function addon:LFGFilters_HandleForeverResultUpdated(resultID)
  resultID = self:SafeNumber(resultID, nil)
  local searchFrame = _G.LFGBrowseFrame
  if not resultID or not searchFrame then return false end

  if self.LFG_ForgetSearchResult then self:LFG_ForgetSearchResult(resultID) end
  if not SafeVisible(searchFrame) then
    self._ggForeverRefreshPending = true
    return true
  end

  -- Equal match/category state is only enough for a row repaint while a
  -- current, visible provider exists. A hidden view (including a zero-match
  -- view) must be rebuilt after a search or an interrupted native refresh.
  if self:LFGFilters_GetForeverVisibleCount() == nil then
    self:LFGFilters_ScheduleForeverPresentation(searchFrame)
    return true
  end

  local oldState = self._ggForeverPresentationState and self._ggForeverPresentationState[resultID] or nil
  if not oldState then return true end
  local newState = self:LFGFilters_GetForeverPresentationState(resultID, searchFrame, oldState.index)
  if not SamePresentationState(oldState, newState) then
    self:LFGFilters_ScheduleForeverPresentation(searchFrame)
  else
    self._ggForeverPresentationState[resultID] = newState
    -- Native row events cannot repaint our independent view. Update just the
    -- changed visible row when its place in the provider has not changed.
    local ownView = self._ggForeverBrowseView
    if ownView and ownView.ScrollBox and self.ForeverBrowse_RenderRow then
      ownView.ScrollBox:ForEachFrame(function(row)
        if row.resultID == resultID and row.elementNode then self:ForeverBrowse_RenderRow(row, row.elementNode) end
      end)
      self:ForeverBrowse_UpdateSelection()
    end
  end
  return true
end

-- Push GroupGuard's role selections into the native dungeon filter. Only
-- flags GroupGuard turned on are ever turned off again, so choices the player
-- made in Blizzard's own Filter menu survive. Takes effect on the next search,
-- exactly like changing Blizzard's Filter menu.
function addon:LFGFilters_SyncAdvancedFilter()
  if not self.db or not self:LFGFilters_UsesNativeAdvancedFilter() then return false end
  local okGet, filter = pcall(C_LFGList.GetAdvancedFilter)
  if not okGet or not self:SafeCanAccessTable(filter) then return false end
  local enabled = self.db.lfg_filters_enabled ~= false
  local owned = type(self.db.lfg_advanced_filter_owned) == "table" and self.db.lfg_advanced_filter_owned or {}
  local changed = false
  for _, entry in ipairs(ADVANCED_FILTER_FIELDS) do
    local values = self.db[entry.set]
    local want = enabled and type(values) == "table" and values[entry.role] == true
    local current = self:SafeBool(self:SafeTableField(filter, entry.field), false) == true
    if want then
      if not current then
        filter[entry.field] = true
        owned[entry.field] = true
        changed = true
      end
    elseif current and owned[entry.field] then
      filter[entry.field] = false
      owned[entry.field] = nil
      changed = true
    elseif not current then
      owned[entry.field] = nil
    end
  end
  self.db.lfg_advanced_filter_owned = owned
  if changed then
    local okSave = pcall(C_LFGList.SaveAdvancedFilter, filter)
    if not okSave then return false end
  end
  return changed
end

function addon:LFGFilters_FilterFrameResults(searchFrame)
  if self._lfgFilterApplying then return end
  if not searchFrame then return end

  -- Forever must stay completely out of LFGBrowseFrame's data model. The
  -- protected Search() path can consume these frame fields on a later click.
  if searchFrame == _G.LFGBrowseFrame then
    self:LFGFilters_ScheduleForeverPresentation(searchFrame)
    return
  end

  -- Retail: the native advanced filter does the work server-side. Never write
  -- SearchPanel.results/totalResults or call LFGListSearchPanel_UpdateResults.
  if self:LFGFilters_UsesNativeAdvancedFilter() then return end

  if type(searchFrame.results) ~= "table" then return end
  if not self:LFGFilters_HasActiveFilters() then return end

  self._lfgFilterApplying = true
  local filtered = {}
  for _, resultID in ipairs(searchFrame.results) do
    if self:LFGFilters_ResultMatches(resultID, searchFrame) then
      filtered[#filtered + 1] = resultID
    end
  end

  searchFrame._ggRawTotalResults = searchFrame.totalResults
  searchFrame._ggRawResultCount = #searchFrame.results
  searchFrame.results = filtered
  searchFrame.totalResults = #filtered

  -- Retail only; Forever returned above and never invokes native rebuilds.
  if _G.LFGListFrame and searchFrame == _G.LFGListFrame.SearchPanel and type(_G.LFGListSearchPanel_UpdateResults) == "function" then
    pcall(_G.LFGListSearchPanel_UpdateResults, searchFrame)
  end
  self._lfgFilterApplying = false
end

-- Forever's protected search chain must retain the original Lua functions.
-- Observe frame lifecycle and game events; never hook or replace
-- Browse.UpdateResults, UpdateResultList or its sorting callbacks.
function addon:LFGFilters_HookForeverFrame(searchFrame)
  if not searchFrame or searchFrame ~= _G.LFGBrowseFrame then return false end
  local scroll = self:SafeObjectField(searchFrame, "ScrollBox")
  local register = self:SafeObjectMethod(scroll, "RegisterCallback")
  local events = _G.ScrollBoxListMixin and _G.ScrollBoxListMixin.Event
  local event = events and events.OnDataProviderReassigned
  if not self._ggForeverProviderObserved and register and event then
    -- The original CallbackRegistry invokes observers through securecallfunction.
    -- Only queue work here: never replace a native method or modify its provider.
    local ok = pcall(register, scroll, event, function()
      if addon.LFG_API_ClearCaches then addon:LFG_API_ClearCaches("search") end
      addon:LFGFilters_ScheduleForeverPresentation(searchFrame)
    end, self)
    self._ggForeverProviderObserved = ok
  end
  if not self._ggForeverBrowseEventDriven then
    -- RemoveDataProvider does not emit OnDataProviderReassigned. The native
    -- spinner shows when any native search starts, including programmatic ones.
    local spinner = self:SafeObjectField(searchFrame, "SearchingSpinner")
    local hook = self:SafeObjectMethod(spinner, "HookScript")
    if hook then
      self._ggForeverBrowseEventDriven = pcall(hook, spinner, "OnShow", function()
        addon:LFGFilters_ScheduleForeverPresentation(searchFrame)
      end)
    end
  end
  return true
end

-- Rebuild the addon view from the current native result set without changing
-- any native provider or search fields. Standard selection is synchronized
-- through the client's SelectionBehavior API by ForeverBrowse.
function addon:LFGFilters_RefreshForeverResults(searchFrame)
  if not searchFrame or searchFrame ~= _G.LFGBrowseFrame then return false end
  -- Presentation-only refresh. Never write our API snapshots into Blizzard
  -- frame fields, and never invoke UpdateResults()
  -- from addon code on Forever. Both patterns can propagate taint into Search().
  self:LFGFilters_ScheduleForeverPresentation(searchFrame)
  return true
end

function addon:LFGFilters_RefreshCurrentResults()
  if self.LFG_API_ClearCaches then self:LFG_API_ClearCaches("search") end
  local searchFrame = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or nil
  if not searchFrame then return end

  -- Forever: presentation-only. Never invoke Blizzard's browse rebuild from
  -- insecure addon code; let the native search/category path own its state.
  if searchFrame == _G.LFGBrowseFrame then
    self:LFGFilters_RefreshForeverResults(searchFrame)
    return
  end

  -- Retail: update Blizzard's own dungeon filter. Never rebuild the native
  -- result list from addon code; the change applies on the next search.
  if self:LFGFilters_UsesNativeAdvancedFilter() then
    self:LFGFilters_SyncAdvancedFilter()
  end
end

local function PlayCheckboxSound(checked)
  if type(PlaySound) ~= "function" or not SOUNDKIT then return end
  local sound = checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
  if sound then pcall(PlaySound, sound) end
end

local function SetCheckLabelColor(label, classFile)
  local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
  if label and color and type(label.SetTextColor) == "function" then
    label:SetTextColor(color.r or 1, color.g or 0.82, color.b or 0)
  end
end

local function CreateCheck(parent, x, y, labelText, checked, onClick, classFile, role)
  local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  check:SetSize(24, 24)
  check:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  check:SetChecked(checked == true)
  if type(check.EnableMouse) == "function" then check:EnableMouse(true) end

  local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  label:SetPoint("LEFT", check, "RIGHT", 1, 0)
  label:SetJustifyH("LEFT")
  label:SetText(labelText or "")
  SetCheckLabelColor(label, classFile)
  check.ggLabel = label

  if role then
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("RIGHT", check, "LEFT", -1, 0)
    local atlas = ROLE_ATLAS[role]
    if atlas and type(icon.SetAtlas) == "function" then
      local ok = pcall(icon.SetAtlas, icon, atlas, false)
      if not ok then icon:Hide() end
    else
      icon:Hide()
    end
    check.ggRoleIcon = icon
  end

  check:SetScript("OnClick", function(self)
    local value = self:GetChecked() == true
    PlayCheckboxSound(value)
    onClick(value)
  end)
  return check
end

local function CreateStandardPanel(root, name)
  local panel
  local ok, created = pcall(CreateFrame, "Frame", name, root or UIParent, "BasicFrameTemplateWithInset")
  if ok then panel = created end
  if not panel then
    panel = CreateFrame("Frame", name, root or UIParent, "BackdropTemplate")
    if panel.SetBackdrop then
      panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
      })
    end
  end
  return panel
end

local function CreateFilterIcon(button)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(FILTER_ICON_TEXTURE)
  icon:SetSize(FILTER_BUTTON_ICON_SIZE, FILTER_BUTTON_ICON_SIZE)
  icon:SetPoint("CENTER", button, "CENTER", 0, 0)
  return icon
end

local function UpdateFilterButtonIconState(button)
  if not button or not button.Icon then return end

  local enabled = true
  if type(button.IsEnabled) == "function" then
    local ok, value = pcall(button.IsEnabled, button)
    if ok then enabled = value == true end
  end

  local active = addon and addon.LFGFilters_HasActiveFilters and addon:LFGFilters_HasActiveFilters() or false
  button.Icon:ClearAllPoints()
  if button.ggPressed and enabled then
    button.Icon:SetPoint("CENTER", button, "CENTER", 1, -1)
  else
    button.Icon:SetPoint("CENTER", button, "CENTER", 0, 0)
  end

  if not enabled then
    button.Icon:SetAlpha(0.35)
    if type(button.Icon.SetVertexColor) == "function" then button.Icon:SetVertexColor(0.55, 0.55, 0.55) end
  elseif active then
    button.Icon:SetAlpha(1.0)
    if type(button.Icon.SetVertexColor) == "function" then button.Icon:SetVertexColor(1.0, 0.82, 0.0) end
  elseif button.ggHover or button.ggPressed then
    button.Icon:SetAlpha(1.0)
    if type(button.Icon.SetVertexColor) == "function" then button.Icon:SetVertexColor(1.0, 1.0, 1.0) end
  else
    button.Icon:SetAlpha(0.90)
    if type(button.Icon.SetVertexColor) == "function" then button.Icon:SetVertexColor(0.90, 0.90, 0.90) end
  end
end

local function GetForeverSideTabWidth(root)
  if not root then return 0 end
  local width = 0
  for _, key in ipairs(FOREVER_SIDE_TABS) do
    local tab = addon:SafeObjectField(root, key)
    local getWidth = addon:SafeObjectMethod(tab, "GetWidth")
    if getWidth then
      local ok, value = pcall(getWidth, tab)
      value = ok and addon:SafeNumber(value)
      if value and value > width then width = value end
    end
  end
  return width
end

local function PositionForeverFilterButton(button, searchFrame)
  if not button or not searchFrame then return false end
  local optionsButton = searchFrame.OptionsButton
  if optionsButton then
    button:SetSize(FILTER_BUTTON_SIZE, FILTER_BUTTON_SIZE)
    if button.Icon then button.Icon:SetSize(FILTER_BUTTON_ICON_SIZE, FILTER_BUTTON_ICON_SIZE) end
    button:ClearAllPoints()
    -- Blizzard's native options gear is LFGBrowseFrame.OptionsButton. Keep the
    -- custom filter control in the same header utility rail, directly below it.
    button:SetPoint("TOPRIGHT", optionsButton, "BOTTOMRIGHT", 0, -FILTER_BUTTON_VERTICAL_GAP)
    -- Keep the addon-owned control independent of the protected browse hierarchy,
    -- but guarantee that it renders above the header chrome on Forever.
    if type(button.SetFrameStrata) == "function" then button:SetFrameStrata("HIGH") end
    local getLevel = addon:SafeObjectMethod(optionsButton, "GetFrameLevel")
    if getLevel and type(button.SetFrameLevel) == "function" then
      local ok, level = pcall(getLevel, optionsButton)
      level = ok and addon:SafeNumber(level)
      button:SetFrameLevel(level and math.max(100, level + 50) or 100)
    end
    if type(button.EnableMouse) == "function" then button:EnableMouse(true) end
    if type(button.SetAlpha) == "function" then button:SetAlpha(1) end
    return true
  end
  return false
end

function addon:LFGFilters_UpdateButtonState()
  local button = self.lfgFilterButton
  if not button then return end
  local active = self:LFGFilters_HasActiveFilters()
  if button.ggActive then button.ggActive:SetShown(active) end
  UpdateFilterButtonIconState(button)
end

function addon:LFGFilters_UpdateStatusText()
  local panel = self.lfgFilterPanel
  if not panel or not panel.ggStatus then return end
  if self._ggForeverPresentationError then
    panel.ggStatus:SetText(self:Tr("LFG_FILTERS_RENDER_FAILED"))
    return
  end
  local active = self:LFGFilters_HasActiveFilters()
  if self:LFGFilters_UsesNativeAdvancedFilter() then
    local supported = CountSupportedRetail(self.db)
    panel.ggStatus:SetText(active and (self:Tr("LFG_FILTERS_ACTIVE") .. " (" .. supported .. ")\n" .. self:Tr("LFG_FILTERS_NEXT_SEARCH")) or self:Tr("LFG_FILTERS_INACTIVE"))
    return
  end
  local count = CountSelected(self.db and self.db.lfg_filter_group_roles)
      + CountSelected(self.db and self.db.lfg_filter_group_has_roles)
      + CountSelected(self.db and self.db.lfg_filter_player_roles)
      + CountSelected(self.db and self.db.lfg_filter_player_classes)
  if (tonumber(self.db and self.db.lfg_filter_player_min_level) or 0) > 0 then count = count + 1 end
  if (tonumber(self.db and self.db.lfg_filter_player_max_level) or 0) > 0 then count = count + 1 end
  local text = active and (self:Tr("LFG_FILTERS_ACTIVE") .. " (" .. count .. ")") or self:Tr("LFG_FILTERS_INACTIVE")
  local view = self._ggForeverBrowseView
  if view and SafeVisible(view) and self._ggForeverVisibleResults ~= nil then
    local results = self._ggForeverPresentationResults
    text = self:Tr("LFG_FILTERS_COUNT", count, self._ggForeverVisibleResults, type(results) == "table" and #results or 0)
    if (self._ggForeverUnavailableResults or 0) > 0 then
      text = text .. "\n" .. self:Tr("LFG_FILTERS_WAITING_COUNT", self._ggForeverUnavailableResults)
    end
  end
  panel.ggStatus:SetText(text)
end

function addon:LFGFilters_OnChanged(enableFilters)
  -- An explicit filter selection must take effect even if an older saved
  -- profile disabled the master flag (the panel has no master checkbox).
  if self.db and enableFilters ~= false then self.db.lfg_filters_enabled = true end
  self:LFGFilters_UpdateButtonState()
  self:LFGFilters_UpdateStatusText()
  self:LFGFilters_RefreshCurrentResults()
  if self.LFG_DebouncedHighlightResults then self:LFG_DebouncedHighlightResults(0.03) end
end

function addon:LFGFilters_Reset()
  if not self.db then return end
  self.db.lfg_filter_group_roles = { TANK = false, HEALER = false, DAMAGER = false }
  self.db.lfg_filter_group_has_roles = { TANK = false, HEALER = false, DAMAGER = false }
  self.db.lfg_filter_player_roles = { TANK = false, HEALER = false, DAMAGER = false }
  self.db.lfg_filter_player_classes = {}
  self.db.lfg_filter_player_min_level = 0
  self.db.lfg_filter_player_max_level = 0
  self:LFGFilters_RebuildPanelContents()
  self:LFGFilters_OnChanged()
end

local function CopyBoolSet(source)
  local out = {}
  if type(source) ~= "table" then return out end
  for key, value in pairs(source) do
    if value == true and type(key) == "string" then out[key] = true end
  end
  return out
end

function addon:LFGFilters_CaptureState()
  local minLevel, maxLevel = NormalizeLevelRange(
    self.db and self.db.lfg_filter_player_min_level,
    self.db and self.db.lfg_filter_player_max_level
  )
  return {
    groupNeeds = CopyBoolSet(self.db and self.db.lfg_filter_group_roles),
    groupHas = CopyBoolSet(self.db and self.db.lfg_filter_group_has_roles),
    playerRoles = CopyBoolSet(self.db and self.db.lfg_filter_player_roles),
    playerClasses = CopyBoolSet(self.db and self.db.lfg_filter_player_classes),
    minLevel = minLevel,
    maxLevel = maxLevel,
  }
end

function addon:LFGFilters_ApplyState(state)
  if not self.db or type(state) ~= "table" then return false end
  self.db.lfg_filter_group_roles = CopyBoolSet(state.groupNeeds)
  self.db.lfg_filter_group_has_roles = CopyBoolSet(state.groupHas)
  self.db.lfg_filter_player_roles = CopyBoolSet(state.playerRoles)
  self.db.lfg_filter_player_classes = CopyBoolSet(state.playerClasses)
  self.db.lfg_filter_player_min_level, self.db.lfg_filter_player_max_level = NormalizeLevelRange(state.minLevel, state.maxLevel)
  self:LFGFilters_RebuildPanelContents()
  self:LFGFilters_OnChanged()
  return true
end

function addon:LFGFilters_SavePreset(name)
  if not self.db then return false end
  if type(name) ~= "string" then return false end
  name = name:gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return false end
  local presets = self.db.lfg_filter_presets
  if type(presets) ~= "table" then presets = {}; self.db.lfg_filter_presets = presets end

  local replaceIndex = nil
  for i = 1, #presets do
    if type(presets[i]) == "table" and presets[i].name == name then replaceIndex = i; break end
  end
  if not replaceIndex and #presets >= 20 then
    print((self.printPrefix or "GroupGuard LFG:"), self:Tr("LFG_FILTERS_PRESET_LIMIT", 20))
    return false
  end

  local entry = { name = name, filters = self:LFGFilters_CaptureState() }
  if replaceIndex then presets[replaceIndex] = entry else presets[#presets + 1] = entry end
  return true
end

function addon:LFGFilters_DeletePreset(index)
  local presets = self.db and self.db.lfg_filter_presets
  index = tonumber(index)
  if type(presets) ~= "table" or not index or index < 1 or index > #presets then return false end
  table.remove(presets, index)
  return true
end

function addon:LFGFilters_TogglePresetMenu()
  local panel = self.lfgFilterPanel
  if not SafeVisible(panel) then return end
  local popup = panel.ggPresetPopup
  if SafeShown(popup) then popup:Hide(); return end

  if not popup then
    popup = CreateStandardPanel(panel)
    popup:SetSize(236, 260)
    popup:SetPoint("CENTER", panel, "CENTER")
    popup:SetFrameStrata("TOOLTIP")
    popup:EnableMouse(true)
    popup:Hide()
    if not popup.CloseButton then
      local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
      close:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -4, -4)
      close:SetScript("OnClick", function() popup:Hide() end)
    end

    local scroll = CreateFrame("ScrollFrame", nil, popup, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", popup, "TOPLEFT", 10, -32)
    scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -28, 10)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(190, 1)
    scroll:SetScrollChild(child)
    popup.ggChild = child
    popup.ggRows = {}
    popup.ggEmpty = child:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    popup.ggEmpty:SetPoint("TOPLEFT", child, "TOPLEFT", 4, -2)
    popup.ggEmpty:SetText(self:Tr("LFG_FILTERS_PRESET_EMPTY"))
    panel.ggPresetPopup = popup
  end

  local presets = self.db and self.db.lfg_filter_presets or {}
  local count = 0
  for index, entry in ipairs(presets) do
    if type(entry) == "table" and type(entry.name) == "string" then
      count = count + 1
      local row = popup.ggRows[count]
      if not row then
        row = CreateFrame("Frame", nil, popup.ggChild)
        row:SetSize(190, 21)
        row:SetPoint("TOPLEFT", popup.ggChild, "TOPLEFT", 0, -2 - (count - 1) * 24)
        popup.ggRows[count] = row

        row.Load = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.Load:SetSize(158, 21)
        row.Load:SetPoint("LEFT", row, "LEFT")
        row.Load:SetScript("OnClick", function()
          local current = addon.db.lfg_filter_presets[row.presetIndex]
          popup:Hide()
          if current then addon:LFGFilters_ApplyState(current.filters) end
        end)

        local delete = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        delete:SetSize(24, 21)
        delete:SetPoint("LEFT", row.Load, "RIGHT", 4, 0)
        delete:SetText("×")
        delete:SetScript("OnClick", function()
          addon:LFGFilters_DeletePreset(row.presetIndex)
          addon:LFGFilters_RebuildPanelContents()
          popup:Hide()
          addon:LFGFilters_TogglePresetMenu()
        end)
      end
      row.presetIndex = index
      row.Load:SetText(entry.name)
      row:Show()
    end
  end
  for index = count + 1, #popup.ggRows do popup.ggRows[index]:Hide() end
  if count == 0 then popup.ggEmpty:Show() else popup.ggEmpty:Hide() end
  popup.ggChild:SetHeight(math.max(218, count * 24 + 8))
  popup:Show()
end

local function CreateLevelBox(parent, x, y, value, onCommit)
  local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  box:SetSize(48, 20)
  box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  if type(box.SetAutoFocus) == "function" then box:SetAutoFocus(false) end
  if type(box.SetNumeric) == "function" then box:SetNumeric(true) end
  if type(box.SetMaxLetters) == "function" then box:SetMaxLetters(3) end
  if type(box.SetText) == "function" then box:SetText((tonumber(value) or 0) > 0 and tostring(math.floor(tonumber(value))) or "") end

  local function commit(self)
    local text = type(self.GetText) == "function" and self:GetText() or ""
    local number = math.floor(tonumber(text) or 0)
    if number < 0 then number = 0 elseif number > 999 then number = 999 end
    onCommit(number)
  end
  box:SetScript("OnEnterPressed", function(self)
    commit(self)
    if type(self.ClearFocus) == "function" then self:ClearFocus() end
  end)
  box:SetScript("OnEditFocusLost", commit)
  return box
end

function addon:LFGFilters_RebuildPanelContents()
  local panel = self.lfgFilterPanel
  if not panel or not panel.ggContent then return end
  local content = panel.ggContent

  if type(content.ggChildren) == "table" then
    for _, child in ipairs(content.ggChildren) do
      if child and type(child.Hide) == "function" then child:Hide() end
      if child and type(child.EnableMouse) == "function" then child:EnableMouse(false) end
    end
  end
  if type(content.ggRegions) == "table" then
    for _, region in ipairs(content.ggRegions) do if region and type(region.Hide) == "function" then region:Hide() end end
  end
  content.ggChildren, content.ggRegions = {}, {}

  local function KeepChild(child) content.ggChildren[#content.ggChildren + 1] = child return child end
  local function KeepRegion(region) content.ggRegions[#content.ggRegions + 1] = region return region end
  local function Text(template, text, x, y, width)
    local fs = KeepRegion(content:CreateFontString(nil, "ARTWORK", template))
    fs:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
    fs:SetWidth(width or 294)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetText(text)
    return fs
  end
  local function Divider(y)
    local divider = KeepRegion(content:CreateTexture(nil, "ARTWORK"))
    divider:SetColorTexture(0.35, 0.32, 0.25, 0.75)
    divider:SetPoint("TOPLEFT", content, "TOPLEFT", 8, y)
    divider:SetPoint("TOPRIGHT", content, "TOPRIGHT", -8, y)
    divider:SetHeight(1)
  end

  local groupAvailable = self.HasClientCapability and self:HasClientCapability("lfgSearchMemberCounts")
  local playerAvailable = self.HasClientCapability and self:HasClientCapability("lfgSearchPlayerInfo")
  local forever = self.IsForeverClient and self:IsForeverClient()
  local presets = self.db and self.db.lfg_filter_presets or {}

  Text("GameFontNormal", self:Tr("LFG_FILTERS_PRESETS"), 8, -2, 104)
  Text("GameFontDisableSmall", self:Tr("LFG_FILTERS_PRESET_NAME"), 126, -4, 105)
  local presetButton = KeepChild(CreateFrame("Button", nil, content, "UIPanelButtonTemplate"))
  presetButton:SetSize(112, 22)
  presetButton:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -20)
  presetButton:SetText(self:Tr("LFG_FILTERS_PRESETS") .. " (" .. tostring(#presets) .. ")")
  presetButton:SetScript("OnClick", function() addon:LFGFilters_TogglePresetMenu() end)

  local presetName = KeepChild(CreateFrame("EditBox", nil, content, "InputBoxTemplate"))
  presetName:SetSize(105, 20)
  presetName:SetPoint("TOPLEFT", content, "TOPLEFT", 126, -21)
  if type(presetName.SetAutoFocus) == "function" then presetName:SetAutoFocus(false) end
  if type(presetName.SetMaxLetters) == "function" then presetName:SetMaxLetters(40) end
  panel.ggPresetName = presetName

  local save = KeepChild(CreateFrame("Button", nil, content, "UIPanelButtonTemplate"))
  save:SetSize(70, 22)
  save:SetPoint("TOPLEFT", content, "TOPLEFT", 236, -20)
  save:SetText(self:Tr("LFG_FILTERS_PRESET_SAVE"))
  save:SetScript("OnClick", function()
    local name = type(presetName.GetText) == "function" and presetName:GetText() or ""
    if addon:LFGFilters_SavePreset(name) then
      if type(presetName.SetText) == "function" then presetName:SetText("") end
      addon:LFGFilters_RebuildPanelContents()
    end
  end)

  local social = KeepChild(CreateCheck(content, 8, -48, self:Tr("LFG_FILTERS_SOCIAL_FIRST"), self.db.lfg_filter_social_priority ~= false, function(value)
    addon.db.lfg_filter_social_priority = value
    addon:LFGFilters_OnChanged(false)
  end))
  social.ggLabel:SetWidth(250)

  Divider(-76)
  Text("GameFontNormal", self:Tr("LFG_FILTERS_GROUP_TITLE"), 8, -88, 294)
  local nativeFilter = self:LFGFilters_UsesNativeAdvancedFilter()
  Text("GameFontHighlightSmall", self:Tr(forever and "LFG_FILTERS_GROUP_HELP_FOREVER" or (nativeFilter and "LFG_FILTERS_GROUP_HELP_RETAIL" or "LFG_FILTERS_GROUP_HELP")), 8, -108, 294)

  if groupAvailable then
    Text("GameFontNormalSmall", self:Tr("LFG_FILTERS_NEEDS"), 8, -139, 80)
    local x = 26
    for _, role in ipairs(ROLE_ORDER) do
      local roleKey = role
      local cb = KeepChild(CreateCheck(content, x, -153, self:Tr(ROLE_TEXT_KEY[role]), self.db.lfg_filter_group_roles[role] == true, function(value)
        addon.db.lfg_filter_group_roles[roleKey] = value
        addon:LFGFilters_OnChanged()
      end, nil, role))
      cb.ggLabel:SetPoint("LEFT", cb, "RIGHT", 0, 0)
      x = x + 94
    end

    Text("GameFontNormalSmall", self:Tr("LFG_FILTERS_HAS"), 8, -183, 80)
    x = 26
    for _, role in ipairs(ROLE_ORDER) do
      local roleKey = role
      if nativeFilter and not RetailSupportsFilter("lfg_filter_group_has_roles", role) then
        -- Blizzard's dungeon filter has no "has damage" condition.
        break
      end
      local cb = KeepChild(CreateCheck(content, x, -197, self:Tr(ROLE_TEXT_KEY[role]), self.db.lfg_filter_group_has_roles[role] == true, function(value)
        addon.db.lfg_filter_group_has_roles[roleKey] = value
        addon:LFGFilters_OnChanged()
      end, nil, role))
      cb.ggLabel:SetPoint("LEFT", cb, "RIGHT", 0, 0)
      x = x + 94
    end
  else
    Text("GameFontDisableSmall", self:Tr("LFG_FILTERS_UNAVAILABLE"), 8, -151, 294)
  end

  Divider(-230)
  Text("GameFontNormal", self:Tr("LFG_FILTERS_PLAYER_TITLE"), 8, -242, 294)
  Text("GameFontHighlightSmall", self:Tr(forever and "LFG_FILTERS_PLAYER_HELP_FOREVER" or "LFG_FILTERS_PLAYER_HELP"), 8, -262, 294)

  local contentHeight = 340
  if nativeFilter then
    Text("GameFontDisableSmall", self:Tr("LFG_FILTERS_PLAYER_RETAIL_UNAVAILABLE"), 8, -294, 294)
  elseif playerAvailable then
    Text("GameFontNormalSmall", self:Tr("LFG_FILTERS_ROLES"), 8, -294, 294)
    local x = 26
    for _, role in ipairs(ROLE_ORDER) do
      local roleKey = role
      KeepChild(CreateCheck(content, x, -307, self:Tr(ROLE_TEXT_KEY[role]), self.db.lfg_filter_player_roles[role] == true, function(value)
        addon.db.lfg_filter_player_roles[roleKey] = value
        addon:LFGFilters_OnChanged()
      end, nil, role))
      x = x + 94
    end

    Text("GameFontNormalSmall", self:Tr("LFG_FILTERS_LEVEL"), 8, -343, 60)
    Text("GameFontDisableSmall", self:Tr("LFG_FILTERS_LEVEL_MIN"), 72, -345, 32)
    local minBox = KeepChild(CreateLevelBox(content, 104, -351, self.db.lfg_filter_player_min_level, function(value)
      if addon.db.lfg_filter_player_min_level == value then return end
      addon.db.lfg_filter_player_min_level = value
      local minLevel, maxLevel = NormalizeLevelRange(addon.db.lfg_filter_player_min_level, addon.db.lfg_filter_player_max_level)
      addon.db.lfg_filter_player_min_level, addon.db.lfg_filter_player_max_level = minLevel, maxLevel
      if panel.ggMinLevelBox and type(panel.ggMinLevelBox.SetText) == "function" then panel.ggMinLevelBox:SetText(minLevel > 0 and tostring(minLevel) or "") end
      if panel.ggMaxLevelBox and type(panel.ggMaxLevelBox.SetText) == "function" then panel.ggMaxLevelBox:SetText(maxLevel > 0 and tostring(maxLevel) or "") end
      addon:LFGFilters_OnChanged()
    end))
    panel.ggMinLevelBox = minBox
    Text("GameFontDisableSmall", self:Tr("LFG_FILTERS_LEVEL_MAX"), 164, -345, 38)
    local maxBox = KeepChild(CreateLevelBox(content, 204, -351, self.db.lfg_filter_player_max_level, function(value)
      if addon.db.lfg_filter_player_max_level == value then return end
      addon.db.lfg_filter_player_max_level = value
      local minLevel, maxLevel = NormalizeLevelRange(addon.db.lfg_filter_player_min_level, addon.db.lfg_filter_player_max_level)
      addon.db.lfg_filter_player_min_level, addon.db.lfg_filter_player_max_level = minLevel, maxLevel
      if panel.ggMinLevelBox and type(panel.ggMinLevelBox.SetText) == "function" then panel.ggMinLevelBox:SetText(minLevel > 0 and tostring(minLevel) or "") end
      if panel.ggMaxLevelBox and type(panel.ggMaxLevelBox.SetText) == "function" then panel.ggMaxLevelBox:SetText(maxLevel > 0 and tostring(maxLevel) or "") end
      addon:LFGFilters_OnChanged()
    end))
    panel.ggMaxLevelBox = maxBox

    Text("GameFontNormalSmall", self:Tr("LFG_FILTERS_CLASSES"), 8, -389, 294)
    local classes = self:LFGFilters_GetAvailableClasses()
    contentHeight = 404 + math.ceil(#classes / 2) * 21 + 12
    for index, classInfo in ipairs(classes) do
      local col = (index - 1) % 2
      local row = math.floor((index - 1) / 2)
      local classFile = classInfo.file
      local cb = KeepChild(CreateCheck(content, 8 + col * 150, -404 - row * 21, classInfo.name, self.db.lfg_filter_player_classes[classFile] == true, function(value)
        addon.db.lfg_filter_player_classes[classFile] = value
        addon:LFGFilters_OnChanged()
      end, classFile, nil))
      cb.ggLabel:SetWidth(116)
    end
  else
    Text("GameFontDisableSmall", self:Tr("LFG_FILTERS_UNAVAILABLE"), 8, -294, 294)
  end

  if panel.ggContentScroll then
    content:SetHeight(contentHeight)
    local scroll = panel.ggContentScroll
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll() or 0, scroll:GetVerticalScrollRange() or 0))
  end
  self:LFGFilters_UpdateStatusText()
end

-- A secure Search child makes the Forever panel protected. Defer visibility and
-- positioning changes until combat ends rather than writing protected frame state.
local function PanelCombatLocked()
  return addon.ForeverSearch and InCombatLockdown and InCombatLockdown()
end

function addon:LFGFilters_SetPanelShown(shown, competingRects)
  local panel = self.lfgFilterPanel
  if not panel then return end
  if PanelCombatLocked() then self._ggDeferredPanelShown = shown; return end
  self._ggDeferredPanelShown = nil
  if shown then shown = self:LFGFilters_LayoutPanel(competingRects) end
  if shown ~= SafeShown(panel) then
    if shown then panel:Show() else panel:Hide() end
  end
end

function addon:LFGFilters_ApplyDeferredPanel()
  if PanelCombatLocked() then return end
  local watch = self._ggForeverOverlapWatch
  if watch then
    self._ggDeferredPanelShown = nil
    if watch.browse then
      self:LFGFilters_UpdateForeverOverlap(watch.browse)
    else
      self:LFGFilters_SetPanelShown(false)
    end
    return
  end
  if self._ggDeferredPanelShown ~= nil then
    self:LFGFilters_SetPanelShown(self._ggDeferredPanelShown)
  elseif SafeShown(self.lfgFilterPanel) then
    self:LFGFilters_SetPanelShown(true)
  end
end

function addon:LFGFilters_CreatePanel(root)
  if self.lfgFilterPanel then return self.lfgFilterPanel end
  if PanelCombatLocked() then return nil end
  root = root or (self.GetLFGRootFrame and self:GetLFGRootFrame()) or UIParent
  if not root then return nil end

  -- Keep the side panel out of LFGBrowseFrame/LFGParentFrame's mouse hierarchy.
  -- Forever's ScrollBox consumes wheel input; a child panel anchored outside the
  -- parent can otherwise bubble wheel events back into the browse list.
  local panel = CreateStandardPanel(UIParent or root, "GroupGuardLFGFilterPanel")
  local languageSearch = self.ForeverSearch
  local languageHeight = languageSearch and languageSearch.AttachPanel and 72 or 0
  local panelWidth = (languageHeight > 0 or (self.IsForeverClient and self:IsForeverClient())) and 352 or 336
  panel:SetSize(panelWidth, 640)
  panel.ggDesignWidth, panel.ggDesignHeight = panelWidth, 640
  panel:SetFrameStrata("DIALOG")
  if self.IsForeverClient and self:IsForeverClient() then
    -- Keep the filter panel above the independently layered results (100-103),
    -- without depending on potentially secret native window levels.
    panel:SetFrameLevel(200)
    if panel.SetFixedFrameStrata then panel:SetFixedFrameStrata(true) end
    if panel.SetFixedFrameLevel then panel:SetFixedFrameLevel(true) end
  elseif type(root.GetFrameLevel) == "function" and type(panel.SetFrameLevel) == "function" then
    local ok, level = pcall(root.GetFrameLevel, root)
    if ok and tonumber(level) then panel:SetFrameLevel(tonumber(level) + 20) end
  end
  if panel.SetClampedToScreen then panel:SetClampedToScreen(true) end
  if type(panel.EnableMouse) == "function" then panel:EnableMouse(true) end
  if type(panel.EnableMouseWheel) == "function" then panel:EnableMouseWheel(true) end
  if type(panel.SetMouseClickEnabled) == "function" then panel:SetMouseClickEnabled(true) end
  if type(panel.SetMouseMotionEnabled) == "function" then panel:SetMouseMotionEnabled(true) end
  if type(panel.SetPropagateMouseClicks) == "function" then panel:SetPropagateMouseClicks(false) end
  if type(panel.SetPropagateMouseMotion) == "function" then panel:SetPropagateMouseMotion(false) end
  -- Consume panel wheel input; the embedded language layout installs its filter scroll handler below.
  if type(panel.SetScript) == "function" then panel:SetScript("OnMouseWheel", function() end) end
  panel:Hide()
  if type(panel.HookScript) == "function" then
    panel:HookScript("OnHide", function(self)
      if self.ggPresetPopup then self.ggPresetPopup:Hide() end
    end)
  end

  local title = panel.TitleText or (panel.TitleContainer and panel.TitleContainer.TitleText)
  if not title or type(title.SetText) ~= "function" then
    title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if title and type(title.SetPoint) == "function" then
      title:SetPoint("TOP", panel, "TOP", 0, -7)
    end
  end
  if title and type(title.SetText) == "function" then
    title:SetText(self:Tr("LFG_FILTERS_TITLE"))
  end

  if not panel.CloseButton then
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -4)
    panel.CloseButton = close
  end
  panel.CloseButton:SetScript("OnClick", function()
    addon:LFGFilters_SetPanelShown(false)
    if panel.ggPresetPopup then panel.ggPresetPopup:Hide() end
    if addon.db then addon.db.lfg_filter_panel_open = false end
  end)

  local content
  if languageHeight > 0 or (self.IsForeverClient and self:IsForeverClient()) then
    if languageHeight > 0 then languageSearch.AttachPanel(panel) end
    -- Keep the language row fixed while the existing long filter list scrolls.
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 11, -31 - languageHeight)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -27, 43)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(314, 560)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    local function wheel(_, delta)
      local current = scroll:GetVerticalScroll() or 0
      local maximum = scroll:GetVerticalScrollRange() or 0
      scroll:SetVerticalScroll(math.max(0, math.min(maximum, current - delta * 32)))
    end
    scroll:SetScript("OnMouseWheel", wheel)
    panel:SetScript("OnMouseWheel", wheel)
    panel.ggContentScroll = scroll
  else
    content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", panel, "TOPLEFT", 11, -31)
    content:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -11, 43)
  end
  panel.ggContent = content

  local status = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  status:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 18, 17)
  status:SetWidth(218)
  status:SetJustifyH("LEFT")
  status:SetWordWrap(true)
  panel.ggStatus = status

  local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  reset:SetSize(76, 22)
  reset:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -14, 12)
  reset:SetText(self:Tr("LFG_FILTERS_RESET"))
  reset:SetScript("OnClick", function() addon:LFGFilters_Reset() end)
  panel.ggReset = reset

  self.lfgFilterPanel = panel
  self:LFGFilters_RebuildPanelContents()
  return panel
end

local function GetForeverDock(root, panel, competingRects)
  local screen, scale = ScreenRect(UIParent)
  local base, rootScale = ScreenRect(root)
  if not screen or not base then return false end
  local margin = FILTER_PANEL_SCREEN_MARGIN * scale
  local leftEdge, rightEdge = screen.left + margin, screen.right - margin
  local bottomEdge, topEdge = screen.bottom + margin, screen.top - margin
  local right = base.right
  for _, key in ipairs(FOREVER_SIDE_TABS) do
    local tab = addon:SafeObjectField(root, key)
    if SafeVisible(tab) then
      local rect = ScreenRect(tab)
      right = math.max(right, rect and rect.right or base.right + GetForeverSideTabWidth(root) * rootScale)
    end
  end
  right = right + FILTER_PANEL_SIDE_GAP * scale
  local left = base.left - FILTER_PANEL_SIDE_GAP * scale
  local width = panel.ggDesignWidth
  local height = math.min(panel.ggDesignHeight, math.max(320, (topEdge - bottomEdge) / scale))
  local heightScale = (topEdge - bottomEdge) / (height * scale)

  local function Candidate(available, onRight)
    local fit = math.min(1, heightScale, available / (width * scale))
    if fit < FILTER_PANEL_MIN_SCALE then return nil end
    local effective = fit * scale
    local x = onRight and right or left - width * effective
    local top = math.max(bottomEdge + height * effective, math.min(topEdge, base.top - 8 * scale))
    local bounds = { left = x, right = x + width * effective, top = top, bottom = top - height * effective }
    if IntersectsAny(bounds, competingRects) then return nil end
    return { x = (x - screen.left) / effective, y = (top - screen.bottom) / effective,
      height = height, scale = fit }
  end

  local rightDock, leftDock = Candidate(rightEdge - right, true), Candidate(left - leftEdge, false)
  if rightDock and (not leftDock or rightDock.scale >= leftDock.scale) then return rightDock end
  return leftDock or false
end

function addon:LFGFilters_LayoutPanel(competingRects)
  if PanelCombatLocked() then return false end
  local panel = self.lfgFilterPanel
  local root = self.GetLFGRootFrame and self:GetLFGRootFrame() or nil
  if not panel or not root then return true end

  if self.IsForeverClient and self:IsForeverClient() then
    if self._ggForeverBrowseOccluded then return false end
    local dock = GetForeverDock(root, panel, competingRects or CompetingWindowRects(root, _G.LFGBrowseFrame))
    panel.ggDockUnavailable = dock == false
    if dock == false then return false end
    local previous = panel.ggDock
    if not previous or previous.x ~= dock.x or previous.y ~= dock.y
        or previous.scale ~= dock.scale or previous.height ~= dock.height then
      if panel.ggPresetPopup then panel.ggPresetPopup:Hide() end
      panel:SetScale(dock.scale)
      panel:SetSize(panel.ggDesignWidth, dock.height)
      panel:ClearAllPoints()
      panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", dock.x, dock.y)
      panel.ggDock = dock
    end
    return true
  end

  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", root, "TOPRIGHT", 12, -8)
  return true
end

function addon:LFGFilters_CreateButton(searchFrame)
  searchFrame = searchFrame or (self.GetLFGSearchFrame and self:GetLFGSearchFrame()) or nil
  if not searchFrame then return nil end
  local desiredParent = (searchFrame == _G.LFGBrowseFrame and (UIParent or searchFrame)) or searchFrame
  if self.lfgFilterButton and self.lfgFilterButton:GetParent() ~= desiredParent then
    self.lfgFilterButton:Hide()
    self.lfgFilterButton:SetParent(desiredParent)
  end

  local button = self.lfgFilterButton
  if not button then
    -- Intentionally no UIPanelButtonTemplate here. Forever's native options
    -- control is a bare 16x16 utility icon (LFGOptionsButton), not a square
    -- panel button. Our filter button mirrors that visual language.
    button = CreateFrame("Button", "GroupGuardLFGFilterButton", desiredParent)
    button:SetSize(FILTER_BUTTON_SIZE, FILTER_BUTTON_SIZE)
    if type(button.SetHitRectInsets) == "function" then button:SetHitRectInsets(-2, -2, -2, -2) end
    if type(button.RegisterForClicks) == "function" then button:RegisterForClicks("LeftButtonUp") end

    local icon = CreateFilterIcon(button)
    icon:SetAlpha(0.8)
    button.Icon = icon

    button:SetScript("OnEnter", function(self)
      self.ggHover = true
      UpdateFilterButtonIconState(self)
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(addon:Tr("LFG_FILTERS"))
        GameTooltip:AddLine(addon:LFGFilters_HasActiveFilters() and addon:Tr("LFG_FILTERS_ACTIVE") or addon:Tr("LFG_FILTERS_INACTIVE"), 1, 1, 1, true)
        if addon.lfgFilterPanel and addon.lfgFilterPanel.ggDockUnavailable then
          GameTooltip:AddLine(addon:Tr("LFG_FILTERS_NO_SPACE"), 1, 0.82, 0, true)
        end
        GameTooltip:Show()
      end
    end)
    button:SetScript("OnLeave", function(self)
      self.ggHover = false
      self.ggPressed = false
      UpdateFilterButtonIconState(self)
      if GameTooltip then GameTooltip:Hide() end
    end)
    button:SetScript("OnMouseDown", function(self)
      self.ggPressed = true
      UpdateFilterButtonIconState(self)
    end)
    button:SetScript("OnMouseUp", function(self)
      self.ggPressed = false
      UpdateFilterButtonIconState(self)
    end)
    button:HookScript("OnEnable", function(self) UpdateFilterButtonIconState(self) end)
    button:HookScript("OnDisable", function(self) UpdateFilterButtonIconState(self) end)

    button:SetScript("OnClick", function()
      PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
      local root = addon.GetLFGRootFrame and addon:GetLFGRootFrame() or nil
      local shown = not (addon.db and addon.db.lfg_filter_panel_open)
      if addon.db then addon.db.lfg_filter_panel_open = shown end
      local watch = addon._ggForeverOverlapWatch
      if watch and watch.browse then
        addon:LFGFilters_UpdateForeverOverlap(watch.browse)
      elseif addon:LFGFilters_CreatePanel(root) then
        addon:LFGFilters_SetPanelShown(shown)
      end
    end)
    self.lfgFilterButton = button
  end

  button:ClearAllPoints()
  if searchFrame == _G.LFGBrowseFrame and PositionForeverFilterButton(button, searchFrame) then
    -- Positioned in the native header utility rail below OptionsButton.
  elseif searchFrame.FilterButton then
    button:SetSize(FILTER_BUTTON_SIZE, FILTER_BUTTON_SIZE)
    if button.Icon then button.Icon:SetSize(FILTER_BUTTON_ICON_SIZE, FILTER_BUTTON_ICON_SIZE) end
    button:SetPoint("TOPRIGHT", searchFrame.FilterButton, "BOTTOMRIGHT", 0, -4)
  elseif searchFrame.OptionsButton then
    button:SetSize(FILTER_BUTTON_SIZE, FILTER_BUTTON_SIZE)
    if button.Icon then button.Icon:SetSize(FILTER_BUTTON_ICON_SIZE, FILTER_BUTTON_ICON_SIZE) end
    button:SetPoint("TOPRIGHT", searchFrame.OptionsButton, "BOTTOMRIGHT", 0, -FILTER_BUTTON_VERTICAL_GAP)
  else
    button:SetSize(FILTER_BUTTON_SIZE, FILTER_BUTTON_SIZE)
    if button.Icon then button.Icon:SetSize(FILTER_BUTTON_ICON_SIZE, FILTER_BUTTON_ICON_SIZE) end
    button:SetPoint("TOPRIGHT", searchFrame, "TOPRIGHT", -12, -53)
  end

  local canGroup = self.HasClientCapability and self:HasClientCapability("lfgSearchMemberCounts")
  local canPlayer = self.HasClientCapability and self:HasClientCapability("lfgSearchPlayerInfo")
  local isForeverBrowse = self.IsForeverClient and self:IsForeverClient() and searchFrame == _G.LFGBrowseFrame
  -- The launcher must stay visible even when the filter master switch is off.
  -- Hiding the only way back into the filter panel made a saved
  -- lfg_filters_enabled=false state effectively irreversible from the LFG UI.
  -- Capability probes can also be briefly false while Forever's
  -- Blizzard_GroupFinder_VanillaStyle loads on demand, so the native Forever
  -- browse frame itself is enough to expose the button.
  local shouldShowButton = canGroup or canPlayer or isForeverBrowse
  -- UIParent-parented Forever controls must follow the Browse frame lifecycle
  -- explicitly, otherwise they remain on screen after Group Finder closes.
  if isForeverBrowse then
    shouldShowButton = shouldShowButton and not self._ggForeverBrowseOccluded and SafeVisible(searchFrame)
  end
  if type(button.SetShown) == "function" then
    button:SetShown(shouldShowButton == true)
  elseif shouldShowButton then
    button:Show()
  else
    button:Hide()
  end
  self:LFGFilters_UpdateButtonState()
  return button
end

local function StopForeverOverlapWatch()
  local watch = addon._ggForeverOverlapWatch
  if not watch or not watch.browse then return end
  watch.browse = nil
  watch:Hide()
  addon._ggForeverBrowseOccluded = nil
  if addon.lfgFilterButton then addon.lfgFilterButton:Hide() end
  addon:LFGFilters_SetPanelShown(false)
  if addon.ForeverBrowse_Hide then addon:ForeverBrowse_Hide("browse hidden") end
end

function addon:LFGFilters_UpdateForeverOverlap(browse)
  local root = (self.GetLFGRootFrame and self:GetLFGRootFrame()) or browse
  if not SafeVisible(browse) or not SafeVisible(root) then
    StopForeverOverlapWatch()
    return
  end
  local competingRects = CompetingWindowRects(root, browse)
  local occluded = IntersectsAny(ScreenRect(root) or ScreenRect(browse), competingRects)
  if occluded ~= (self._ggForeverBrowseOccluded == true) then
    self._ggForeverBrowseOccluded = occluded
    if occluded then
      self._ggForeverRefreshPending = false
      if self.ForeverBrowse_Hide then self:ForeverBrowse_Hide("overlapping game window") end
      if self.lfgFilterButton then self.lfgFilterButton:Hide() end
    else
      self:LFGFilters_CreateButton(browse)
      self:LFGFilters_ScheduleForeverPresentation(browse)
    end
  end
  local wantsPanel = not occluded and self.db and self.db.lfg_filter_panel_open == true
  if wantsPanel then self:LFGFilters_CreatePanel(root) end
  self:LFGFilters_SetPanelShown(wantsPanel == true, competingRects)
end

-- Check on a throttled update only while Browse is open. A visible map or
-- quest panel can be moved or resized without firing a show/hide event.
local function StartForeverOverlapWatch(browse)
  local watcher = addon._ggForeverOverlapWatch
  if not watcher then
    watcher = CreateFrame("Frame", nil, UIParent)
    addon._ggForeverOverlapWatch = watcher
    local elapsed = 0
    watcher:SetScript("OnUpdate", function(self, delta)
      elapsed = elapsed + delta
      if elapsed < 0.1 then return end
      elapsed = 0
      addon:LFGFilters_UpdateForeverOverlap(self.browse)
    end)
  end
  local starting = watcher.browse ~= browse
  watcher.browse = browse
  watcher:Show()
  addon:LFGFilters_UpdateForeverOverlap(browse)
  if starting and watcher.browse then addon:LFGFilters_ScheduleForeverPresentation(browse) end
end

function addon:LFGFilters_HookFrames()
  local searchFrame = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or nil
  if searchFrame then
    self:LFGFilters_CreateButton(searchFrame)
    if searchFrame == _G.LFGBrowseFrame and searchFrame.OptionsButton
        and not self._ggForeverOptionsButtonHooked and type(searchFrame.OptionsButton.HookScript) == "function" then
      self._ggForeverOptionsButtonHooked = true
      searchFrame.OptionsButton:HookScript("OnShow", function()
        if addon then addon:LFGFilters_CreateButton(_G.LFGBrowseFrame) end
      end)
    end
    local root = self.GetLFGRootFrame and self:GetLFGRootFrame() or nil
    self:LFGFilters_CreatePanel(root)

    -- Forever's launcher is parented to UIParent, so it does not inherit the
    -- Group Finder root visibility. Mirror the root lifecycle explicitly to
    -- prevent the icon from remaining on screen after the LFG window closes.
    if root and not self._ggFilterRootVisibilityHooked and type(root.HookScript) == "function" then
      self._ggFilterRootVisibilityHooked = true
      root:HookScript("OnHide", function()
        if addon._ggForeverOverlapWatch then
          StopForeverOverlapWatch()
        else
          if addon.lfgFilterButton then addon.lfgFilterButton:Hide() end
          addon:LFGFilters_SetPanelShown(false)
        end
      end)
      root:HookScript("OnShow", function()
        local activeSearch = addon.GetLFGSearchFrame and addon:GetLFGSearchFrame() or nil
        if not activeSearch then return end
        addon:LFGFilters_CreateButton(activeSearch)
        if activeSearch == _G.LFGBrowseFrame and SafeVisible(activeSearch) then
          StartForeverOverlapWatch(activeSearch)
        end
      end)
    end
    if searchFrame == _G.LFGBrowseFrame then
      self:LFGFilters_HookForeverFrame(searchFrame)
      if self.ForeverBrowse_InitNativeVisibility then self:ForeverBrowse_InitNativeVisibility(searchFrame) end
      if SafeVisible(searchFrame) then StartForeverOverlapWatch(searchFrame) end
    end

    self._ggFilterVisibilityHooks = self._ggFilterVisibilityHooks or {}
    if not self._ggFilterVisibilityHooks[searchFrame] and type(searchFrame.HookScript) == "function" then
      self._ggFilterVisibilityHooks[searchFrame] = true
      searchFrame:HookScript("OnShow", function()
        addon:LFGFilters_CreateButton(searchFrame)
        if searchFrame == _G.LFGBrowseFrame then
          StartForeverOverlapWatch(searchFrame)
        elseif addon.db and addon.db.lfg_filter_panel_open then
          addon:LFGFilters_SetPanelShown(true)
        end
      end)
      searchFrame:HookScript("OnHide", function()
        if searchFrame == _G.LFGBrowseFrame then
          StopForeverOverlapWatch()
        else
          addon:LFGFilters_SetPanelShown(false)
          if addon.lfgFilterButton then addon.lfgFilterButton:Hide() end
        end
      end)
    end
  end

  -- Retail 12.x path: no hook on the native result list. Reconcile the native
  -- dungeon filter with the saved GroupGuard selection once.
  if not (self.IsForeverClient and self:IsForeverClient()) and not self._ggModernFilterSynced then
    self._ggModernFilterSynced = true
    self:LFGFilters_SyncAdvancedFilter()
  end

end

function addon:LFGFilters_DebugDump(limit)
  limit = math.max(1, math.min(tonumber(limit) or 8, 20))
  local searchFrame = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or nil
  local total, results = nil, nil
  if searchFrame and searchFrame == _G.LFGBrowseFrame then
    local _, _, nativeIDs = self:ForeverBrowse_GetNativeNodes()
    results = nativeIDs
    total = self:SafeNumber(self:SafeObjectField(searchFrame, "totalResults"))
  elseif C_LFGList and type(C_LFGList.GetFilteredSearchResults) == "function" then
    local ok, rawTotal, rawResults = pcall(C_LFGList.GetFilteredSearchResults)
    if ok then
      total = self:SafeNumber(rawTotal, nil)
      if self:SafeCanAccessTable(rawResults) then results = rawResults end
    end
  end
  if type(results) ~= "table" and searchFrame and searchFrame ~= _G.LFGBrowseFrame then
    local nativeResults = self:SafeObjectField(searchFrame, "results")
    if self:SafeCanAccessTable(nativeResults) then
      results = nativeResults
      total = self:SafeNumber(self:SafeObjectField(searchFrame, "totalResults"), #results)
    end
  end

  print((self.printPrefix or "GroupGuard LFG:"), "LFG filter debug", "version=", self.version or "unknown")
  print((self.printPrefix or "GroupGuard LFG:"), "forever=", tostring(self.IsForeverClient and self:IsForeverClient()),
    "active=", tostring(self:LFGFilters_HasActiveFilters()))
  print((self.printPrefix or "GroupGuard LFG:"), "eventDriven=", tostring(self._ggForeverBrowseEventDriven == true),
    "providerObserver=", tostring(self._ggForeverProviderObserved == true),
    "resultSource=", self._ggForeverResultSource or "none",
    "unavailable=", tostring(self._ggForeverUnavailableResults or 0),
    "listSuppressed=", tostring(self._ggForeverNativeSuppressed == true),
    "visibilityDeferred=", tostring(self._ggForeverNativeVisibilityDeferred == true))
  print((self.printPrefix or "GroupGuard LFG:"), "dataRetries=", tostring(self._ggForeverDataRetryCount or 0), "rowTemplates=", "native", "rowMenu=", "native", "filterScope=", "independent")
  print((self.printPrefix or "GroupGuard LFG:"), "selection=", "native", "footer=", "native", "selectionError=", self._ggForeverNativeSelectionError or "none")
  local client = self.Client
  if client then print((self.printPrefix or "GroupGuard LFG:"), "client=", client.version or "unknown", "build=", tostring(client.build), "interface=", tostring(client.interfaceVersion)) end
  print((self.printPrefix or "GroupGuard LFG:"), "enabled=", tostring(self.db and self.db.lfg_filters_enabled),
    "ownView=", tostring(self._ggForeverBrowseView and SafeVisible(self._ggForeverBrowseView) or false),
    "renderError=", self._ggForeverPresentationError or "none")
  print((self.printPrefix or "GroupGuard LFG:"), "browseVisible=", tostring(SafeVisible(searchFrame)),
    "searching=", tostring(searchFrame and self:SafeBool(self:SafeObjectField(searchFrame, "searching"), false)),
    "searchFailed=", tostring(searchFrame and self:SafeBool(self:SafeObjectField(searchFrame, "searchFailed"), false)),
    "pending=", tostring(self._ggForeverRefreshPending == true),
    "hiddenReason=", self._ggForeverPresentationHiddenReason or "none")
  local function layout(frame)
    if not frame then return "unavailable" end
    local function read(method)
      local fn = self:SafeObjectMethod(frame, method)
      if not fn then return nil end
      local ok, value = pcall(fn, frame)
      if ok then return value end
    end
    local strata = self:SafeText(read("GetFrameStrata"), "unreadable")
    local level = self:SafeNumber(read("GetFrameLevel"), nil)
    local width = self:SafeNumber(read("GetWidth"), nil)
    local height = self:SafeNumber(read("GetHeight"), nil)
    local alpha = self:SafeNumber(read("GetEffectiveAlpha"), nil)
    if alpha == nil then alpha = self:SafeNumber(read("GetAlpha"), nil) end
    return strata .. ":" .. tostring(level or "unreadable")
        .. " size=" .. tostring(width or "unreadable") .. "x" .. tostring(height or "unreadable")
        .. " alpha=" .. tostring(alpha or "unreadable")
  end
  local view = self._ggForeverBrowseView
  print((self.printPrefix or "GroupGuard LFG:"), "viewLayout=", layout(view))
  print((self.printPrefix or "GroupGuard LFG:"), "scrollLayout=", layout(view and view.ScrollBox))
  -- Geometry reads on the native ScrollBox can run its layout in addon context.
  print((self.printPrefix or "GroupGuard LFG:"), "nativeListShown=", tostring(SafeShown(self:SafeObjectField(searchFrame, "ScrollBox"))),
    "browseOccluded=", tostring(self._ggForeverBrowseOccluded == true),
    "panelDockUnavailable=", tostring(self.lfgFilterPanel and self.lfgFilterPanel.ggDockUnavailable == true or false),
    "panelLayout=", layout(self.lfgFilterPanel))
  local groups, players = self:LFGFilters_GetActiveBlocks()
  local function selected(set)
    local keys = {}
    for key, value in pairs(type(set) == "table" and set or {}) do
      if value == true and type(key) == "string" then keys[#keys + 1] = key end
    end
    table_sort(keys)
    return #keys > 0 and table.concat(keys, ",") or "none"
  end
  print((self.printPrefix or "GroupGuard LFG:"), "groups=", tostring(groups), "players=", tostring(players),
    "needs=", selected(self.db and self.db.lfg_filter_group_roles), "has=", selected(self.db and self.db.lfg_filter_group_has_roles))
  print((self.printPrefix or "GroupGuard LFG:"), "classes=", selected(self.db and self.db.lfg_filter_player_classes),
    "roles=", selected(self.db and self.db.lfg_filter_player_roles),
    "min=", tostring(self.db and self.db.lfg_filter_player_min_level), "max=", tostring(self.db and self.db.lfg_filter_player_max_level))
  local shownCount, unsettledReason = self:LFGFilters_GetForeverVisibleCount()
  print((self.printPrefix or "GroupGuard LFG:"), "rawTotal=", tostring(total), "rawCount=", tostring(type(results) == "table" and #results or 0),
    "shownCount=", shownCount ~= nil and tostring(shownCount) or "unavailable",
    "viewState=", unsettledReason or "current")
  local ownView = self._ggForeverBrowseView
  local renderedCount = 0
  local acquiredCount, visibleFrames, firstFrame = 0, 0, nil
  if ownView and ownView.ScrollBox then
    ownView.ScrollBox:ForEachFrame(function(row)
      acquiredCount = acquiredCount + 1
      firstFrame = firstFrame or row
      if SafeVisible(row) then visibleFrames = visibleFrames + 1 end
      if row.resultID then renderedCount = renderedCount + 1 end
    end)
  end
  print((self.printPrefix or "GroupGuard LFG:"), "renderedRows=", tostring(renderedCount),
    "cachedCount=", tostring(self._ggForeverVisibleResults))
  print((self.printPrefix or "GroupGuard LFG:"), "acquiredFrames=", tostring(acquiredCount),
    "visibleFrames=", tostring(visibleFrames), "firstFrameLayout=", layout(firstFrame))

  if type(results) ~= "table" then return end
  if self.LFG_API_ClearCaches then self:LFG_API_ClearCaches("search") end
  local matchingCount = 0
  for i = 1, #results do
    local id = self:SafeNumber(results[i], nil)
    if id and self:LFGFilters_ResultMatches(id, searchFrame) then matchingCount = matchingCount + 1 end
  end
  print((self.printPrefix or "GroupGuard LFG:"), "matchingNow=", tostring(matchingCount))
  for i = 1, math.min(#results, limit) do
    local resultID = self:SafeNumber(results[i], nil)
    local info = resultID and self.LFG_API_GetSearchResultInfo and self:LFG_API_GetSearchResultInfo(resultID) or nil
    local player = resultID and self.LFG_API_GetSearchResultPlayerInfo and self:LFG_API_GetSearchResultPlayerInfo(resultID, 1) or nil
    local counts = resultID and self.LFG_API_GetSearchResultMemberCounts and self:LFG_API_GetSearchResultMemberCounts(resultID) or nil
    local roles = player and player.lfgRoles or nil
    print((self.printPrefix or "GroupGuard LFG:"),
      "#" .. tostring(i), "id=" .. tostring(resultID),
      "members=" .. tostring(info and info.numMembers),
      "class=" .. tostring(player and player.classFilename),
      "level=" .. tostring(player and player.level),
      "assigned=" .. tostring(player and player.assignedRole),
      "roles=" .. tostring(roles and roles.tank) .. "/" .. tostring(roles and roles.healer) .. "/" .. tostring(roles and roles.dps),
      "remaining=" .. tostring(counts and counts.TANK_REMAINING) .. "/" .. tostring(counts and counts.HEALER_REMAINING) .. "/" .. tostring(counts and counts.DAMAGER_REMAINING),
      "match=" .. tostring(resultID and self:LFGFilters_ResultMatches(resultID, searchFrame)))
  end
end

function addon:LFGFilters_Init()
  if not self.db then self:EnsureDB() end
  if self.RefreshClientCapabilities then self:RefreshClientCapabilities() end
  self:LFGFilters_HookFrames()

  -- Group finder is load-on-demand. A short retry covers clients where the
  -- ADDON_LOADED event fires before the frame's final OnLoad completes.
  if C_Timer and C_Timer.After then
    C_Timer.After(0.10, function() if addon then addon:LFGFilters_HookFrames() end end)
    C_Timer.After(0.35, function() if addon then addon:LFGFilters_HookFrames() end end)
    C_Timer.After(1.00, function() if addon then addon:LFGFilters_HookFrames() end end)
  end
end

if type(SlashCmdList) == "table" then
  SLASH_GROUPGUARDLFGFILTERS1 = "/ggfilters"
  SlashCmdList.GROUPGUARDLFGFILTERS = function() addon:LFGFilters_DebugDump() end
end
