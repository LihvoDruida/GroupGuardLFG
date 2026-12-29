-- GroupGuard LFG — client/flavor capability detection
-- Keep compatibility decisions capability-based. WoW Forever currently shares
-- much of the modern 12.x runtime, while exposing the VanillaStyle group finder.
local addonName, addon = ...

local type, tonumber, tostring, ipairs = type, tonumber, tostring, ipairs

local function HasFunction(tbl, key)
  return type(tbl) == "table" and type(tbl[key]) == "function"
end


local function TrimText(value)
  if type(value) ~= "string" then return nil end
  value = value:gsub("^%s+", ""):gsub("%s+$", "")
  return value ~= "" and value or nil
end

-- Forever's Group Finder identifies players by character nickname only.  It does
-- not expose a reliable realm identity for search results, and forcing Retail's
-- Name-Realm model onto those strings breaks social/rule matching.  Keep the
-- client-specific identity policy in one place so every module sees the same
-- player name while Retail remains realm-aware.
function addon:NormalizePlayerNameForClient(name)
  name = TrimText(name)
  if not name then return nil end
  if self:IsForeverClient() then
    local nickname = name:match("^([^-]+)%-.+$")
    nickname = TrimText(nickname)
    if nickname then return nickname end
  end
  return name
end

function addon:UsesRealmQualifiedPlayerNames()
  return not self:IsForeverClient()
end

-- Blizzard project IDs (Blizzard_ProjectConstants and FrameXML Constants.lua).
-- One 12.x executable runs several game types: Mainline, Camelot (WoW Forever)
-- and Plunderstorm (WoWLabs). WOW_PROJECT_CAMELOT is only defined while the
-- Camelot game type is loaded, so the numeric values are kept as fallbacks.
local PROJECT_IDS = {
  MAINLINE = 1, CLASSIC = 2, WOWLABS = 3, BURNING_CRUSADE_CLASSIC = 5,
  WRATH_CLASSIC = 11, CATACLYSM_CLASSIC = 14, CAMELOT = 18, MISTS_CLASSIC = 19,
}

local function ProjectID(name)
  return tonumber(_G["WOW_PROJECT_" .. name]) or PROJECT_IDS[name]
end

-- Classic variants by project, with the interface major version as fallback.
local CLASSIC_VARIANTS = {
  { project = "CLASSIC", variant = "era", major = 1 },
  { project = "BURNING_CRUSADE_CLASSIC", variant = "tbc", major = 2 },
  { project = "WRATH_CLASSIC", variant = "wrath", major = 3 },
  { project = "CATACLYSM_CLASSIC", variant = "cata", major = 4 },
  { project = "MISTS_CLASSIC", variant = "mists", major = 5 },
}

local CLIENT_NAMES = {
  forever = "WoW Forever (Camelot)",
  plunderstorm = "Plunderstorm (WoWLabs)",
  wowhack = "Retail (WoWHack)",
  retail = "Retail",
  era = "Classic Era",
  sod = "Season of Discovery",
  tbc = "Burning Crusade Classic",
  wrath = "Wrath of the Lich King Classic",
  cata = "Cataclysm Classic",
  mists = "Mists of Pandaria Classic",
  unknown = "Unknown client",
}

local BUILD_CHANNEL_NAMES = { beta = "Beta", ptr = "PTR", test = "Test" }

-- A boolean client query. Never trusts an unreadable (secret) answer.
local function QueryFlag(fn)
  if type(fn) ~= "function" then return false end
  local ok, value = pcall(function() return fn() == true end)
  return ok and value == true
end

local function GameRule(name)
  return QueryFlag(type(C_GameRules) == "table" and C_GameRules[name] or nil)
end

local function BuildChannel()
  if QueryFlag(IsBetaBuild) then return "beta" end
  if QueryFlag(IsPublicTestClient) then return "ptr" end
  if QueryFlag(IsTestBuild) then return "test" end
  return "live"
end

function addon:RefreshClientCapabilities()
  local version, build, buildDate, interfaceVersion = nil, nil, nil, nil
  if type(GetBuildInfo) == "function" then
    local ok, v, b, d, i = pcall(GetBuildInfo)
    if ok then
      version, build, buildDate, interfaceVersion = v, b, d, tonumber(i)
    end
  end

  local versionText = type(version) == "string" and version or ""
  local iface = interfaceVersion or 0
  local project = self.SafeNumber and self:SafeNumber(WOW_PROJECT_ID) or tonumber(WOW_PROJECT_ID)
  local mainlineID, wowlabsID, camelotID = ProjectID("MAINLINE"), ProjectID("WOWLABS"), ProjectID("CAMELOT")

  -- WoW Forever is the Camelot game type. Its project ID is authoritative: the
  -- same game type can ship on a 12.x interface. The 16xxx interface / 1.60.x
  -- version only identify it when the project says nothing contradictory.
  local foreverBuild = (iface >= 16000 and iface < 17000) or versionText:match("^1%.60%.") ~= nil
  local isForever = (project ~= nil and project == camelotID)
    or (foreverBuild and project ~= mainlineID and project ~= wowlabsID)
  local isPlunderstorm = not isForever and ((project ~= nil and project == wowlabsID) or GameRule("IsPlunderstorm"))
  local isMainline = not isForever and not isPlunderstorm and not self:IsClassicProjectID(project)
    and ((project ~= nil and project == mainlineID) or iface >= 100000)
  local isWoWHack = isMainline and GameRule("IsWoWHack")
  local isRetail12 = isMainline and iface >= 120000 and iface < 130000

  local classicVariant
  if not isForever and not isPlunderstorm and not isMainline then
    for _, entry in ipairs(CLASSIC_VARIANTS) do
      if project ~= nil and project == ProjectID(entry.project) then classicVariant = entry.variant; break end
    end
    if not classicVariant and iface >= 10000 and iface < 100000 then
      local major = math.floor(iface / 10000)
      for _, entry in ipairs(CLASSIC_VARIANTS) do
        if entry.major == major then classicVariant = entry.variant; break end
      end
      classicVariant = classicVariant or "era"
    end
  end
  local isClassic = classicVariant ~= nil
  local isClassicEra = classicVariant == "era"

  local seasonID
  if isClassicEra and C_Seasons and type(C_Seasons.GetActiveSeason) == "function" then
    local ok, id = pcall(C_Seasons.GetActiveSeason)
    if ok then
      if self.SafeNumber then seasonID = self:SafeNumber(id) else seasonID = tonumber(id) end
    end
  end
  local discoveryID = Enum and Enum.SeasonID and Enum.SeasonID.SeasonOfDiscovery
  local isSeasonOfDiscovery = isClassicEra and discoveryID ~= nil and seasonID == discoveryID
  if isSeasonOfDiscovery then classicVariant = "sod" end

  self.Client = self.Client or {}
  self.Client.version = versionText
  self.Client.build = build
  self.Client.buildDate = buildDate
  self.Client.interfaceVersion = iface
  self.Client.projectID = project
  self.Client.isForever = isForever
  self.Client.isPlunderstorm = isPlunderstorm
  self.Client.isWoWHack = isWoWHack
  self.Client.isRetail12 = isRetail12
  self.Client.isRetail = isMainline
  self.Client.isClassic = isClassic
  self.Client.isClassicEra = isClassicEra
  self.Client.classicVariant = classicVariant
  self.Client.seasonID = seasonID
  self.Client.isSeasonOfDiscovery = isSeasonOfDiscovery
  self.Client.isHardcore = GameRule("IsHardcoreActive")
  self.Client.buildChannel = BuildChannel()
  self.Client.gameType = isForever and "camelot" or (isPlunderstorm and "plunderstorm"
    or (isWoWHack and "wowhack" or (isMainline and "mainline" or (isClassic and "classic" or "unknown"))))
  self.Client.flavor = isForever and "forever" or (isPlunderstorm and "plunderstorm" or (isMainline and "retail"
    or (isSeasonOfDiscovery and "sod" or (isClassic and "classic" or "unknown"))))
  self.Client.groupFinderStyle = isForever and "vanilla-style" or (isMainline and "mainline" or (isClassic and "classic" or "none"))
  self.Client.displayName = nil

  local caps = self.Client.capabilities or {}
  self.Client.capabilities = caps

  caps.lfg = type(C_LFGList) == "table"
  caps.lfgSearch = caps.lfg and HasFunction(C_LFGList, "Search")
  caps.lfgSearchResults = caps.lfg and (HasFunction(C_LFGList, "GetFilteredSearchResults") or HasFunction(C_LFGList, "GetSearchResults"))
  caps.lfgCategories = caps.lfg and HasFunction(C_LFGList, "GetAvailableCategories")
  caps.lfgActivities = caps.lfg and HasFunction(C_LFGList, "GetAvailableActivities")
  caps.lfgCategoryInfo = caps.lfg and HasFunction(C_LFGList, "GetLfgCategoryInfo")
  caps.lfgActivityGroupInfo = caps.lfg and HasFunction(C_LFGList, "GetActivityGroupInfo")
  caps.lfgSearchInfo = caps.lfg and HasFunction(C_LFGList, "GetSearchResultInfo")
  caps.lfgSearchPlayerInfo = caps.lfg and HasFunction(C_LFGList, "GetSearchResultPlayerInfo")
  caps.lfgSearchMemberCounts = caps.lfg and HasFunction(C_LFGList, "GetSearchResultMemberCounts")
  caps.lfgLeaderInfo = caps.lfg and HasFunction(C_LFGList, "GetSearchResultLeaderInfo")
  caps.lfgApplicants = caps.lfg and HasFunction(C_LFGList, "GetApplicants") and HasFunction(C_LFGList, "GetApplicantInfo") and HasFunction(C_LFGList, "GetApplicantMemberInfo")
  caps.lfgDeclineApplicant = caps.lfg and HasFunction(C_LFGList, "DeclineApplicant")
  caps.lfgAdvancedFilter = caps.lfg and HasFunction(C_LFGList, "GetAdvancedFilter") and HasFunction(C_LFGList, "SaveAdvancedFilter")
  caps.lfgCensor = caps.lfg and HasFunction(C_LFGList, "RevealCensoredSearchResult")
  caps.lfgRoles = type(C_LFGListRoles) == "table" and HasFunction(C_LFGListRoles, "GetRoles")
  caps.scrollBox = type(ScrollUtil) == "table" or type(CreateScrollBoxListLinearView) == "function" or type(CreateScrollBoxListTreeListView) == "function"
  caps.modernLFGFrame = _G.LFGListFrame ~= nil
  caps.foreverLFGFrame = _G.LFGBrowseFrame ~= nil or _G.LFGParentFrame ~= nil or _G.LFGListingFrame ~= nil
  -- Applicant management is a Mainline ApplicationViewer workflow. Forever can
  -- expose overlapping C_LFGList functions without exposing that UI, so API
  -- presence alone is not enough to enable applicant-only features.
  caps.lfgApplicantUI = not isForever and _G.LFGListFrame ~= nil and _G.LFGListFrame.ApplicationViewer ~= nil

  -- Feature-level capabilities used by settings and modules. Keep these based on
  -- API contracts rather than frame presence because Blizzard LFG UI is LoD.
  caps.lfgSearchUI = caps.lfgSearchResults and caps.lfgSearchInfo and (isRetail12 or isForever or caps.modernLFGFrame or caps.foreverLFGFrame)
  caps.lfgSearchMemberRules = caps.lfgSearchUI and caps.lfgSearchPlayerInfo
  caps.lfgSearchRoleNeeds = caps.lfgSearchUI and caps.lfgSearchMemberCounts
  caps.lfgSearchTooltips = caps.lfgSearchUI and caps.lfgSearchInfo
  caps.lfgBrowseMetadata = caps.lfgCategories and caps.lfgActivities and caps.lfgCategoryInfo
  caps.lfgActivityGroups = caps.lfgActivityGroupInfo
  caps.lfgRealmInsights = (not isForever) and caps.lfgSearchUI and caps.lfgLeaderInfo
  caps.lfgApplicantActions = (not isForever) and caps.lfgApplicants and caps.lfgDeclineApplicant
  caps.pgfIntegration = not isForever
  caps.partyUninvite = (type(C_PartyInfo) == "table" and HasFunction(C_PartyInfo, "UninviteUnit")) or type(UninviteUnit) == "function"
  caps.raidPromoteAssistant = (type(C_PartyInfo) == "table" and HasFunction(C_PartyInfo, "PromoteToAssistant")) or type(PromoteToAssistant) == "function"
  caps.raidDemoteAssistant = (type(C_PartyInfo) == "table" and HasFunction(C_PartyInfo, "DemoteAssistant")) or type(DemoteAssistant) == "function"
  caps.frameMarkers = isRetail12 or isForever or _G.CompactRaidFrameContainer ~= nil or _G.CompactPartyFrame ~= nil

  return self.Client
end

function addon:IsClassicProjectID(project)
  if project == nil then return false end
  for _, entry in ipairs(CLASSIC_VARIANTS) do
    if project == ProjectID(entry.project) then return true end
  end
  return false
end

-- Human-readable client identity, e.g. "WoW Forever (Camelot) 1.60.1.70862 · PTR".
function addon:GetClientDisplayName()
  if not self.Client then self:RefreshClientCapabilities() end
  local client = self.Client or {}
  if client.displayName then return client.displayName end
  local key = client.isForever and "forever" or (client.isPlunderstorm and "plunderstorm"
    or (client.isWoWHack and "wowhack" or (client.isRetail and "retail" or (client.classicVariant or "unknown"))))
  local text = CLIENT_NAMES[key] or CLIENT_NAMES.unknown
  local version = TrimText(client.version)
  if version then
    local build = TrimText(tostring(client.build or ""))
    text = text .. " " .. version .. ((build and not version:find(build, 1, true)) and ("." .. build) or "")
  end
  if client.isHardcore then text = text .. " · Hardcore" end
  local channel = BUILD_CHANNEL_NAMES[client.buildChannel or ""]
  if channel then text = text .. " · " .. channel end
  client.displayName = text
  return text
end

function addon:IsForeverClient()
  if not self.Client then self:RefreshClientCapabilities() end
  return self.Client and self.Client.isForever == true
end

function addon:IsRetail12Client()
  if not self.Client then self:RefreshClientCapabilities() end
  return self.Client and self.Client.isRetail12 == true
end

function addon:HasClientCapability(name)
  if not self.Client or not self.Client.capabilities then self:RefreshClientCapabilities() end
  return self.Client and self.Client.capabilities and self.Client.capabilities[name] == true
end

-- The active search frame is intentionally resolved at call time because both
-- Blizzard group finder implementations are load-on-demand.
function addon:GetLFGSearchFrame()
  if _G.LFGBrowseFrame then return _G.LFGBrowseFrame end
  local modern = _G.LFGListFrame
  if modern and modern.SearchPanel then return modern.SearchPanel end
  return nil
end

function addon:GetLFGRootFrame()
  if _G.LFGParentFrame then return _G.LFGParentFrame end
  if _G.LFGListFrame then return _G.LFGListFrame end
  if _G.PVEFrame then return _G.PVEFrame end
  if _G.LookingForGroupFrame then return _G.LookingForGroupFrame end
  if _G.LFDParentFrame then return _G.LFDParentFrame end
  return nil
end

function addon:GetLFGApplicantViewer()
  local modern = _G.LFGListFrame
  return modern and modern.ApplicationViewer or nil
end

function addon:SupportsLFGApplicantUI()
  -- Resolve this dynamically because Blizzard_GroupFinder is load-on-demand.
  -- Never infer support from C_LFGList.GetApplicants on Forever: the client can
  -- expose APIs that have no matching ApplicationViewer surface.
  if self:IsForeverClient() then return false end
  return self:GetLFGApplicantViewer() ~= nil
end

function addon:SupportsLFGApplicantSettings()
  -- Settings are created before the Mainline ApplicationViewer may exist, so
  -- use the API contract here and keep Forever explicitly excluded.
  if self:IsForeverClient() then return false end
  return self:HasClientCapability("lfgApplicantActions")
end

function addon:SupportsPGFIntegration()
  return self:HasClientCapability("pgfIntegration")
end

function addon:SupportsPartyUninvite()
  return self:HasClientCapability("partyUninvite")
end

function addon:SupportsRaidAssistActions()
  return self:HasClientCapability("raidPromoteAssistant")
end

addon:RefreshClientCapabilities()
