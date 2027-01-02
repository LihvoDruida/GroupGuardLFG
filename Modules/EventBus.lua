-- GroupGuard LFG — Runtime / Event Bus
local addonName, addon = ...

local eventFrame = CreateFrame("Frame")
local wasInGroup = false
local pausedClean = false
local C_Timer = C_Timer

local function SafeRegisterEvent(event)
  if eventFrame and eventFrame.RegisterEvent then
    pcall(eventFrame.RegisterEvent, eventFrame, event)
  end
end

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

local function SafeInGroupOrRaid()
  return SafeIsInGroup() or SafeIsInRaid()
end

SafeRegisterEvent("ADDON_LOADED")
SafeRegisterEvent("GROUP_ROSTER_UPDATE")
SafeRegisterEvent("GROUP_JOINED")
SafeRegisterEvent("PLAYER_ENTERING_WORLD")
SafeRegisterEvent("PLAYER_REGEN_ENABLED")
SafeRegisterEvent("PLAYER_REGEN_DISABLED")
-- 12.x / Forever: encounter, Mythic+, PvP and map restrictions on group actions.
SafeRegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
SafeRegisterEvent("UI_SCALE_CHANGED")
SafeRegisterEvent("DISPLAY_SIZE_CHANGED")
SafeRegisterEvent("LFG_LIST_AVAILABILITY_UPDATE")
SafeRegisterEvent("CVAR_UPDATE")
SafeRegisterEvent("LFG_LIST_APPLICANT_LIST_UPDATED")
SafeRegisterEvent("LFG_LIST_APPLICANT_UPDATED")
SafeRegisterEvent("LFG_LIST_APPLICATION_STATUS_UPDATED")
SafeRegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
SafeRegisterEvent("UNIT_NAME_UPDATE")
SafeRegisterEvent("UNIT_CONNECTION")
SafeRegisterEvent("ZONE_CHANGED_NEW_AREA")
SafeRegisterEvent("GUILD_ROSTER_UPDATE")
SafeRegisterEvent("GUILD_RANKS_UPDATE")
SafeRegisterEvent("FRIENDLIST_UPDATE")
SafeRegisterEvent("BN_FRIEND_ACCOUNT_ONLINE")
SafeRegisterEvent("BN_FRIEND_ACCOUNT_OFFLINE")
SafeRegisterEvent("BN_FRIEND_INFO_CHANGED")
SafeRegisterEvent("BN_CONNECTED")
SafeRegisterEvent("PLAYER_GUILD_UPDATE")
SafeRegisterEvent("RAID_ROSTER_UPDATE")
SafeRegisterEvent("PARTY_LEADER_CHANGED")
SafeRegisterEvent("LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS")
SafeRegisterEvent("LFG_LIST_ENTRY_EXPIRED_TIMEOUT")
SafeRegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED")
SafeRegisterEvent("LFG_LIST_SEARCH_FAILED")
SafeRegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
SafeRegisterEvent("REPORT_PLAYER_RESULT")
-- 12.1 (Curse of Ula'tek): censorship state of the player's own listing.
-- Missing on older clients, which is why registration is wrapped in pcall.
SafeRegisterEvent("LFG_LIST_CENSORED_ACTIVE_ENTRY_UPDATE")
SafeRegisterEvent("LFG_LIST_REVEALED_CENSORED_ACTIVE_ENTRY")


-- Startup steps used to run as one unbroken chain: a Lua error in any of them
-- (most often the settings pages, which touch the most Blizzard UI) silently
-- killed every step after it, so buttons, LFG hooks and the applicant column
-- simply never appeared. Each step is isolated now, and so is every step of the
-- recurring LFG refresh below.
local function SafeInit(label, method, ...)
  if type(addon[method]) ~= "function" then return true end
  local ok, err = pcall(addon[method], addon, ...)
  if not ok then
    addon._initFailures = addon._initFailures or {}
    addon._initFailures[label] = tostring(err)
    if addon.debug then
      print(addon.printPrefix, "init failed:", label, tostring(err))
    end
  elseif addon._initFailures then
    -- A later success means the step recovered; /gg debug must not report it.
    addon._initFailures[label] = nil
  end
  return ok
end

addon.SafeInitStep = SafeInit

-- Group state evaluation / event scheduler
--------------------------------------------------

local function CleanupRuntimeState()
  if addon.ClearFrameMarkers then addon:ClearFrameMarkers() end
  if addon and addon.ClearAlert then addon:ClearAlert() end
  if addon.HideLeavePrompt then addon:HideLeavePrompt() end
  if addon.kickButton then addon.kickButton:Hide() end
  if addon.leaveButton then addon.leaveButton:Hide() end
  if addon.LayoutBannerActionButtons then addon:LayoutBannerActionButtons() end
  if addon.lfgButton then addon.lfgButton:Hide() end
  addon._groupOffenders = {}
  addon._groupOffenderKeys = {}
  addon._groupOffenderTargets = {}
  addon._groupSocialKeys = {}
  addon._lfgFlagged = {}
  addon._lfgAutoDeclined = {}
  addon._lfgManualDeclined = {}
  addon._lfgDeclineInFlight = {}
end

local function EvaluateGroupState()
  if addon.IsDisabledNow and addon:IsDisabledNow() then
    CleanupRuntimeState()
    return
  end

  if not SafeInGroupOrRaid() then
    CleanupRuntimeState()
    if addon.LFG_UpdateButton then addon:LFG_UpdateButton() end
    return
  end

  local detected, name, reasonKey, guild = addon:CheckGroup()
  if addon._needsRecheck then
    addon:ScheduleNeedsRecheck(10, 0.45)
  end

  if detected then
    addon:HandleGroupDetected(name, guild)
  elseif not addon._needsRecheck then
    addon._alertActive = false
    addon._placeholderShown = false
    -- The player who caused the question is gone; do not let a late click leave
    -- a clean group.
    if addon._leavePromptAuto then addon:HideLeavePrompt() end
  end
end

-- Auto-leave asks once per newly reported player. Zoning into a dungeon resets
-- the alert state, and the question used to come back (or the group was left)
-- on every loading screen although the player had already declined.
function addon:HandleGroupDetected(name, guild)
  local isNew = self:NotifyGroupDetected(name, guild)
  if not (self.db and self.db.auto_leave) then return end
  if self.ShouldSuppressAlerts and self:ShouldSuppressAlerts("auto_leave") then return end
  if isNew or (self._leavePromptAuto and not self:IsLeavePromptVisible()) then self:ConfirmAndLeave(true) end
end

local function IsLFGWindowVisible()
  local isVisible = addon:SafeObjectMethod(addon:GetLFGRootFrame(), "IsVisible")
  if not isVisible then return false end
  local ok, visible = pcall(isVisible, addon:GetLFGRootFrame())
  return ok and addon:SafeBool(visible)
end

-- Fights, encounters and keys: put everything away that would be stale or in
-- the way. Requests made meanwhile only set the dirty flags below.
local function SuspendForBusy()
  SafeInit("markers_clear", "ClearFrameMarkers")
  SafeInit("banner_suspend", "SuspendBannerForCombat")
  if addon._leavePromptAuto then addon:HideLeavePrompt(true) end
end

-- One catch-up pass when it is really over. Combat end and the restriction
-- event arrive separately and are coalesced by ScheduleResume.
local function ResumeAfterBusy()
  if not addon.db or addon:IsBusyNow() or addon:IsDisabledNow() then return end
  -- Етап 1: відкладені сповіщення та дії, які чекають на гравця.
  SafeInit("banner_flush", "FlushDeferredBanner")
  SafeInit("kick_queue", "ProcessKickQueue")
  if addon._raidAssistQueued then
    addon._raidAssistQueued = false
    SafeInit("raid_assist", "ScheduleRaidAssist", 0, "resume")
  end
  if addon._socialPending then addon:RunDebounced("social_refresh", 0.1, addon.RefreshSocial) end
  -- Етап 2: склад — лише якщо він змінювався, інакше достатньо повернути мітки.
  if addon._groupDirty or addon._leavePromptAuto then
    addon:RequestGroupRefresh(0)
  else
    SafeInit("markers_restore", "ScheduleFrameMarkerUpdate", 0.05)
  end
  -- Етап 3: LFG — пропущені оновлення та заявки власного оголошення.
  local scan, results = addon._lfgDirtyApplicants, addon._lfgDirtyResults
  addon._lfgDirtyApplicants, addon._lfgDirtyResults = false, false
  local listing = addon.LFG_HasActiveListing and addon:LFG_HasActiveListing()
  if scan or results or listing then addon:RequestLFGRefresh(nil, true, results) end
  if addon.PugWindow and addon.PugWindow:IsShown() then SafeInit("pug_window", "RefreshPugWindow") end
end

local function ScheduleResume()
  addon:RunDebounced("resume_after_busy", 0.1, ResumeAfterBusy)
end

addon.EvaluateGroupState = EvaluateGroupState

function addon:RequestGroupRefresh(delay)
  if not self.db then return end
  delay = tonumber(delay) or tonumber(self.db.scan_debounce) or 0.05
  if delay > 0 and delay < 0.04 then delay = 0.04 end
  if self._groupRefreshPending and delay > 0.01 then return end

  local function run()
    addon._groupRefreshPending = false
    if not addon.db then return end
    if addon:IsBusyNow() and SafeInGroupOrRaid() then
      addon._groupDirty = true
      return
    end
    addon._groupDirty = false
    -- Етап 1: сповіщення; етап 2: список для дій; етап 3: мітки на фреймах.
    SafeInit("group_state", "EvaluateGroupState")
    SafeInit("group_offenders", "ScanGroupOffenders")
    if addon.ScheduleFrameMarkerUpdate then addon:ScheduleFrameMarkerUpdate(0.05) end
  end

  if delay <= 0.01 then
    -- An immediate refresh supersedes any older delayed refresh. Without
    -- cancelling it the same roster is scanned twice: once now and once when
    -- the stale debounce fires.
    if self.CancelDebounce then self:CancelDebounce("group_refresh") end
    self._groupRefreshPending = false
    run()
    return
  end

  self._groupRefreshPending = true
  if self.RunDebounced then
    return self:RunDebounced("group_refresh", delay, run)
  end
  if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
end

function addon:RequestLFGRefresh(delay, scanApplicants, refreshResults)
  if not self.db then return end
  if self.IsDisabledNow and self:IsDisabledNow() then
    if self.lfgButton then self.lfgButton:Hide() end
    if self.LFG_ClearVisibleHighlights then self:LFG_ClearVisibleHighlights() end
    return
  end

  delay = tonumber(delay) or tonumber(self.db.lfg_debounce) or 0.08
  if delay < 0.05 then delay = 0.05 end
  if self._lfgRefreshPending and delay > 0.01 then
    self._lfgRefreshApplicants = self._lfgRefreshApplicants or scanApplicants
    self._lfgRefreshResults = self._lfgRefreshResults or refreshResults
    return
  end

  self._lfgRefreshApplicants = scanApplicants
  self._lfgRefreshResults = refreshResults

  local function run()
    addon._lfgRefreshPending = false
    if addon.IsDisabledNow and addon:IsDisabledNow() then
      if addon.LFG_ClearVisibleHighlights then addon:LFG_ClearVisibleHighlights() end
      if addon.lfgButton then addon.lfgButton:Hide() end
      return
    end

    -- Take the request first: a failing step must not leave stale flags that
    -- turn every later light refresh into a full one.
    local scan, refresh = addon._lfgRefreshApplicants, addon._lfgRefreshResults
    addon._lfgRefreshApplicants, addon._lfgRefreshResults = false, false
    -- Nobody is looking at the group finder in the middle of a fight.
    if addon:IsBusyNow() and not IsLFGWindowVisible() then
      addon._lfgDirtyApplicants = addon._lfgDirtyApplicants or scan
      addon._lfgDirtyResults = addon._lfgDirtyResults or refresh
      return
    end
    local applicantUI = not addon.SupportsLFGApplicantUI or addon:SupportsLFGApplicantUI()

    -- Етап 1: приєднатися до вікон, які Blizzard завантажує на вимогу.
    if applicantUI then
      SafeInit("lfg_button", "LFG_CreateButton")
      SafeInit("lfg_viewer", "LFG_HookViewer")
    end
    SafeInit("lfg_search_panel", "LFG_HookSearchPanel")
    SafeInit("lfg_filter_frames", "LFGFilters_HookFrames")
    SafeInit("pgf", "InitPGFIntegration")
    SafeInit("lfg_enhancements", "LFG_InitEnhancements")
    SafeInit("realm_insights", "LFG_InitRealmInsights")
    if applicantUI then SafeInit("applicant_enhancements", "LFG_InitApplicantEnhancements") end

    -- Етап 2: заявки — оцінка правил, кнопка, підсвітка.
    if applicantUI then
      if scan then SafeInit("applicant_scan", "LFG_ScanApplicants") end
      SafeInit("lfg_button_update", "LFG_UpdateButton")
      SafeInit("applicant_highlight", "LFG_DebouncedHighlight", nil)
    end

    -- Етап 3: результати пошуку.
    if refresh then
      local needsPresentation = addon.LFGFilters_NeedsPresentation and addon:LFGFilters_NeedsPresentation()
      local forever = addon.IsForeverClient and addon:IsForeverClient()
      if needsPresentation or forever then SafeInit("lfg_results", "LFGFilters_RefreshCurrentResults") end
      SafeInit("search_highlight", "LFG_DebouncedHighlightResults", nil)
    end

    -- Етап 4: GG-колонка — після того, як рядки отримали актуальні дані.
    if applicantUI then SafeInit("applicant_chips", "LFG_RefreshApplicantChips") end
  end

  self._lfgRefreshPending = true
  if self.RunDebounced then
    return self:RunDebounced("lfg_refresh", delay, run)
  end
  if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
end


--------------------------------------------------

function addon:SyncSettingsState(reason)
  if not self.db then return end
  self._settingsSyncReason = reason or "settings"
  if self.RunDebounced then
    return self:RunDebounced("settings_sync", 0.08, function()
      addon:ApplySettingsState(addon._settingsSyncReason)
    end)
  end
  self:ApplySettingsState(reason)
end

function addon:ApplySettingsState(reason)
  if not self.db then return end
  if self.RebuildCaches then self:RebuildCaches() end
  if self.RebuildFriendCache then self:RebuildFriendCache(false) end
  if self.RebuildGuildCache then self:RebuildGuildCache(false) end

  self._lfgFlagCache = {}
  self._lfgFlagReasons = {}
  self._lfgSocialCache = {}
  self._lfgSocialReasons = {}
  self._lfgResultFlagCache = {}
  self._lfgResultFlagReasons = {}
  self._lfgResultSocialCache = {}
  self._lfgResultSocialReasons = {}

  if self.RequestGroupRefresh then self:RequestGroupRefresh() end
  if self.RequestLFGRefresh then self:RequestLFGRefresh(nil, true, true) end
  if self.ScheduleRaidAssist then self:ScheduleRaidAssist(0, reason or "settings") end
end

-- Friend and guild events come in bursts; one rebuild per burst, and the rest of
-- the addon reacts only if the list really changed.
local SOCIAL_EVENTS = {
  GUILD_ROSTER_UPDATE = "guild", GUILD_RANKS_UPDATE = "guild", PLAYER_GUILD_UPDATE = "guild",
  FRIENDLIST_UPDATE = "friends", BN_FRIEND_ACCOUNT_ONLINE = "friends", BN_FRIEND_ACCOUNT_OFFLINE = "friends",
  BN_FRIEND_INFO_CHANGED = "friends", BN_CONNECTED = "friends",
}
local socialDirty = {}

local function RefreshSocial()
  if addon:IsBusyNow() then addon._socialPending = true; return end
  addon._socialPending = false
  local changed = false
  for _, kind in ipairs({ "friends", "guild" }) do
    if socialDirty[kind] then
      socialDirty[kind] = nil
      changed = addon:RefreshSocialCache(kind) or changed
    end
  end
  if not changed then return end
  addon:LFG_ClearApplicantCaches()
  addon:LFG_ClearSearchCaches()
  addon:RequestGroupRefresh()
  addon:RequestLFGRefresh(nil, true, true)
  if addon.PugWindow and addon.PugWindow:IsShown() then addon:RefreshPugWindow() end
  if addon.ScheduleRaidAssist then addon:ScheduleRaidAssist(0.03, "social") end
end

addon.RefreshSocial = RefreshSocial

-- Identifies the current instance so that area changes inside it are ignored.
local lastInstanceKey
local function InstanceKey()
  local kind, id = "none", 0
  if type(IsInInstance) == "function" then
    local ok, _, instanceType = pcall(IsInInstance)
    kind = ok and addon:SafeText(instanceType) or "none"
  end
  if type(GetInstanceInfo) == "function" then
    local ok, _, _, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
    id = ok and addon:SafeNumber(instanceID, 0) or 0
  end
  return kind .. ":" .. id
end

local function OnEvent(self, event, arg1, ...)
  if event == "ADDON_LOADED" then
    if arg1 == addonName then
      addon:EnsureDB()
      SafeInit("client_capabilities", "RefreshClientCapabilities")
      SafeInit("lfg_filters", "LFGFilters_Init")
      if addon.EnterStartupQuiet then addon:EnterStartupQuiet(addon.db and addon.db.startup_silent_seconds or 3.0, "addon_loaded") end
      if not addon.configFrame then SafeInit("settings", "InitSettingsPages") end
      if Settings and addon.settingsRoot then addon.settingsCategory = addon.settingsRoot end
      SafeInit("kick_button", "CreateKickButton")
      wasInGroup = SafeInGroupOrRaid()
      SafeInit("group_refresh", "RequestGroupRefresh", 0)
      SafeInit("frame_markers", "ScheduleFrameMarkerUpdate", 0.05)
      SafeInit("lfg_refresh", "RequestLFGRefresh", nil, true, true)
      SafeInit("lfg_enhancements", "LFG_InitEnhancements")
      SafeInit("realm_insights", "LFG_InitRealmInsights")
      if not addon.SupportsLFGApplicantSettings or addon:SupportsLFGApplicantSettings() then
        SafeInit("applicant_enhancements", "LFG_InitApplicantEnhancements")
      end
      if not addon.SupportsRaidAssistActions or addon:SupportsRaidAssistActions() then
        SafeInit("raid_assist", "ScheduleRaidAssist", 0.05, "addon_loaded")
      end
    elseif arg1 == "Blizzard_GroupFinder" or arg1 == "Blizzard_LookingForGroupUI" or arg1 == "Blizzard_GroupFinder_VanillaStyle" then
      -- Mainline and Forever group finders are load-on-demand and use different
      -- frame implementations. Re-probe capabilities after Blizzard creates them.
      SafeInit("client_capabilities", "RefreshClientCapabilities")
      SafeInit("lfg_filters", "LFGFilters_Init")
      SafeInit("lfg_enhancements", "LFG_InitEnhancements")
      SafeInit("realm_insights", "LFG_InitRealmInsights")
      if not addon.SupportsLFGApplicantSettings or addon:SupportsLFGApplicantSettings() then
        SafeInit("applicant_enhancements", "LFG_InitApplicantEnhancements")
      end
      SafeInit("lfg_refresh", "RequestLFGRefresh", nil, true, true)
    elseif arg1 == "PremadeGroupsFilter" then
      if not addon.SupportsPGFIntegration or addon:SupportsPGFIntegration() then
        SafeInit("pgf", "InitPGFIntegration")
        SafeInit("lfg_refresh", "RequestLFGRefresh", nil, false, true)
      end
    end
    return
  end

  if not addon.db then addon:EnsureDB() end
  -- Restoring a native widget is cleanup, including when features are disabled.
  if event == "PLAYER_REGEN_ENABLED" and addon.ForeverBrowse_ApplyDeferredVisibility then
    addon:ForeverBrowse_ApplyDeferredVisibility()
  end

  -- Unit events are global (including target, nameplates and unrelated pets).
  -- Only roster units can change the group scan or its social verdicts.
  if event == "UNIT_NAME_UPDATE" or event == "UNIT_CONNECTION" or event == "PLAYER_GUILD_UPDATE" then
    local unit = addon.SafeText and addon:SafeText(arg1)
    if not unit or not (unit == "player" or unit:match("^party%d+$") or unit:match("^raid%d+$")) then return end
  end

  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    -- Areas also change while walking through one raid or dungeon. Restarting
    -- everything there made the banner and the markers vanish and come back.
    local key = InstanceKey()
    local sameInstance = key == lastInstanceKey
    lastInstanceKey = key
    if event == "ZONE_CHANGED_NEW_AREA" and sameInstance then return end
    if addon.EnterInstanceLockout then addon:EnterInstanceLockout(1.5) end
    if addon.EnterStartupQuiet then addon:EnterStartupQuiet(addon.db and addon.db.startup_silent_seconds or 3.0, event) end
    addon:RebuildCaches()
    wasInGroup = SafeInGroupOrRaid()
    -- Immediate UI refresh, plus a delayed pass after Blizzard finishes rebuilding frames.
    addon:RequestGroupRefresh()
    if addon.ScheduleFrameMarkerUpdate then addon:ScheduleFrameMarkerUpdate(0.05) end
    addon:RequestLFGRefresh(nil, true, true)
    if addon.ScheduleRaidAssist and (not addon.SupportsRaidAssistActions or addon:SupportsRaidAssistActions()) then
      addon:ScheduleRaidAssist(0.05, event)
    end
    local function delayedWorldRefresh()
      addon:RequestGroupRefresh(0)
      if addon.ScheduleFrameMarkerUpdate then addon:ScheduleFrameMarkerUpdate(0.05) end
      addon:RequestLFGRefresh(nil, false, true)
      if addon.ScheduleRaidAssist then addon:ScheduleRaidAssist(0, "delayed_world") end
    end
    if C_Timer and C_Timer.After then C_Timer.After(1.75, delayedWorldRefresh) else delayedWorldRefresh() end
    return
  end

  -- In battlegrounds and arenas the addon is off: clean up once on entry, not
  -- again for every roster, guild and friend event of the match.
  if addon.IsDisabledNow and addon:IsDisabledNow() then
    if not pausedClean then CleanupRuntimeState() end
    pausedClean = true
    return
  end
  pausedClean = false

  if event == "GROUP_ROSTER_UPDATE" or event == "GROUP_JOINED" or event == "RAID_ROSTER_UPDATE" or event == "PARTY_LEADER_CHANGED" then
    local inGroup = SafeInGroupOrRaid()
    if wasInGroup and not inGroup then
      CleanupRuntimeState()
      addon._alertedNames = {}
      addon._needsRecheck = false
      -- A queue from the previous group must not act on the next one.
      addon._kickQueue = nil
      addon._kickQueueNeedsClick = false
      addon._raidAssistGranted, addon._raidAssistAttempts, addon._raidAssistLastPromoted = nil, nil, nil
      addon._raidAssistQueued = false
    end
    wasInGroup = inGroup
    -- LFG verdicts depend on listings and friends, not on our own roster.
    addon:RequestGroupRefresh()
    addon:RequestLFGRefresh(nil, true, false)
    if addon.PugWindow and addon.PugWindow:IsShown() and addon.RefreshPugWindow then addon:RefreshPugWindow() end
    if addon.ScheduleRaidAssist then addon:ScheduleRaidAssist(0.03, event) end

  elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
    if addon.LFGFilters_ApplyDeferredPanel then addon:LFGFilters_ApplyDeferredPanel() end
    if addon.ForeverBrowse_SyncGeometry then addon:ForeverBrowse_SyncGeometry() end

  elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
    -- IsAddOnRestrictionActive always reports false while this event is being
    -- dispatched, so re-evaluate on the next frame. Deferred work re-checks the
    -- restriction itself and simply stays queued while one is still active.
    local function afterRestrictionChange()
      if addon:IsBusyNow() then SuspendForBusy() else ScheduleResume() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.1, afterRestrictionChange) else afterRestrictionChange() end

  elseif event == "PLAYER_REGEN_DISABLED" then
    SuspendForBusy()

  elseif event == "PLAYER_REGEN_ENABLED" then
    -- Also fires when the player dies during an encounter that still runs;
    -- ResumeAfterBusy checks that itself.
    ScheduleResume()

  elseif event == "LFG_LIST_APPLICANT_LIST_UPDATED"
      or event == "LFG_LIST_APPLICANT_UPDATED"
      or event == "LFG_LIST_ACTIVE_ENTRY_UPDATE"
      or event == "LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS"
      or event == "LFG_LIST_ENTRY_EXPIRED_TIMEOUT" then
    if addon.LFG_ClearApplicantCaches then addon:LFG_ClearApplicantCaches() else addon._lfgFlagCache = {}; addon._lfgFlagReasons = {} end
    if event == "LFG_LIST_APPLICANT_UPDATED" and addon.LFG_RefreshApplicantsAfterDone then
      addon:LFG_RefreshApplicantsAfterDone(arg1)
    end
    local entryChanged = event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" or event == "LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS" or event == "LFG_LIST_ENTRY_EXPIRED_TIMEOUT"
    if entryChanged and addon.LFG_API_ClearCaches then addon:LFG_API_ClearCaches("activity") end
    addon:RequestLFGRefresh(nil, true, entryChanged)

  elseif event == "LFG_LIST_APPLICATION_STATUS_UPDATED" then
    -- This is the player's outgoing application, keyed by searchResultID;
    -- it is not an applicantID in the leader's ApplicationViewer.
    if addon.LFG_ForgetSearchResult then addon:LFG_ForgetSearchResult(arg1) end
    addon:RequestLFGRefresh(nil, false, true)

  elseif event == "LFG_LIST_AVAILABILITY_UPDATE" or (event == "CVAR_UPDATE" and arg1 == "disableSuggestedLevelActivityFilter") then
    if addon.IsForeverClient and addon:IsForeverClient() and addon.LFGFilters_ScheduleForeverPresentation then
      addon:LFGFilters_ScheduleForeverPresentation(_G.LFGBrowseFrame)
    end

  elseif event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" or event == "LFG_LIST_SEARCH_FAILED" then
    if addon.LFG_ClearSearchCaches then
      addon:LFG_ClearSearchCaches()
    else
      addon._lfgResultFlagCache, addon._lfgResultFlagReasons = {}, {}
      if addon.LFG_API_ClearCaches then addon:LFG_API_ClearCaches("search") end
    end
    -- Queue our own view independently; no native Lua refresh hook is used.
    -- The next-frame callback runs after
    -- Blizzard handles this event, without invoking its renderer ourselves.
    if addon.IsForeverClient and addon:IsForeverClient() and addon.LFGFilters_ScheduleForeverPresentation then
      addon:LFGFilters_ScheduleForeverPresentation(_G.LFGBrowseFrame)
    end
    addon:RequestLFGRefresh(nil, false, false)

  elseif event == "REPORT_PLAYER_RESULT" then
    local posting = Enum and Enum.ReportType and Enum.ReportType.GroupFinderPosting
    if posting ~= nil and addon:SafeBool(arg1, false) and addon:SafeNumber((...)) == posting
        and addon.IsForeverClient and addon:IsForeverClient() then
      if addon.LFG_ClearSearchCaches then addon:LFG_ClearSearchCaches() end
      if addon.LFGFilters_ScheduleForeverPresentation then addon:LFGFilters_ScheduleForeverPresentation(_G.LFGBrowseFrame) end
    end

  elseif event == "LFG_LIST_SEARCH_RESULT_UPDATED" then
    -- Invalidate only the affected result. Repaint its addon row, or rebuild
    -- our visual provider when membership, category or social priority changed.
    -- Retail keeps the broader
    -- refresh path because its search panel lifecycle differs.
    if addon.IsForeverClient and addon:IsForeverClient() then
      local needsPresentation = addon.LFGFilters_NeedsPresentation and addon:LFGFilters_NeedsPresentation()
      local presentationHandled = false
      if needsPresentation and addon.LFGFilters_HandleForeverResultUpdated then
        -- The targeted presentation handler owns this result's SafeAPI
        -- invalidation so it can compare the previous and current row state.
        presentationHandled = addon:LFGFilters_HandleForeverResultUpdated(arg1) == true
      elseif addon.LFG_ForgetSearchResult then
        addon:LFG_ForgetSearchResult(arg1)
      elseif addon.LFG_ClearSearchCaches then
        addon:LFG_ClearSearchCaches()
      end
      if not presentationHandled and addon.LFG_HighlightSearchResult then addon:LFG_HighlightSearchResult(arg1) end
      if addon.LFG_RefreshCurrentSearchTooltip then addon:LFG_RefreshCurrentSearchTooltip(arg1) end
    else
      -- This event arrives dozens of times per second on a busy list. Only the
      -- changed result is re-read; frames and filters need no work here.
      addon:LFG_ForgetSearchResult(arg1)
      if addon.LFG_DebouncedHighlightResults then addon:LFG_DebouncedHighlightResults(nil) end
    end

  -- 12.1: the player's own listing was censored, or they just revealed it.
  elseif event == "LFG_LIST_CENSORED_ACTIVE_ENTRY_UPDATE"
      or event == "LFG_LIST_REVEALED_CENSORED_ACTIVE_ENTRY" then
    if addon.LFG_API_ClearCaches then addon:LFG_API_ClearCaches("activity") end
    if addon.LFG_ClearApplicantCaches then addon:LFG_ClearApplicantCaches() end
    if event == "LFG_LIST_CENSORED_ACTIVE_ENTRY_UPDATE" and addon:SafeBool(arg1) then
      if addon.NotifyCensoredActiveEntry then addon:NotifyCensoredActiveEntry() end
    elseif addon.ClearCensoredEntryNotice then
      addon:ClearCensoredEntryNotice()
    end
    addon:RequestLFGRefresh(nil, true, true)

  elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_CONNECTION" then
    -- A member's name loaded or their connection changed. Friends, guild and LFG
    -- data have nothing to do with it, so their caches stay.
    addon:RequestGroupRefresh()
    if addon.PugWindow and addon.PugWindow:IsShown() then addon:RefreshPugWindow() end
    if addon.ScheduleRaidAssist then addon:ScheduleRaidAssist(0.03, event) end

  elseif SOCIAL_EVENTS[event] then
    socialDirty[SOCIAL_EVENTS[event]] = true
    addon:RunDebounced("social_refresh", 0.5, RefreshSocial)
  end
end

eventFrame:SetScript("OnEvent", OnEvent)
