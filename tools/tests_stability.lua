-- Regressions found in the 4.9.21 audit. Each block fails on 4.9.20.
local addon = dofile("run.lua")
local pass, fail = 0, 0
local function check(n, ok, d)
  if ok then pass=pass+1; print_orig("  ✓ "..n) else fail=fail+1; print_orig("  ✗ "..n..(d ~= nil and " -> "..tostring(d) or "")) end
end
local now, timers, output = 100, {}, {}
GetTime = function() return now end
print = function(...) output[#output+1] = table.concat({ tostring((...)), tostring((select(2, ...))) }, " ") end
-- Modules captured C_Timer at load, so replace the members, not the table.
C_Timer.After = function(d, fn) timers[#timers+1] = { at = now + d, fn = fn } end
C_Timer.NewTicker = function(d, fn)
  local t = {}
  function t:Cancel() self.dead = true end
  local function tick() if t.dead then return end; fn(t); if not t.dead then C_Timer.After(d, tick) end end
  C_Timer.After(d, tick)
  return t
end
local function advance(seconds)
  local stop = now + seconds
  while now < stop do
    now = now + 0.05
    local queue = timers; timers = {}
    for _, t in ipairs(queue) do if t.at <= now then t.fn() else timers[#timers+1] = t end end
  end
end

print_orig("\n--- Профіль ---")
GroupGuardLFGDB = { scan_debounce = "broken", lfg_debounce = "0.2", show_banner = "yes", lfg_filter_player_classes = 5, flag_rules = 12 }
local ok, err = pcall(addon.EnsureDB, addon)
check("пошкоджений профіль не зупиняє запуск", ok, err)
check("непридатне число замінено типовим", addon.db.scan_debounce == 0.05, addon.db.scan_debounce)
check("число, записане рядком, збережено", addon.db.lfg_debounce == 0.2, addon.db.lfg_debounce)
check("типи інших полів відновлено", addon.db.show_banner == true and type(addon.db.lfg_filter_player_classes) == "table" and addon.db.flag_rules == "12")
GroupGuardLFGDB = { flag_rules = "Boost, wts, MyGuild, gold only, sell, Player", language_detect_enabled = true, language_detect_keywords = true, language_detect_scripts = false, language_detect_rules = "x" }
addon:EnsureDB()
check("рекламні правила вилучено, власні імена збережено", addon.db.flag_rules == "MyGuild, Player", addon.db.flag_rules)
check("мовні фрази вилучено з профілю", addon.db.language_detect_rules == nil and addon.db.language_detect_keywords == nil and addon.db.language_detect_enabled == false)
addon.db.flag_rules = "Boost"
addon:EnsureDB()
check("правило, додане пізніше свідомо, лишається", addon.db.flag_rules == "Boost", addon.db.flag_rules)
GroupGuardLFGDB = nil
addon:EnsureDB()
check("новий профіль без готових правил", addon.db.flag_rules == "")

print_orig("\n--- Локалізація ---")
local cyrillic
for key, text in pairs(addon.L10N.enUS) do if text:find("[\208-\209][\128-\191]") then cyrillic = key end end
check("англійська таблиця не містить кирилиці", cyrillic == nil, cyrillic)
local missing
for key in pairs(addon.L10N.enUS) do if addon.L10N.ukUA[key] == nil then missing = key end end
check("український переклад повний", missing == nil, missing)

print_orig("\n--- Секретні значення ---")
local secret = setmetatable({}, { __eq = function() error("secret compared") end })
issecretvalue = function(v) return rawequal(v, secret) end
check("секретний текст не потрапляє до правил", addon:GetFlagReason(secret) == false)
issecretvalue = nil
canaccessvalue = function(v) if rawequal(v, secret) then error("not allowed") end return true end
canaccesstable = function(v) return not rawequal(v, secret) end
check("помилка самої перевірки означає відмову", addon:SafeCanRead(secret) == false and addon:SafeCanAccessTable(secret) == false)
check("недоступне поле не псує сусідні", addon:SafeTableField({ a = secret, b = 2 }, "a") == nil and addon:SafeTableField({ a = secret, b = 2 }, "b") == 2)
issecrettable = function(v) return v.hidden end
check("таблиця із секретним вмістом не читається", addon:SafeTableField({ hidden = true, a = 1 }, "a") == nil)
canaccessvalue, canaccesstable, issecrettable = nil, nil, nil

print_orig("\n--- Особа гравця ---")
GetNormalizedRealmName = function() return nil end -- not ready yet at login
GetRealmName = function() return "Azjol-Nerub" end
check("свій реалм з дефісом розпізнано до готовності API", addon:GetIdentityKey("Bob-AzjolNerub") == "bob", addon:GetIdentityKey("Bob-AzjolNerub"))
check("чужий реалм лишається окремою особою", addon:GetIdentityKey("Bob-Other") == "bob-other")

local roster, me = {}, 1
local inRaid, inGroup = true, true
IsInRaid = function() return inRaid end
IsInGroup = function() return inGroup end
addon.GetGroupMemberCount = function() return #roster end -- Bootstrap captured the API at load
local function member(unit)
  if unit == "player" then return roster[me] end
  local prefix, i = unit:match("^(%a+)(%d+)$")
  i = tonumber(i)
  if prefix == "party" then i = i + 1 end
  return roster[i]
end
UnitFullName = function(unit) local m = member(unit); if m and m ~= "?" then return m[1], m[2] end end
UnitName = UnitFullName
UnitExists = function(unit) return member(unit) ~= nil end
UnitIsUnit = function(a, b) return member(a) ~= nil and member(a) == member(b) end
UnitIsGroupLeader = function(unit) return unit == "player" end
local kicked = {}
C_PartyInfo = { UninviteUnit = function(name) kicked[#kicked+1] = name end }
local function wasKicked() local s = table.concat(kicked, ","); kicked = {}; return s end
addon._instanceLockoutUntil = 0
addon.db.social_ignore_guild, addon.db.social_ignore_friends = false, false
addon.db.flag_rules = "bob, carry"
addon:RebuildCaches()

print_orig("\n--- Видалення з групи ---")
roster = { { "Me" }, { "Bob", "RealmB" } }
addon:KickNamesSequential({ { unit = "raid2", name = "Bob", fullName = "Bob-RealmA" } })
check("гравця з іншого реалму з тим самим ім'ям не видаляють", wasKicked() == "")
addon:KickNamesSequential({ { unit = "raid1", name = "Bob", fullName = "Bob-RealmB" } })
check("зсунутий unit-токен не заважає знайти ціль", wasKicked() == "Bob-RealmB")
C_PartyInfo.UninviteUnit = function(name) kicked[#kicked+1] = name; error("blocked") end
addon:KickNamesSequential({ { unit = "raid2", name = "Bob", fullName = "Bob-RealmB" } })
check("після помилки немає повтору за коротким ім'ям", wasKicked() == "Bob-RealmB")
C_PartyInfo.UninviteUnit = function(name) kicked[#kicked+1] = name end
local combat = true
UnitAffectingCombat = function() return combat end
for _ = 1, 3 do addon:KickNamesSequential({ { unit = "raid2", name = "Bob", fullName = "Bob-RealmB" } }) end
check("повторні кліки в бою не дублюють чергу", #addon._kickQueue == 1, #addon._kickQueue)
combat = false
addon._kickQueue = nil

print_orig("\n--- Сканування складу ---")
roster = { { "Carryman" }, { "Alice" } }
addon:ScanGroupOffenders()
check("власне ім'я не позначається", next(addon._groupOffenders) == nil and not addon:CheckGroup())
roster = { { "Me" }, "?" }
addon._startupQuietUntil, addon._actionSequenceUntil = 0, 0
addon:RequestGroupRefresh(0)
check("невідоме ім'я запускає повторну перевірку", addon._needsRecheck == true and addon._needsRecheckTimer ~= nil)
roster[2] = { "Bob", "RealmB" }
advance(0.6)
check("повторна перевірка знаходить гравця, коли ім'я надійшло", addon._groupOffenders["Bob-RealmB"] == true)
check("і показує сповіщення", addon._alertedNames["Bob"] == true and addon._alertActive == true)
addon:ScanGroupOffenders()
check("гравець з іншого реалму не сповіщається повторно", addon._alertedNames["Bob"] == true)

print_orig("\n--- Мітки на фреймах ---")
local stub = dofile("mock.lua").stubFrame
local created = {}
local function plain()
  local f = stub()
  f.GetFrameLevel = function() return 1 end
  f.CreateAnimationGroup = function() return setmetatable({}, { __index = function() return function() return setmetatable({}, { __index = function() return function() end end }) end end }) end
  return f
end
CreateFrame = function(_, _, parent) local f = plain(); created[parent or f] = f; return f end
local function unitFrame(unit) local f = plain(); rawset(f, "unit", unit); rawset(f, "CanBeAccessedInContext", false); return f end
CompactRaidGroup1Member1 = unitFrame("raid2")
CompactRaidGroup1Member2 = unitFrame("raid3")
PartyFrame = { MemberFrame1 = unitFrame("raid2") }
roster = { { "Me" }, { "Bob", "RealmB" }, { "Bob", "RealmC" } }
addon.db.flag_rules = "guildx"
addon._groupOffenders = { ["Bob-RealmB"] = true }
addon._groupOffenderKeys = { bob = true, ["bob-realmb"] = true }
addon:UpdateFrameMarkers()
local function shown(f) return created[f] ~= nil and created[f]:IsShown() end
check("рейд за групами отримує мітку", shown(CompactRaidGroup1Member1))
check("звичайний портрет групи отримує мітку", shown(PartyFrame.MemberFrame1))
check("тезка з іншого реалму мітки не отримує", not shown(CompactRaidGroup1Member2))
check("фрейми без збігу не змінюються", created[CompactRaidGroup1Member2] == nil and rawget(CompactRaidGroup1Member2, "GroupGuardLFGMarker") == nil)

print_orig("\n--- Заявки LFG ---")
addon.db.flag_rules = "bad"
addon:RebuildCaches()
advance(3) -- let delayed kick summaries finish
inRaid, inGroup = false, false
local apps = {
  [1] = { "Badone", "applied" }, [2] = { "Good", "applied" },
  [3] = { "Badinvited", "invited" }, [4] = { "Badgone", "cancelled" }, [5] = { "Badtwo", "applied" },
}
C_LFGList.GetActiveEntryInfo = function() return { activityIDs = { 1 } } end
C_LFGList.GetApplicants = function() return { 1, 2, 3, 4, 5 } end
C_LFGList.GetApplicantInfo = function(id) return { applicantID = id, applicationStatus = apps[id][2], numMembers = 1 } end
C_LFGList.GetApplicantMemberInfo = function(id) return apps[id][1], "MAGE", "Mage", 80, 600 end
local declines, refuse = {}, false
C_LFGList.DeclineApplicant = function(id) declines[#declines+1] = id; if refuse then error("blocked") end; apps[id][2] = "declined" end
local rows = { { applicantID = 1, GetParent = function() end }, { applicantID = 2, GetParent = function() end } }
LFGListFrame = { ApplicationViewer = { ScrollBox = { GetFrames = function() return rows end } } }
addon.LFG_UpdateButton = function() end
addon:LFG_API_ClearCaches(); addon:LFG_ScanApplicants()
local function flagged() local t = {}; for id in pairs(addon._lfgFlagged) do t[#t+1] = id end; table.sort(t); return table.concat(t, ",") end
check("лічильник охоплює лише заявки, які ще можна відхилити", flagged() == "1,5", flagged())
addon:LFG_HighlightRows()
check("позначені заявки поза екраном не губляться", flagged() == "1,5", flagged())
-- A row without any ID must not become applicant 0.
rows[3] = { GetParent = function() end }
addon:LFG_HighlightRows()
check("рядок без ID не стає заявкою 0", addon._lfgFlagCache[0] == nil and addon._lfgAPICache.applicantInfo.expires[0] == nil)

addon.db.lfg_auto_decline = true
refuse, output = true, {}
addon:LFG_ScanApplicants()
advance(30)
check("відмова клієнта не зациклює авто-відхилення", #declines == 6, table.concat(declines, ","))
check("і не засмічує чат", #output <= 3, table.concat(output, " | "))
refuse, declines = false, {}
addon:LFG_DeclineFlagged("manual")
check("ручна кнопка після цього все ще працює", #declines == 2, #declines)

print_orig("\n--- Дані пошуку ---")
C_LFGList.GetSearchResultInfo = function() return { numMembers = 2, leaderName = "Lead", activityIDs = {} } end
C_LFGList.GetSearchResultMemberCounts = function() return { TANK = 1, HEALER = 0, DAMAGER = 1, MAGE = 1, WARRIOR = 1 } end
C_LFGList.GetSearchResultPlayerInfo = function(_, i) return { classFilename = i == 1 and "MAGE" or "WARRIOR", assignedRole = "TANK" } end
CLASS_SORT_ORDER = { "MAGE", "WARRIOR" }
addon:LFG_API_ClearCaches()
local insight = addon:LFG_BuildSearchInsight(5)
check("клас одного учасника рахується один раз", insight.classCounts.MAGE == 1 and insight.classCounts.WARRIOR == 1, insight.classCounts.MAGE)

local calls = 0
C_LFGList.GetSearchResultInfo = function(id) calls = calls + 1; return { numMembers = 20, leaderName = "Lead" .. id, activityIDs = {} } end
C_LFGList.GetSearchResultPlayerInfo = function() calls = calls + 1; return { classFilename = "MAGE" } end
LFGListFrame.SearchPanel = { IsVisible = function() return true end, ScrollBox = { GetFrames = function() return { { resultID = 11 }, { resultID = 12 } } end } }
addon:LFG_ClearSearchCaches()
addon:LFG_DebouncedHighlightResults(); advance(1)
local first = calls
for _ = 1, 10 do addon:LFG_DebouncedHighlightResults(); advance(0.5) end
check("список із прихованими іменами читає учасників один раз", first >= 40 and calls - first <= 20, first .. "/" .. calls)
local cleared = 0
local clearAll = addon.LFG_ClearSearchCaches
addon.LFG_ClearSearchCaches = function(...) cleared = cleared + 1; return clearAll(...) end
addon._lfgResultFlagCache[12] = false
addon:LFG_ForgetSearchResult(11)
check("оновлення одного результату не чіпає решту", cleared == 0 and addon._lfgResultFlagCache[11] == nil and addon._lfgResultFlagCache[12] == false)
addon.LFG_ClearSearchCaches = clearAll

print_orig("\n--- Помічник рейду ---")
inRaid, inGroup = true, true
roster = { { "Me" }, { "Helper" } }
addon.db.raid_assist_manual_names, addon.db.raid_assist_guild_officers = "Helper", false
local promotions = 0
C_PartyInfo.PromoteToAssistant = function() promotions = promotions + 1 end
addon.SupportsRaidAssistActions = function() return true end
for _ = 1, 5 do addon:ApplyRaidAssistNow("roster") end
check("серія подій ростеру надсилає один запит", promotions == 1, promotions)
now = now + 11
addon:ApplyRaidAssistNow("roster")
check("непідтверджений запит повторюється після паузи", promotions == 2, promotions)
addon.db.raid_assist_officer_rank_max = 0
addon._guildCache, addon._guildCacheBuiltAt = {}, now
addon._guildRankIndexCache = { girl = 5, lead = 5 }
addon._guildRankNameCache = { girl = "World Girls", lead = "RL" }
check("ключове слово RL не збігається всередині слів", not addon:IsGuildOfficerName("Girl") and addon:IsGuildOfficerName("Lead"))

print_orig("\n--- Оновлення LFG ---")
local reached = false
addon.LFG_HookSearchPanel = function() error("broken step") end
-- The mock frame answers every key, so Lua 5.4 ipairs would never end in the filter panel.
addon.LFGFilters_HookFrames = function() end
addon.LFG_ScanApplicants = function() reached = true end
addon._lfgRefreshPending = false
addon:RequestLFGRefresh(nil, true, true)
advance(0.2)
check("збій одного кроку не зупиняє решту", reached)
check("збій видно в діагностиці", addon._initFailures and addon._initFailures.lfg_search_panel ~= nil)

print_orig(string.format("\n=== %d пройдено, %d провалено ===", pass, fail))
os.exit(fail==0 and 0 or 1)
