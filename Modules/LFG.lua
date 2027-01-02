-- GroupGuard LFG — Modules / LFG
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

-- кеші/таймери LFG; сумісно з Premade Groups Filter через post-update hooks
addon._lfgFlagCache = addon._lfgFlagCache or {}
addon._lfgDebounceTimer = addon._lfgDebounceTimer or nil
addon._lfgResultFlagCache = addon._lfgResultFlagCache or {}
addon._lfgResultDebounce = addon._lfgResultDebounce or nil
addon._lfgResultRetryToken = addon._lfgResultRetryToken or 0
addon._lfgFlagReasons = addon._lfgFlagReasons or {}
addon._lfgResultFlagReasons = addon._lfgResultFlagReasons or {}

function addon:IsPremadeGroupsFilterLoaded()
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "PremadeGroupsFilter")
    return ok and loaded and true or false
  end
  if IsAddOnLoaded then
    local ok, loaded = pcall(IsAddOnLoaded, "PremadeGroupsFilter")
    return ok and loaded and true or false
  end
  return false
end

-- LFG helpers (TWW ScrollBox)
--------------------------------------------------

function addon:LFG_HasActiveListing()
  if not C_LFGList then return false end
  -- Never inspect the raw GetActiveEntryInfo return here. Midnight may attach
  -- protected/secret members to Blizzard-owned LFG tables; the SafeAPI wrapper
  -- proves table access before exposing it to feature modules.
  if self.LFG_API_GetActiveEntryInfo and self:LFG_API_GetActiveEntryInfo() then
    return true
  end
  if C_LFGList.HasActiveEntryInfo then
    local okCall, has = pcall(C_LFGList.HasActiveEntryInfo)
    return okCall and self:SafeBool(has) or false
  end
  return false
end

function addon:LFG_CanManageApplicants()
  if self.IsDisabledNow and self:IsDisabledNow() then return false end
  if not self:LFG_HasActiveListing() then return false end

  local Safe = self.Safe
  local inGroup = Safe and ((Safe.IsInGroup and Safe.IsInGroup()) or (Safe.IsInRaid and Safe.IsInRaid())) or false
  if not inGroup then return true end

  if self.PlayerCanManageGroup then return self:PlayerCanManageGroup() end
  return false
end

local function EnumerateScrollBoxFrames(sb)
  if addon and addon.SafeEnumerateScrollBoxFrames then return addon:SafeEnumerateScrollBoxFrames(sb) end
  return {}
end

local function CanAccessObject(object)
  if not object then return false end
  if addon and addon.Safe and addon.Safe.CanAccessObject then return addon.Safe.CanAccessObject(object) end
  return true
end

local function SafeField(object, ...)
  if not CanAccessObject(object) then return nil end
  local keys = { ... }
  for i = 1, #keys do
    local candidate
    if addon and addon.Safe and addon.Safe.ObjectField then
      candidate = addon.Safe.ObjectField(object, keys[i])
    else
      local ok, value = pcall(function() return object[keys[i]] end)
      if ok and addon and addon.SafeCanRead and addon:SafeCanRead(value) then candidate = value end
    end
    if candidate ~= nil then return candidate end
  end
  return nil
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

-- `fallback` stays nil when omitted. It used to become 0, so every "no ID here"
-- lookup returned the valid-looking ID 0 and the element-data and parent
-- fallbacks below were never reached.
local function SafeNumber(value, fallback)
  if not CanReadValue(value) then return fallback end

  local valueType = type(value)
  if valueType == "number" then return value end
  if valueType == "string" then return tonumber(value) or fallback end

  local ok, n = pcall(tonumber, value)
  if ok and type(n) == "number" then return n end
  return fallback
end

local function ResolveIDFromElementData(ed, wanted)
  if not (addon and addon.Safe and addon.Safe.CanAccessTable and addon.Safe.CanAccessTable(ed)) then return nil end
  local keys
  if wanted == "applicant" then
    keys = { "applicantID", "applicantId", "ApplicantID", "id", "ID" }
  else
    keys = { "resultID", "resultId", "searchResultID", "searchResultId", "id", "ID" }
  end
  for i = 1, #keys do
    local value = addon.Safe.TableField(ed, keys[i])
    local id = SafeNumber(value, nil)
    if id then return id end
  end
  local nestedKeys = { "info", "data", "elementData", "applicantInfo", "applicationInfo", "searchResultInfo" }
  for i = 1, #nestedKeys do
    local nested = addon.Safe.TableField(ed, nestedKeys[i])
    if addon.Safe.CanAccessTable(nested) then
      local id = ResolveIDFromElementData(nested, wanted)
      if id then return id end
    end
  end
  return nil
end

-- Blizzard's own field comes first: our remembered ID can be one repaint behind
-- on a recycled row.
local function GetApplicantIDFromRow(frame)
  if not CanAccessObject(frame) then return nil end
  local direct = SafeNumber(SafeField(frame, "applicantID", "applicantId", "ApplicantID"), nil)
  if direct then return direct end
  local getParent = addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(frame, "GetParent")
  if getParent then
    local ok, parent = pcall(getParent, frame)
    if ok and parent then
      local parentID = SafeNumber(SafeField(parent, "applicantID", "applicantId", "ApplicantID"), nil)
      if parentID then return parentID end
    end
  end
  local remembered = SafeNumber(SafeField(frame, "_ggLastApplicantID", "id", "ID"), nil)
  if remembered then return remembered end
  local ed = addon and addon.SafeGetElementData and addon:SafeGetElementData(frame) or nil
  return SafeNumber(ResolveIDFromElementData(ed, "applicant"), nil)
end

local function GetResultIDFromRow(frame)
  if not CanAccessObject(frame) then return nil end
  local direct = SafeNumber(SafeField(frame, "resultID", "resultId", "searchResultID", "searchResultId", "id", "ID"), nil)
  if direct then return direct end
  local ed = addon and addon.SafeGetElementData and addon:SafeGetElementData(frame) or nil
  return SafeNumber(ResolveIDFromElementData(ed, "result"), nil)
end

local function GetApplicantInfoSafe(applicantID)
  if addon and addon.LFG_API_GetApplicantInfo then return addon:LFG_API_GetApplicantInfo(applicantID) end
  return nil
end

local function GetApplicantMemberNameSafe(applicantID, memberIndex)
  if addon and addon.LFG_API_GetApplicantMemberInfo then
    local m = addon:LFG_API_GetApplicantMemberInfo(applicantID, memberIndex)
    return type(m) == "table" and m.name or nil
  end
  return nil
end

--------------------------------------------------

local function GetSocialStatusForName(name)
  if not addon or not addon.ShouldIgnoreFilteredName then return nil, false end
  local ok, ignored, status = pcall(function() return addon:ShouldIgnoreFilteredName(name) end)
  if ok then return status, ignored and true or false end
  return nil, false
end

local function IsLFGSocialModeAllowed(status)
  if not (addon and addon.db and addon.db.social_mark_lfg) then return false end
  if status == "FRIEND" then return addon.db.social_mark_friends ~= false end
  if status == "GUILD" then return addon.db.social_mark_guild ~= false end
  return false
end


-- highlight overlay that is safe even if Background is a Texture
local LFG_HIGHLIGHT_COLORS = {
  FLAG = { 0.44, 0.17, 0.15, 0.21, 0.72, 0.30, 0.24, 0.26 },
  FRIEND = { 0.16, 0.30, 0.46, 0.20, 0.34, 0.52, 0.72, 0.24 },
  GUILD = { 0.16, 0.34, 0.22, 0.20, 0.30, 0.56, 0.38, 0.23 },
}

addon.LFG_HIGHLIGHT_COLORS = LFG_HIGHLIGHT_COLORS

local function GetGGHighlightHost(rowFrame)
  if not CanAccessObject(rowFrame) then return nil end
  local host = SafeField(rowFrame, "Contents", "Content", "Button") or rowFrame
  local createTexture = addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(host, "CreateTexture")
  if not createTexture then
    local getParent = addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(host, "GetParent")
    if getParent then
      local ok, parent = pcall(getParent, host)
      if ok and CanAccessObject(parent) then host = parent end
    end
  end
  if addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(host, "CreateTexture") then return host end
  if addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(rowFrame, "CreateTexture") then return rowFrame end
  return nil
end

local function EnsureGGHighlight(host)
  if not CanAccessObject(host) then return nil end

  local existing = SafeField(host, "_ggHL")
  if not existing then
    local createTexture = addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(host, "CreateTexture")
    if not createTexture then return nil end
    local fill = createTexture(host, nil, "BACKGROUND", nil, 1)
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", host, "TOPLEFT", 4, -3)
    fill:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -4, 0)
    fill:SetColorTexture(0.17, 0.56, 0.96, 0.18)

    local top = createTexture(host, nil, "BORDER")
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
    top:SetColorTexture(0.34, 0.52, 0.72, 0.24)

    local bottom = createTexture(host, nil, "BORDER")
    bottom:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    bottom:SetColorTexture(0.34, 0.52, 0.72, 0.18)

    local stored = pcall(function()
      host._ggHL = fill
      host._ggHLTop = top
      host._ggHLBottom = bottom
    end)
    if not stored then return nil end
  end

  return SafeField(host, "_ggHL"), SafeField(host, "_ggHLTop"), SafeField(host, "_ggHLBottom")
end

local function PaintGGHighlight(rowFrame, mode)
  if not rowFrame then return end
  -- Forever decorations live exclusively in ForeverBrowse's addon-owned rows.
  -- Do not tint native ResultBG or attach cleanup state to recycled native rows.
  if addon.IsForeverClient and addon:IsForeverClient() then return end
  local host = GetGGHighlightHost(rowFrame)
  local fill, top, bottom = EnsureGGHighlight(host)
  if not fill then return end

  if not mode or mode == false then
    fill:Hide()
    if top then top:Hide() end
    if bottom then bottom:Hide() end
    return
  end

  local c = LFG_HIGHLIGHT_COLORS[mode] or LFG_HIGHLIGHT_COLORS.FLAG
  fill:SetColorTexture(c[1], c[2], c[3], c[4])
  if top then
    top:SetColorTexture(c[5] or c[1], c[6] or c[2], c[7] or c[3], c[8] or math.min((c[4] or 0.20) + 0.04, 0.26))
    top:Show()
  end
  if bottom then
    bottom:SetColorTexture(c[5] or c[1], c[6] or c[2], c[7] or c[3], math.max((c[8] or c[4] or 0.20) - 0.05, 0.14))
    bottom:Show()
  end
  fill:Show()
end

local function HideRowDecorations(row)
  if not row then return end
  PaintGGHighlight(row, false)
  local host = GetGGHighlightHost(row)
  if host and host._ggHL then host._ggHL:Hide() end
  if host and host._ggHLTop then host._ggHLTop:Hide() end
  if host and host._ggHLBottom then host._ggHLBottom:Hide() end
  if row._ggApplicantChip then row._ggApplicantChip:SetText(""); row._ggApplicantChip:Hide() end
  if row._ggApplicantCard then
    if row._ggApplicantCard.Line1 then row._ggApplicantCard.Line1:SetText("") end
    if row._ggApplicantCard.Line2 then row._ggApplicantCard.Line2:SetText("") end
    row._ggApplicantCard._ggOwnerApplicantID = nil
    row._ggApplicantCard:Hide()
  end
  if row._ggRealmBadge then row._ggRealmBadge:SetText(""); row._ggRealmBadge:Hide() end
end

local function HookRecycledLFGRow(row)
  if not CanAccessObject(row) or SafeField(row, "_ggRecycleSafeHooked") then return end
  pcall(function() row._ggRecycleSafeHooked = true end)
  local hookScript = addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(row, "HookScript")
  if hookScript then
    pcall(hookScript, row, "OnHide", HideRowDecorations)
    pcall(hookScript, row, "OnShow", HideRowDecorations)
  end
  if addon.Safe and addon.Safe.ObjectMethod and addon.Safe.ObjectMethod(row, "SetElementData") and type(hooksecurefunc) == "function" then
    GGHook(row, "SetElementData", HideRowDecorations)
  end
end

local function ClearGGHighlightsInScrollBox(sb)
  local frames = EnumerateScrollBoxFrames(sb)
  if not frames then return end

  for _, row in ipairs(frames) do
    HideRowDecorations(row)
  end
end

--------------------------------------------------
-- LFG logic
--------------------------------------------------

function addon:EvaluateApplicantFlag(id)
  if not id or not self.LFG_API_GetApplicantInfo then return false end
  self._lfgFlagCache = self._lfgFlagCache or {}
  self._lfgFlagReasons = self._lfgFlagReasons or {}

  if self._lfgFlagCache[id] ~= nil then
    return self._lfgFlagCache[id]
  end

  local info = GetApplicantInfoSafe(id)
  -- Without applicant info there is nothing to judge yet. Caching "clean" here
  -- meant the applicant stayed unmarked until some later event happened to
  -- clear the cache, which is why marks sometimes never appeared at all.
  if type(info) ~= "table" then return false end
  local num = SafeNumber(info.numMembers, 0)
  -- An unreadable member count is missing data too, not an empty application.
  local memberDataMissing = num < 1

  local function isIgnoredSocialName(name)
    if type(name) ~= "string" or name == "" or not self.ShouldIgnoreFilteredName then return false end
    local okIgnore, isIgnored = pcall(function() return self:ShouldIgnoreFilteredName(name) end)
    return okIgnore and isIgnored and true or false
  end

  -- If a friend/guild member is in the applicant composition and ignore is enabled,
  -- the whole applicant is treated as safe for filter actions.
  if type(info) == "table" and isIgnoredSocialName(info.name) then
    self._lfgFlagCache[id] = false
    self._lfgFlagReasons[id] = {}
    return false
  end
  if self.LFG_API_GetApplicantMemberInfo then
    for memberIndex = 1, num do
      local memberName = GetApplicantMemberNameSafe(id, memberIndex)
      if isIgnoredSocialName(memberName) then
        self._lfgFlagCache[id] = false
        self._lfgFlagReasons[id] = {}
        return false
      end
    end
  end

  local flagged = false
  local reasons = {}

  local function testField(label, value)
    if not CanReadValue(value) or type(value) ~= "string" or value == "" then return false end
    local ok, reason = self:GetFlagReason(value)
    if ok then
      flagged = true
      reasons[#reasons + 1] = label .. " — " .. (reason or addon:Tr("LABEL_MARKED"))
      return true
    end
    return false
  end

  if type(info) == "table" then
    testField(addon:Tr("LABEL_COMMENT"), info.comment)
    testField(addon:Tr("LABEL_NAME"), info.name)
  end

  if self.db and self.db.lfg_highlight_search_members and self.LFG_API_GetApplicantMemberInfo then
    for memberIndex = 1, num do
      local name = GetApplicantMemberNameSafe(id, memberIndex)
      if type(name) ~= "string" or name == "" then memberDataMissing = true end
      local ignored = false
      if type(name) == "string" and self.ShouldIgnoreFilteredName then
        local okIgnore, isIgnored = pcall(function() return self:ShouldIgnoreFilteredName(name) end)
        ignored = okIgnore and isIgnored and true or false
      end
      if not ignored and testField(addon:Tr("LABEL_MEMBER"), name) then break end
    end
  end

  -- A positive verdict is final, but a negative one is only trustworthy once
  -- every member actually reported in. Otherwise the next pass re-checks.
  if flagged or not memberDataMissing then
    self._lfgFlagCache[id] = flagged
    self._lfgFlagReasons[id] = reasons
  end
  return flagged
end

-- Only a pending application can be declined. For invited, cancelled or already
-- declined ones Blizzard offers no decline (its button becomes "acknowledge"),
-- so counting them left a button that did nothing and let auto-decline act on
-- someone the leader had already invited.
function addon:LFG_IsApplicantDeclinable(id)
  local info = GetApplicantInfoSafe(id)
  if type(info) ~= "table" then return false end
  if info.pendingApplicationStatus then return false end
  return info.applicationStatus == nil or info.applicationStatus == "applied"
end

function addon:LFG_EvaluateApplicantSocial(id)
  if not (self.db and self.db.social_mark_lfg) then return nil end
  if not id or not self.LFG_API_GetApplicantInfo then return nil end

  self._lfgSocialCache = self._lfgSocialCache or {}
  self._lfgSocialReasons = self._lfgSocialReasons or {}
  if self._lfgSocialCache[id] ~= nil then return self._lfgSocialCache[id] end

  local info = GetApplicantInfoSafe(id)
  local num = info and SafeNumber(info.numMembers, 0) or 0
  local mode = nil
  local reasons = {}

  local function testName(label, name)
    if not CanReadValue(name) or type(name) ~= "string" or name == "" then return nil end
    local status = GetSocialStatusForName(name)
    if status == "FRIEND" and IsLFGSocialModeAllowed("FRIEND") then
      mode = mode or "FRIEND"
      reasons[#reasons + 1] = label .. " — " .. addon:Tr("LABEL_FRIEND") .. ": " .. name
      return "FRIEND"
    elseif status == "GUILD" and IsLFGSocialModeAllowed("GUILD") then
      if mode ~= "FRIEND" then mode = "GUILD" end
      reasons[#reasons + 1] = label .. " — " .. addon:Tr("LABEL_GUILD") .. ": " .. name
      return "GUILD"
    end
    return nil
  end

  if type(info) == "table" then
    testName(addon:Tr("LABEL_NAME"), info.name)
  end

  if self.db and self.db.lfg_highlight_search_members and self.LFG_API_GetApplicantMemberInfo then
    for memberIndex = 1, num do
      local name = GetApplicantMemberNameSafe(id, memberIndex)
      testName(addon:Tr("LABEL_MEMBER"), name)
    end
  end

  self._lfgSocialCache[id] = mode or false
  self._lfgSocialReasons[id] = reasons
  return mode
end


function addon:LFG_ClearApplicantCaches()
  self._lfgFlagCache = {}
  self._lfgFlagReasons = {}
  self._lfgSocialCache = {}
  self._lfgSocialReasons = {}
  if self.LFG_API_ClearCaches then self:LFG_API_ClearCaches("applicants") end
end

function addon:LFG_ClearSearchCaches()
  self._lfgResultFlagCache = {}
  self._lfgResultFlagReasons = {}
  self._lfgResultSocialCache = {}
  self._lfgResultSocialReasons = {}
  self._lfgResultCensored = {}
  if self.LFG_API_ClearCaches then self:LFG_API_ClearCaches("search") end
end

function addon:LFG_ClearVisibleHighlights()
  if self.IsForeverClient and self:IsForeverClient() then
    if self.ForeverBrowse_RefreshRows then self:ForeverBrowse_RefreshRows(nil, true) end
    return
  end
  local viewer = self.GetLFGApplicantViewer and self:GetLFGApplicantViewer() or (LFGListFrame and LFGListFrame.ApplicationViewer)
  local vSB = viewer and viewer.ScrollBox
  if vSB then ClearGGHighlightsInScrollBox(vSB) end
  local sp = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or (LFGListFrame and LFGListFrame.SearchPanel)
  local sSB = sp and sp.ScrollBox
  if sSB then ClearGGHighlightsInScrollBox(sSB) end
end

function addon:LFG_DebouncedHighlight(delay)
  delay = tonumber(delay)
  if delay and delay <= 0.01 then delay = nil end

  delay = delay or tonumber(addon.db and addon.db.lfg_debounce) or 0.08
  if delay < 0.05 then delay = 0.05 end
  if addon.RunDebounced then
    return addon:RunDebounced("lfg_applicant_highlight", delay, function()
      if addon.LFG_HighlightRows then addon:LFG_HighlightRows() end
    end)
  end

  if addon._lfgDebounceTimer then return end
  addon._lfgDebounceTimer = true
  local function run()
    addon._lfgDebounceTimer = nil
    addon:LFG_HighlightRows()
  end
  if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
end

function addon:LFG_HighlightRows()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then return end
  local viewer = self.GetLFGApplicantViewer and self:GetLFGApplicantViewer() or (LFGListFrame and LFGListFrame.ApplicationViewer)
  local sb = viewer and viewer.ScrollBox
  if not sb then return end

  if not self.db or not self.db.lfg_highlight then
    ClearGGHighlightsInScrollBox(sb)
    return
  end

  local frames = EnumerateScrollBoxFrames(sb)
  if not frames then return end

  -- The ScrollBox only holds visible rows. Start from the full scan result and
  -- correct the visible part; replacing it hid the decline button whenever the
  -- marked applicants were scrolled out of view.
  local flaggedMap = {}
  for id in pairs(self._lfgFlagged or {}) do flaggedMap[id] = true end
  for _, row in ipairs(frames) do
    HookRecycledLFGRow(row)
    local applicantID = GetApplicantIDFromRow(row)
    local mode = nil
    if applicantID then
      if self.LFG_HookApplicantTooltip then self:LFG_HookApplicantTooltip(row) end
      local flagged = self:EvaluateApplicantFlag(applicantID) and true or false
      flaggedMap[applicantID] = flagged and self:LFG_IsApplicantDeclinable(applicantID) or nil
      if flagged then
        mode = "FLAG"
      elseif self.db.social_mark_lfg and self.LFG_EvaluateApplicantSocial then
        mode = self:LFG_EvaluateApplicantSocial(applicantID)
      end
    end
    PaintGGHighlight(row, mode)
  end

  self._lfgFlagged = flaggedMap
  if self.LFG_UpdateButton then self:LFG_UpdateButton() end
end

function addon:LFG_DebouncedHighlightResults(delay)
  delay = tonumber(delay)
  if delay and delay <= 0.01 then delay = nil end

  delay = delay or tonumber(addon.db and addon.db.lfg_debounce) or 0.08
  if delay < 0.05 then delay = 0.05 end
  if addon.RunDebounced then
    return addon:RunDebounced("lfg_search_highlight", delay, function()
      if addon.LFG_RetryHighlightSearchResults then addon:LFG_RetryHighlightSearchResults() end
    end)
  end

  if addon._lfgResultDebounce then return end
  addon._lfgResultDebounce = true
  local function run()
    addon._lfgResultDebounce = nil
    addon:LFG_RetryHighlightSearchResults()
  end
  if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
end

function addon:EvaluateSearchResultFlag(resultID)
  if not resultID or not C_LFGList or not C_LFGList.GetSearchResultInfo then return false, false end

  self._lfgResultFlagCache = self._lfgResultFlagCache or {}
  self._lfgResultFlagReasons = self._lfgResultFlagReasons or {}
  if self._lfgResultFlagCache[resultID] ~= nil then
    return self._lfgResultFlagCache[resultID], false
  end

  local info = addon.LFG_API_GetSearchResultInfo and addon:LFG_API_GetSearchResultInfo(resultID) or nil
  if not info then return false, true end

  local leaderInfo = addon.LFG_API_GetSearchResultLeaderInfo and addon:LFG_API_GetSearchResultLeaderInfo(resultID) or nil
  local leaderName = (type(leaderInfo) == "table" and leaderInfo.name) or info.leaderName
  if self.NormalizePlayerNameForClient then leaderName = self:NormalizePlayerNameForClient(leaderName) end

  local function normalizeName(name)
    if self.NormalizePlayerNameForClient then return self:NormalizePlayerNameForClient(name) end
    return name
  end

  local function isIgnoredSocialName(name)
    name = normalizeName(name)
    if type(name) ~= "string" or name == "" or not self.ShouldIgnoreFilteredName then return false end
    local okIgnore, isIgnored = pcall(function() return self:ShouldIgnoreFilteredName(name) end)
    return okIgnore and isIgnored and true or false
  end

  -- Retail historically treats a listing containing an ignored friend/guild member
  -- as safe as a whole. Keep that behavior unchanged there. Forever exposes a
  -- real per-member roster, so ignoring one social member must not suppress rule
  -- checks for the leader and the rest of the composition.
  local foreverClient = self.IsForeverClient and self:IsForeverClient() or false
  if not foreverClient then
    if isIgnoredSocialName(leaderName) then
      self._lfgResultFlagCache[resultID] = false
      self._lfgResultFlagReasons[resultID] = {}
      return false, false
    end

    local preNumMembers = info.numMembers
    local preNumKnown = CanReadValue(preNumMembers)
    local preNum = preNumKnown and SafeNumber(preNumMembers, 0) or 0
    if preNum < 1 and leaderName then preNum = 1 end
    if C_LFGList.GetSearchResultPlayerInfo then
      for memberIndex = 1, preNum do
        local playerInfo = addon.LFG_API_GetSearchResultPlayerInfo and addon:LFG_API_GetSearchResultPlayerInfo(resultID, memberIndex) or nil
        if type(playerInfo) == "table" and isIgnoredSocialName(playerInfo.name) then
          self._lfgResultFlagCache[resultID] = false
          self._lfgResultFlagReasons[resultID] = {}
          return false, false
        end
      end
    end
  end

  local flagged = false
  local reasons = {}
  local seen = {}
  local function testField(label, value, isPlayerName)
    if isPlayerName then value = normalizeName(value) end
    if not CanReadValue(value) or type(value) ~= "string" or value == "" then return false end
    -- On Forever social-ignore applies to that player only; it must not hide
    -- Cyrillic/rule matches belonging to other members of the same listing.
    if isPlayerName and foreverClient and isIgnoredSocialName(value) then return false end
    if isPlayerName then
      local key = string.lower(value)
      if seen[key] then return false end
      seen[key] = true
    end
    local ok, reason = self:GetFlagReason(value)
    if ok then
      flagged = true
      reasons[#reasons + 1] = label .. " — " .. (reason or addon:Tr("LABEL_MARKED"))
      return true
    end
    return false
  end

  -- 12.1: while a listing is censored the client withholds name/comment/voiceChat,
  -- so testing them would produce a false "clean" verdict. The row is recorded as
  -- censored instead, and only the fields that stay readable are checked.
  self._lfgResultCensored = self._lfgResultCensored or {}
  local censored = self:LFG_IsSearchResultCensored(resultID, info)
  self._lfgResultCensored[resultID] = censored or nil

  if not censored then
    testField(addon:Tr("LABEL_TITLE"), info.name, false)
    testField(addon:Tr("LABEL_COMMENT"), info.comment, false)
    testField(addon:Tr("LABEL_VOICE"), info.voiceChat, false)
  end

  -- Forever renders searchResultInfo.leaderName as the visible row title and
  -- GetSearchResultLeaderInfo().name in the tooltip. Prefer the dedicated leader
  -- API when available, then fall back to searchResultInfo.leaderName.
  testField(addon:Tr("LABEL_LEADER"), leaderName, true)
  if self.db and self.db.scan_group_guilds then
    local leaderGuild = (type(leaderInfo) == "table" and leaderInfo.guildName) or info.leaderGuildName
    if not (foreverClient and isIgnoredSocialName(leaderName)) then
      testField(addon:Tr("LABEL_GUILD"), leaderGuild, false)
    end
  end

  if flagged then
    self._lfgResultFlagCache[resultID] = true
    self._lfgResultFlagReasons[resultID] = reasons
    return true, false
  end

  if not (self.db and self.db.lfg_highlight_search_members) then
    self._lfgResultFlagCache[resultID] = false
    self._lfgResultFlagReasons[resultID] = reasons
    return false, false
  end
  if not C_LFGList.GetSearchResultPlayerInfo then
    self._lfgResultFlagCache[resultID] = false
    self._lfgResultFlagReasons[resultID] = reasons
    return false, false
  end

  local numMembers = info.numMembers
  local numKnown = CanReadValue(numMembers)
  local num = numKnown and SafeNumber(numMembers, 0) or 0
  if num < 1 and leaderName then num = 1 end
  local loaded = 0
  for memberIndex = 1, num do
    local playerInfo = addon.LFG_API_GetSearchResultPlayerInfo and addon:LFG_API_GetSearchResultPlayerInfo(resultID, memberIndex) or nil
    if type(playerInfo) == "table" then
      local name = normalizeName(playerInfo.name)
      local ignored = false
      if type(name) == "string" and self.ShouldIgnoreFilteredName then
        local okIgnore, isIgnored = pcall(function() return self:ShouldIgnoreFilteredName(name) end)
        ignored = okIgnore and isIgnored and true or false
      end
      if not ignored and testField(addon:Tr("LABEL_MEMBER"), name, true) then
        self._lfgResultFlagCache[resultID] = true
        self._lfgResultFlagReasons[resultID] = reasons
        return true, false
      end
      if not ignored and self.db and self.db.scan_group_guilds and testField(addon:Tr("LABEL_GUILD"), playerInfo.guildName, false) then
        self._lfgResultFlagCache[resultID] = true
        self._lfgResultFlagReasons[resultID] = reasons
        return true, false
      end
      if CanReadValue(name) and type(name) == "string" and name ~= "" then
        loaded = loaded + 1
      end
    end
  end

  local pending = (not numKnown) or loaded < num
  if not pending then
    self._lfgResultFlagCache[resultID] = false
    self._lfgResultFlagReasons[resultID] = reasons
  end
  return false, pending
end

function addon:LFG_EvaluateSearchResultSocial(resultID)
  if not (self.db and self.db.social_mark_lfg) then return nil, false end
  if not resultID or not C_LFGList or not C_LFGList.GetSearchResultInfo then return nil, false end

  self._lfgResultSocialCache = self._lfgResultSocialCache or {}
  self._lfgResultSocialReasons = self._lfgResultSocialReasons or {}
  if self._lfgResultSocialCache[resultID] ~= nil then
    return self._lfgResultSocialCache[resultID], false
  end

  local info = addon.LFG_API_GetSearchResultInfo and addon:LFG_API_GetSearchResultInfo(resultID) or nil
  if not info then return nil, true end

  local mode = nil
  local reasons = {}
  local loaded = 0

  local function testName(label, name)
    if not CanReadValue(name) or type(name) ~= "string" or name == "" then return nil end
    local status = GetSocialStatusForName(name)
    if status == "FRIEND" and IsLFGSocialModeAllowed("FRIEND") then
      mode = mode or "FRIEND"
      reasons[#reasons + 1] = label .. " — " .. addon:Tr("LABEL_FRIEND") .. ": " .. name
      return "FRIEND"
    elseif status == "GUILD" and IsLFGSocialModeAllowed("GUILD") then
      if mode ~= "FRIEND" then mode = "GUILD" end
      reasons[#reasons + 1] = label .. " — " .. addon:Tr("LABEL_GUILD") .. ": " .. name
      return "GUILD"
    end
    return nil
  end

  local leaderInfo = addon.LFG_API_GetSearchResultLeaderInfo and addon:LFG_API_GetSearchResultLeaderInfo(resultID) or nil
  local leaderName = (type(leaderInfo) == "table" and leaderInfo.name) or info.leaderName
  if self.NormalizePlayerNameForClient then leaderName = self:NormalizePlayerNameForClient(leaderName) end
  testName(addon:Tr("LABEL_LEADER"), leaderName)

  local numMembers = info.numMembers
  local numKnown = CanReadValue(numMembers)
  local num = numKnown and SafeNumber(numMembers, 0) or 0

  if self.db and self.db.lfg_highlight_search_members and C_LFGList.GetSearchResultPlayerInfo then
    for memberIndex = 1, num do
      local playerInfo = addon.LFG_API_GetSearchResultPlayerInfo and addon:LFG_API_GetSearchResultPlayerInfo(resultID, memberIndex) or nil
      if type(playerInfo) == "table" then
        local name = playerInfo.name
        if self.NormalizePlayerNameForClient then name = self:NormalizePlayerNameForClient(name) end
        testName(addon:Tr("LABEL_MEMBER"), name)
        if CanReadValue(name) and type(name) == "string" and name ~= "" then
          loaded = loaded + 1
        end
      end
    end
  end

  -- Names are often withheld (always on Retail), but the client still counts
  -- the friends and guild members inside each group.
  if not mode then
    local friends = SafeNumber(info.numBNetFriends, 0) + SafeNumber(info.numCharFriends, 0)
    local guild = SafeNumber(info.numGuildMates, 0)
    if friends > 0 and IsLFGSocialModeAllowed("FRIEND") then
      mode = "FRIEND"
      reasons[#reasons + 1] = addon:Tr("LABEL_FRIEND") .. ": " .. friends
    elseif guild > 0 and IsLFGSocialModeAllowed("GUILD") then
      mode = "GUILD"
      reasons[#reasons + 1] = addon:Tr("LABEL_GUILD") .. ": " .. guild
    end
  end

  local pending = (not numKnown) or loaded < num
  if not pending then self._lfgResultSocialCache[resultID] = mode or false end
  -- Retail often withholds member names, so a result can stay pending for good.
  -- The reasons already found are still valid and the tooltip needs them.
  if mode or not pending then self._lfgResultSocialReasons[resultID] = reasons end

  return mode, pending
end

-- One verdict per search result for every view: "FLAG", "FRIEND", "GUILD" or nil.
-- A rule match outranks social marks; the player's own listing is never marked.
function addon:LFG_GetSearchResultVerdict(resultID)
  local info = self:LFG_API_GetSearchResultInfo(resultID)
  if type(info) == "table" and info.hasSelf == true then return nil end
  if self:EvaluateSearchResultFlag(resultID) then return "FLAG" end
  return (self:LFG_EvaluateSearchResultSocial(resultID)) or nil
end

-- Rows currently on screen. On Forever that is GroupGuard's own list while it
-- is shown; otherwise Blizzard's.
function addon:LFG_GetVisibleSearchRows()
  local own = self._ggForeverBrowseView
  if own and own:IsShown() then return self:SafeEnumerateScrollBoxFrames(own.ScrollBox) end
  local panel = self:GetLFGSearchFrame()
  return self:SafeEnumerateScrollBoxFrames(self:SafeObjectField(panel, "ScrollBox"))
end

-- 12.1: told once per listing that the player's own group text was censored.
-- Blizzard already shows its own dialog, so this stays a single quiet chat line
-- rather than a banner or a sound.
function addon:NotifyCensoredActiveEntry()
  if not (self.db and self.db.lfg_tooltips ~= nil) then return end
  if self.IsDisabledNow and self:IsDisabledNow() then return end
  if self._censoredEntryNotified then return end
  self._censoredEntryNotified = true
  print(self.printPrefix, self:Tr("LFG_CENSORED_ENTRY"))
end

function addon:ClearCensoredEntryNotice()
  self._censoredEntryNotified = false
end

function addon:LFG_AddSearchTooltip(tooltip, resultID)
  if not (self.db and self.db.lfg_tooltips) then return end
  if self.IsDisabledNow and self:IsDisabledNow() then return end
  if not tooltip or not resultID then return end

  local mode = self:LFG_GetSearchResultVerdict(resultID)

  -- 12.1: a censored row is worth a tooltip even with no verdict, otherwise the
  -- player cannot tell "no rule matched" apart from "the text was unreadable".
  local censored = self._lfgResultCensored and self._lfgResultCensored[resultID] or false
  if not mode and not censored then return end

  local now = GetTime and GetTime() or 0
  local cacheKey = (mode or "NONE") .. (censored and ":CENSORED" or "")
  if tooltip._ggLastResultID == resultID and tooltip._ggLastMode == cacheKey and (tooltip._ggLastAddedAt or 0) + 0.05 > now then return end
  tooltip._ggLastResultID = resultID
  tooltip._ggLastMode = cacheKey
  tooltip._ggLastAddedAt = now

  tooltip:AddLine(" ")
  if mode == "FRIEND" then
    tooltip:AddLine("|cff44aaff" .. addon:Tr("TOOLTIP_FRIEND_GROUP") .. "|r")
  elseif mode == "GUILD" then
    tooltip:AddLine("|cff44ff77" .. addon:Tr("TOOLTIP_GUILD_GROUP") .. "|r")
  elseif mode == "FLAG" then
    tooltip:AddLine("|cffff5544GroupGuard LFG|r")
  else
    tooltip:AddLine("|cffaaaaaaGroupGuard LFG|r")
  end

  if censored then
    tooltip:AddLine("• " .. addon:Tr("LFG_CENSORED_TITLE"), 0.85, 0.85, 0.85, true)
    tooltip:AddLine("  " .. addon:Tr(self:IsForeverClient() and "LFG_CENSORED_DETAIL_FOREVER" or "LFG_CENSORED_DETAIL"), 0.65, 0.65, 0.65, true)
  end

  if not mode then
    tooltip:Show()
    return
  end

  if self.db.lfg_tooltip_reasons then
    local reasons = nil
    if mode == "FLAG" then
      reasons = self._lfgResultFlagReasons and self._lfgResultFlagReasons[resultID]
    else
      reasons = self._lfgResultSocialReasons and self._lfgResultSocialReasons[resultID]
    end

    if type(reasons) == "table" and #reasons > 0 then
      for i = 1, math.min(#reasons, 4) do
        if mode == "FRIEND" then
          tooltip:AddLine("• " .. tostring(reasons[i]), 0.35, 0.72, 1.00, true)
        elseif mode == "GUILD" then
          tooltip:AddLine("• " .. tostring(reasons[i]), 0.35, 1.00, 0.48, true)
        else
          tooltip:AddLine("• " .. tostring(reasons[i]), 1, 0.78, 0.38, true)
        end
      end
    else
      tooltip:AddLine("• " .. addon:Tr("TOOLTIP_MARKED"), 1, 0.78, 0.38, true)
    end
  else
    tooltip:AddLine("• " .. addon:Tr("TOOLTIP_MARKED"), 1, 0.78, 0.38, true)
  end
  tooltip:Show()
end

function addon:LFG_AddApplicantTooltip(row)
  if not (self.db and self.db.lfg_tooltips) then return end
  if self.IsDisabledNow and self:IsDisabledNow() then return end
  if not row or not GameTooltip then return end

  local applicantID = GetApplicantIDFromRow(row)
  if not applicantID then return end

  local flagged = self:EvaluateApplicantFlag(applicantID)
  local mode = flagged and "FLAG" or nil
  if not mode and self.LFG_EvaluateApplicantSocial then
    mode = self:LFG_EvaluateApplicantSocial(applicantID)
  end
  if not mode then return end

  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  if mode == "FRIEND" then
    GameTooltip:AddLine("|cff44aaff" .. addon:Tr("TOOLTIP_FRIEND_APP") .. "|r")
  elseif mode == "GUILD" then
    GameTooltip:AddLine("|cff44ff77" .. addon:Tr("TOOLTIP_GUILD_APP") .. "|r")
  else
    GameTooltip:AddLine("|cffffaa44GroupGuard LFG|r")
  end

  if self.db.lfg_tooltip_reasons then
    local reasons = nil
    if mode == "FLAG" then
      reasons = self._lfgFlagReasons and self._lfgFlagReasons[applicantID]
    else
      reasons = self._lfgSocialReasons and self._lfgSocialReasons[applicantID]
    end

    if type(reasons) == "table" and #reasons > 0 then
      for i = 1, math.min(#reasons, 4) do
        if mode == "FRIEND" then
          GameTooltip:AddLine("• " .. tostring(reasons[i]), 0.35, 0.72, 1.00, true)
        elseif mode == "GUILD" then
          GameTooltip:AddLine("• " .. tostring(reasons[i]), 0.35, 1.00, 0.48, true)
        else
          GameTooltip:AddLine("• " .. tostring(reasons[i]), 1, 0.78, 0.38, true)
        end
      end
    else
      GameTooltip:AddLine("• " .. addon:Tr("TOOLTIP_MARKED"), 1, 0.78, 0.38, true)
    end
  else
    GameTooltip:AddLine("• " .. addon:Tr("TOOLTIP_MARKED"), 1, 0.78, 0.38, true)
  end
  GameTooltip:Show()
end

function addon:LFG_HookApplicantTooltip(row)
  local Safe = self.Safe
  if not (Safe and Safe.CanAccessObject and Safe.CanAccessObject(row)) then return end
  -- Own flag: ApplicantEnhancements marks the same rows with
  -- _ggApplicantTooltipHooked, and sharing it meant only one tooltip existed.
  if Safe.ObjectField and Safe.ObjectField(row, "_ggApplicantReasonHooked") == true then return end
  local hookScript = Safe.ObjectMethod and Safe.ObjectMethod(row, "HookScript")
  if not hookScript then return end
  local okFlag = pcall(function() row._ggApplicantReasonHooked = true end)
  if not okFlag then return end
  pcall(hookScript, row, "OnEnter", function(frame)
    if addon and addon.LFG_AddApplicantTooltip then addon:LFG_AddApplicantTooltip(frame) end
  end)
  pcall(hookScript, row, "OnLeave", function(frame)
    if GameTooltip and GameTooltip.GetOwner and GameTooltip.Hide then
      local okOwner, owner = pcall(GameTooltip.GetOwner, GameTooltip)
      if okOwner and owner == frame then pcall(GameTooltip.Hide, GameTooltip) end
    end
  end)
end

function addon:InitPGFIntegration()
  if self._pgfIntegrated then return end
  if self.SupportsPGFIntegration and not self:SupportsPGFIntegration() then return end
  if self.db and self.db.pgf_integration == false then return end
  if not self:IsPremadeGroupsFilterLoaded() then return end

  local candidates = {}
  if type(PremadeGroupsFilter) == "table" then candidates[#candidates + 1] = PremadeGroupsFilter end
  if type(PremadeGroupsFilter) == "table" and type(PremadeGroupsFilter.Debug) == "table" then candidates[#candidates + 1] = PremadeGroupsFilter.Debug end
  if #candidates == 0 then return end

  local function refreshResults(delay)
    if addon and addon.db and addon.db.pgf_integration ~= false and addon.LFG_DebouncedHighlightResults then
      addon:LFG_DebouncedHighlightResults(delay or 0.05)
    end
  end

  local hooked = false
  local function safeHook(tableRef, methodName, delay, resetCaches)
    if type(tableRef) ~= "table" or type(tableRef[methodName]) ~= "function" then return end
    local key = "PGF:" .. tostring(tableRef) .. ":" .. methodName
    local ok
    if addon.SafeHookOnce then
      ok = addon:SafeHookOnce(key, tableRef, methodName, function()
        if resetCaches and addon.LFG_ClearSearchCaches then
          addon:LFG_ClearSearchCaches()
        end
        refreshResults(delay)
      end)
    elseif type(hooksecurefunc) == "function" then
      ok = GGHook(tableRef, methodName, function() refreshResults(delay) end)
    end
    hooked = hooked or ok
  end

  for _, PGF in ipairs(candidates) do
    safeHook(PGF, "FilterSearchResults", 0.05)
    safeHook(PGF, "DoFilterSearchResults", 0.08)
    safeHook(PGF, "OnLFGListSearchPanelUpdateResultList", 0.08)
    safeHook(PGF, "OnLFGListSearchEntryUpdate", 0.04)
    safeHook(PGF, "ResetSearchEntries", 0.08, true)
  end

  self._pgfIntegrated = hooked and true or false
end

function addon:LFG_RetryHighlightSearchResults(force)
  local sp = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or (LFGListFrame and LFGListFrame.SearchPanel)
  if not (sp and sp.IsVisible and sp:IsVisible()) then return end
  if self._lfgResultRetryScheduled and not force then return end
  if force then self._lfgResultRetryScheduled = false end

  self._lfgResultRetryScheduled = true
  self._lfgResultRetryToken = (self._lfgResultRetryToken or 0) + 1
  local token = self._lfgResultRetryToken
  self:LFG_ClearSearchCaches()

  local delays = { 0.08, 0.30 }
  if not (C_Timer and C_Timer.After) then
    addon:LFG_HighlightSearchResults()
    addon._lfgResultRetryScheduled = false
    return
  end
  for index, delay in ipairs(delays) do
    C_Timer.After(delay, function()
      if addon._lfgResultRetryToken ~= token then return end
      -- Release the latch first: an error while painting must not block every
      -- later refresh of the search list.
      if index == #delays then addon._lfgResultRetryScheduled = false end
      addon:LFG_HighlightSearchResults()
    end)
  end
end

function addon:LFG_HighlightSearchResults()
  if self.IsForeverClient and self:IsForeverClient() then
    if self.ForeverBrowse_RefreshRows then self:ForeverBrowse_RefreshRows() end
    return
  end
  local sp = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or (LFGListFrame and LFGListFrame.SearchPanel)
  local sb = sp and sp.ScrollBox
  if not sb then return end
  if sp.IsVisible and not sp:IsVisible() then return end

  if not self.db or not self.db.lfg_highlight then
    ClearGGHighlightsInScrollBox(sb)
    return
  end

  local frames = EnumerateScrollBoxFrames(sb)
  if not frames then return end

  for _, row in ipairs(frames) do
    HookRecycledLFGRow(row)
    local rid = GetResultIDFromRow(row)
    local mode = nil
    if rid then mode = self:LFG_GetSearchResultVerdict(rid) end
    PaintGGHighlight(row, mode)
  end
end

function addon:LFG_HighlightSearchResult(resultID)
  if not CanReadValue(resultID) then return false end
  resultID = tonumber(resultID)
  if not resultID then return false end
  if self.IsForeverClient and self:IsForeverClient() then
    return self.ForeverBrowse_RefreshRows and self:ForeverBrowse_RefreshRows(resultID) or false
  end
  local sp = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or (LFGListFrame and LFGListFrame.SearchPanel)
  local sb = sp and sp.ScrollBox
  if not sb or (sp.IsVisible and not sp:IsVisible()) then return false end

  local frames = EnumerateScrollBoxFrames(sb)
  if not frames then return false end
  for _, row in ipairs(frames) do
    if GetResultIDFromRow(row) == resultID then
      HookRecycledLFGRow(row)
      if not self.db or not self.db.lfg_highlight then
        PaintGGHighlight(row, nil)
        return true
      end
      PaintGGHighlight(row, self:LFG_GetSearchResultVerdict(resultID))
      return true
    end
  end
  return false
end

function addon:LFG_HookViewer()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then return end
  local viewer = self.GetLFGApplicantViewer and self:GetLFGApplicantViewer() or (LFGListFrame and LFGListFrame.ApplicationViewer)
  if not viewer then return end

  local sb = viewer.ScrollBox
  if sb and self.SafeObserveScrollBox then
    self:SafeObserveScrollBox(sb, "lfg:applicant-viewer", function()
      addon:LFG_DebouncedHighlight(0.05)
    end, function()
      addon:LFG_DebouncedHighlight(0.08)
    end)
  end

  if not addon._hookedViewerUpdate then
    addon._hookedViewerUpdate = true
    -- LFGListApplicationViewer_UpdateApplicants does not exist in Mainline;
    -- UpdateInfo and UpdateResults below are the real refresh points.
    if type(LFGListApplicationViewer_UpdateInfo) == "function" then
      GGHook("LFGListApplicationViewer_UpdateInfo", function()
        addon:LFG_DebouncedHighlight()
      end)
    end
    if type(LFGListApplicationViewer_UpdateResults) == "function" then
      GGHook("LFGListApplicationViewer_UpdateResults", function()
        addon:LFG_DebouncedHighlight()
      end)
    end
  end
end

function addon:LFG_HookSearchPanel()
  -- Observing the native provider/rows is unnecessary for our separate view.
  -- LFGFilters follows game events and frame lifecycle scripts; row
  -- painting and tooltips must not run against Blizzard's recycled buttons.
  if self.IsForeverClient and self:IsForeverClient() then return end
  local sp = self.GetLFGSearchFrame and self:GetLFGSearchFrame() or (LFGListFrame and LFGListFrame.SearchPanel)
  local sb = sp and sp.ScrollBox
  if sb and self.SafeObserveScrollBox then
    self:SafeObserveScrollBox(sb, "lfg:search-panel", function()
      addon:LFG_DebouncedHighlightResults(0.05)
    end, function()
      addon:LFG_DebouncedHighlightResults(0.08)
    end)
  end

  -- Mainline 12.x search tooltip.
  if not addon._ggTooltipHookedMainline and type(LFGListUtil_SetSearchEntryTooltip) == "function" then
    local ok = GGHook("LFGListUtil_SetSearchEntryTooltip", function(tooltip, resultID)
      if addon and addon.LFG_AddSearchTooltip then addon:LFG_AddSearchTooltip(tooltip, resultID) end
    end)
    if ok then addon._ggTooltipHookedMainline = true end
  end

  if addon.InitPGFIntegration then addon:InitPGFIntegration() end
  -- Mainline 12.1 reveal/censor hooks are capability guarded internally.
  if addon.LFG_InstallCensorHooks then addon:LFG_InstallCensorHooks() end

  if not addon._ggHookedSearchPanelMainline then
    local hooked = false
    if type(LFGListSearchPanel_UpdateResults) == "function" then
      hooked = GGHook("LFGListSearchPanel_UpdateResults", function()
        addon:LFG_RetryHighlightSearchResults()
      end) or hooked
    end
    if type(LFGListSearchPanel_UpdateResultList) == "function" then
      hooked = GGHook("LFGListSearchPanel_UpdateResultList", function()
        addon:LFG_RetryHighlightSearchResults()
      end) or hooked
    end
    if type(LFGListSearchEntry_Update) == "function" then
      hooked = GGHook("LFGListSearchEntry_Update", function()
        addon:LFG_DebouncedHighlightResults(0.08)
      end) or hooked
    end
    if hooked then addon._ggHookedSearchPanelMainline = true end
  end

end

function addon:LFG_LayoutButton()
  local btn = self.lfgButton
  local parent = self.GetLFGApplicantViewer and self:GetLFGApplicantViewer() or (LFGListFrame and LFGListFrame.ApplicationViewer)
  if not btn or not parent then return end
  if self.Safe and self.Safe.CanAccessObject and not self.Safe.CanAccessObject(parent) then return end

  btn:ClearAllPoints()
  btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, -28)
end

function addon:LFG_CreateButton()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then
    if self.lfgButton then self.lfgButton:Hide() end
    return
  end
  if self.lfgButton then
    self:LFG_HookViewer()
    self:LFG_LayoutButton()
    return
  end

  local parent = self.GetLFGApplicantViewer and self:GetLFGApplicantViewer() or (LFGListFrame and LFGListFrame.ApplicationViewer)
  if not parent then return end
  local Safe = self.Safe
  if Safe and Safe.CanAccessObject and not Safe.CanAccessObject(parent) then return end

  local btn = CreateFrame("Button", "GroupGuardLFGDeclineBtn", parent, "UIPanelButtonTemplate")
  btn:SetSize(172, 20)
  btn:SetText(addon:Tr("LFG_DECLINE_BUTTON_FMT", 0))
  btn:SetFrameStrata("DIALOG")
  local parentLevel = 1
  local getLevel = Safe and Safe.ObjectMethod and Safe.ObjectMethod(parent, "GetFrameLevel")
  if getLevel then
    local okLevel, value = pcall(getLevel, parent)
    parentLevel = okLevel and (self:SafeNumber(value, 1) or 1) or 1
  end
  btn:SetFrameLevel(parentLevel + 10)
  if btn.SetNormalFontObject then btn:SetNormalFontObject(GameFontNormalSmall) end
  if btn.SetHighlightFontObject then btn:SetHighlightFontObject(GameFontHighlightSmall) end
  btn:SetHitRectInsets(0, 0, 0, 0)
  btn:SetScript("OnClick", function()
    if addon and addon.LFG_DeclineFlagged then addon:LFG_DeclineFlagged("manual") end
  end)
  btn:HookScript("OnShow", function() addon:LFG_LayoutButton() end)
  btn:Hide()
  self.lfgButton = btn

  self:LFG_LayoutButton()
  -- Layout is a frame-script concern, not a method-call concern. Hook the two
  -- scripts directly so template internals may call Show/SetSize freely without
  -- making GroupGuard part of those protected method paths.
  local hookScript = Safe and Safe.ObjectMethod and Safe.ObjectMethod(parent, "HookScript")
  if hookScript then
    pcall(hookScript, parent, "OnShow", function() addon:LFG_LayoutButton() end)
    pcall(hookScript, parent, "OnSizeChanged", function() addon:LFG_LayoutButton() end)
  end
  self:LFG_HookViewer()
end

function addon:LFG_GetFlaggedCount(flagged)
  local count = 0
  for _ in pairs(flagged or {}) do count = count + 1 end
  return count
end

-- finishAuto rescans, and the rescan starts auto-decline again. Without a limit
-- an application the client refuses to decline was retried forever, printing a
-- failure to chat each time. After that it is left to the manual button.
local MAX_AUTO_DECLINE_ATTEMPTS = 3

function addon:LFG_BuildFlaggedList(flagged, skipKnown)
  local list = {}
  self._lfgAutoDeclined = self._lfgAutoDeclined or {}
  local failures = self._lfgDeclineFailures or {}
  for id in pairs(flagged or {}) do
    if not skipKnown or (not self._lfgAutoDeclined[id] and (failures[id] or 0) < MAX_AUTO_DECLINE_ATTEMPTS) then
      list[#list + 1] = id
    end
  end
  table.sort(list)
  return list
end

function addon:LFG_DeclineApplicants(appIDs, source)
  -- Етап 1: чи є що відхиляти, API та права.
  if type(appIDs) ~= "table" or #appIDs == 0 then return 0 end
  if not C_LFGList or not C_LFGList.DeclineApplicant then return 0 end
  if not self:LFG_CanManageApplicants() then return 0 end

  source = source or "manual"
  -- Етап 2: обмеження Blizzard.
  -- Never fire applicant actions into an active Blizzard addon restriction
  -- (combat, encounter, Mythic+, PvP, restricted map); auto-decline retries on
  -- the next applicant scan after ADDON_RESTRICTION_STATE_CHANGED.
  local Safe = self.Safe
  local restriction = Safe and Safe.ActiveActionRestriction and Safe.ActiveActionRestriction()
  if restriction then
    if source ~= "auto" then
      print((self.printPrefix or "GroupGuard LFG:"), self:Tr("ACTION_RESTRICTED_FMT", Safe.ActionRestrictionLabel(restriction)))
    end
    return 0
  end
  self._lfgAutoDeclined = self._lfgAutoDeclined or {}
  self._lfgManualDeclined = self._lfgManualDeclined or {}
  self._lfgDeclineInFlight = self._lfgDeclineInFlight or {}

  -- Етап 3: ліміт за прохід і пауза між запитами.
  local sourceCache = (source == "auto") and self._lfgAutoDeclined or self._lfgManualDeclined
  local maxCount = #appIDs
  if source == "auto" then
    if self._lfgAutoDeclineRunning then return 0 end
    maxCount = math.max(1, tonumber(self.db and self.db.lfg_auto_decline_batch_limit) or 5)
    if maxCount > #appIDs then maxCount = #appIDs end
  end

  local delayStep = tonumber(self.db and self.db.lfg_auto_decline_delay) or 0.12
  if delayStep < 0.03 then delayStep = 0.03 end
  if delayStep > 1.0 then delayStep = 1.0 end

  local scheduled = 0
  local declined = 0
  local failed = 0
  local details = {}

  local function noteReason(id)
    local reasons = self._lfgFlagReasons and self._lfgFlagReasons[id]
    if type(reasons) == "table" and #reasons > 0 and #details < 2 then
      details[#details + 1] = tostring(reasons[1])
    end
  end

  local function markLocal(id, kind)
    sourceCache[id] = true
    self._lfgDeclineInFlight[id] = kind or source
  end

  local function clearFlagged(id)
    if self._lfgFlagged then self._lfgFlagged[id] = nil end
  end

  local function unmarkLocal(id)
    sourceCache[id] = nil
    if self._lfgDeclineInFlight then self._lfgDeclineInFlight[id] = nil end
  end

  -- Етап 4а: ручне відхилення.
  if source == "manual" then
    -- Manual decline must run directly from the user's click. An application
    -- that is still pending after an earlier click may be tried again.
    for i = 1, maxCount do
      local id = appIDs[i]
      if id and not self._lfgDeclineInFlight[id] then
        noteReason(id)
        local ok = pcall(C_LFGList.DeclineApplicant, id)
        if ok then
          declined = declined + 1
          markLocal(id, "manual")
          clearFlagged(id)
        else
          failed = failed + 1
        end
      end
    end

    self._lfgDeclineInFlight = {}
    if self.LFG_UpdateButton then self:LFG_UpdateButton() end
    if self.LFG_DebouncedHighlight then self:LFG_DebouncedHighlight(nil) end
    local function rescan()
      if addon and addon.LFG_ScanApplicants then addon:LFG_ScanApplicants() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.05, rescan) else rescan() end

    if declined > 0 or failed > 0 then
      if failed > 0 then
        print((self.printPrefix or "GroupGuard LFG:"), addon:Tr("LFG_DECLINE_SUMMARY", declined, failed))
      else
        print((self.printPrefix or "GroupGuard LFG:"), addon:Tr("LFG_DECLINE_DONE"))
      end
    end
    return declined
  end

  -- Етап 4б: автоматичне відхилення серією запитів із паузою.
  self._lfgAutoDeclineRunning = true
  if self.BeginActionSequence then
    self:BeginActionSequence("lfg_auto_decline", delayStep * maxCount + 0.8)
  end

  local function finishAuto()
    if addon then
      addon._lfgDeclineInFlight = {}
      addon._lfgAutoDeclineRunning = false
    end
    if addon and addon.LFG_ScanApplicants then addon:LFG_ScanApplicants() end
    if addon and addon.EndActionSequence then addon:EndActionSequence("lfg_auto_decline") end

    if declined > 0 then
      local detailText = table.concat(details, " • ")
      if detailText == "" then detailText = addon:Tr("LFG_MARKED_RULES") end
      if addon.NotifyLFGAutoDeclined then addon:NotifyLFGAutoDeclined(declined, detailText) end
    elseif failed > 0 then
      print((addon.printPrefix or "GroupGuard LFG:"), addon:Tr("LFG_DECLINE_SUMMARY", 0, failed))
    end
  end

  for i = 1, maxCount do
    local id = appIDs[i]
    if id and not sourceCache[id] and not self._lfgDeclineInFlight[id] then
      scheduled = scheduled + 1
      markLocal(id, "auto")
      noteReason(id)
      local function attempt()
        if not addon or not C_LFGList or not C_LFGList.DeclineApplicant then unmarkLocal(id); failed = failed + 1; return end
        if not (addon.db and addon.db.lfg_auto_decline) then unmarkLocal(id); return end
        if addon.LFG_CanManageApplicants and not addon:LFG_CanManageApplicants() then unmarkLocal(id); failed = failed + 1; return end
        -- A restriction can begin between scheduled steps; leave the rest for the next scan.
        local safe = addon.Safe
        if safe and safe.ActiveActionRestriction and safe.ActiveActionRestriction() then unmarkLocal(id); return end
        local ok = pcall(C_LFGList.DeclineApplicant, id)
        if ok then
          declined = declined + 1
          clearFlagged(id)
        else
          failed = failed + 1
          unmarkLocal(id)
          addon._lfgDeclineFailures = addon._lfgDeclineFailures or {}
          addon._lfgDeclineFailures[id] = (addon._lfgDeclineFailures[id] or 0) + 1
        end
      end
      if C_Timer and C_Timer.After then C_Timer.After(delayStep * (scheduled - 1), attempt) else attempt() end
    end
  end

  if scheduled > 0 then
    if self.LFG_UpdateButton then self:LFG_UpdateButton() end
    if self.LFG_DebouncedHighlight then self:LFG_DebouncedHighlight(nil) end
    if C_Timer and C_Timer.After then C_Timer.After(delayStep * scheduled + 0.18, finishAuto) else finishAuto() end
  else
    self._lfgAutoDeclineRunning = false
    if self.EndActionSequence then self:EndActionSequence("lfg_auto_decline") end
  end
  return scheduled
end

function addon:LFG_DeclineFlagged(source)
  source = source or "manual"
  if source == "manual" and self.LFG_API_GetApplicants then
    self._lfgFlagCache = {}
    self._lfgFlagReasons = {}
    self._lfgSocialCache = {}
    self._lfgSocialReasons = {}

    if self.LFG_API_ClearCaches then self:LFG_API_ClearCaches("applicants") end
    local fresh = {}
    local apps = self.LFG_API_GetApplicants and self:LFG_API_GetApplicants() or {}
    for _, appID in ipairs(apps or {}) do
      if self:EvaluateApplicantFlag(appID) and self:LFG_IsApplicantDeclinable(appID) then
        fresh[appID] = true
      end
    end
    self._lfgFlagged = fresh
  end

  if not self._lfgFlagged then return 0 end
  local list = self:LFG_BuildFlaggedList(self._lfgFlagged, source == "auto")
  return self:LFG_DeclineApplicants(list, source)
end

function addon:LFG_AutoDeclineFlagged(flagged)
  if not (self.db and self.db.lfg_auto_decline) then return 0 end
  if not self:LFG_CanManageApplicants() then return 0 end
  local list = self:LFG_BuildFlaggedList(flagged, true)
  return self:LFG_DeclineApplicants(list, "auto")
end

function addon:LFG_UpdateButton()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then
    if self.lfgButton then self.lfgButton:Hide() end
    return
  end
  -- Do not hide the manual button just because auto-decline is enabled.
  -- Auto-decline can be blocked by Blizzard protected UI rules or by changing LFG rights;
  -- the button is the safe fallback for any marked applicants that remain.
  if not self.db or not self.db.lfg_show_button then
    if self.lfgButton then self.lfgButton:Hide() end
    return
  end
  if not self.lfgButton then self:LFG_CreateButton() end
  if not self.lfgButton then return end

  local count = 0
  if self._lfgFlagged then
    for _ in pairs(self._lfgFlagged) do count = count + 1 end
  end

  if not self:LFG_CanManageApplicants() or count <= 0 then
    self.lfgButton:Hide()
    return
  end

  local template = (self.db.lfg_button_text and tostring(self.db.lfg_button_text)) or addon:Tr("LFG_DECLINE_BUTTON_FMT")
  local okText
  if string.find(template, "%%d") then
    local ok, formatted = pcall(string.format, template, count)
    okText = ok and formatted or addon:Tr("LFG_DECLINE_BUTTON_FMT", count)
  else
    okText = template .. " (" .. tostring(count) .. ")"
  end
  self.lfgButton:SetText(okText)
  local fontString = self.lfgButton.Text or _G[self.lfgButton:GetName() .. "Text"]
  local textWidth = fontString and fontString:GetUnboundedStringWidth() or 120
  local width = math.max(132, math.min(182, math.ceil(textWidth) + 28))
  self.lfgButton:SetSize(width, 20)
  if self.LFG_LayoutButton then self:LFG_LayoutButton() end
  self.lfgButton:Show()
end

function addon:LFG_ScanApplicants()
  if self.SupportsLFGApplicantUI and not self:SupportsLFGApplicantUI() then
    self._lfgFlagged = {}
    self._lfgFlagCache = {}
    self._lfgFlagReasons = {}
    self._lfgSocialCache = {}
    self._lfgSocialReasons = {}
    if self.lfgButton then self.lfgButton:Hide() end
    return
  end
  if not self.LFG_API_GetApplicants then
    self._lfgFlagged = {}
    self._lfgFlagCache = {}
    self._lfgFlagReasons = {}
    self._lfgSocialCache = {}
    self._lfgSocialReasons = {}
    self._lfgAutoDeclined = {}
    self._lfgManualDeclined = {}
    self._lfgDeclineInFlight = {}
    self:LFG_UpdateButton()
    self:LFG_DebouncedHighlight()
    return
  end

  local active = self:LFG_HasActiveListing()
  if not active then
    self._lfgFlagged = {}
    self._lfgFlagCache = {}
    self._lfgFlagReasons = {}
    self._lfgSocialCache = {}
    self._lfgSocialReasons = {}
    self._lfgAutoDeclined = {}
    self._lfgManualDeclined = {}
    self._lfgDeclineInFlight = {}
    self._lfgDeclineFailures = {}
    self:LFG_UpdateButton()
    self:LFG_DebouncedHighlight()
    return
  end

  -- Етап 1: відкинути старі вердикти.
  self._lfgFlagCache = {}
  self._lfgFlagReasons = {}
  self._lfgSocialCache = {}
  self._lfgSocialReasons = {}

  local apps = self.LFG_API_GetApplicants and self:LFG_API_GetApplicants() or {}
  if type(apps) ~= "table" then apps = {} end
  -- Етап 2: усі заявки, а не лише видимі рядки.
  local flagged = {}
  for _, appID in ipairs(apps) do
    if self:EvaluateApplicantFlag(appID) and self:LFG_IsApplicantDeclinable(appID) then
      flagged[appID] = true
    end
  end

  -- Етап 3: авто-відхилення, кнопка, підсвітка.
  self._lfgFlagged = flagged
  if self.LFG_AutoDeclineFlagged then self:LFG_AutoDeclineFlagged(flagged) end
  self:LFG_UpdateButton()
  self:LFG_DebouncedHighlight()
end

--------------------------------------------------
