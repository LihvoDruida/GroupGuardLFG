-- Raids and dungeons: nothing acts or repeats behind the player's back.
local addon = dofile("run.lua")
addon:EnsureDB()
local pass, fail = 0, 0
local function check(n, ok, d)
  if ok then pass=pass+1; print_orig("  ✓ "..n) else fail=fail+1; print_orig("  ✗ "..n..(d ~= nil and " -> "..tostring(d) or "")) end
end
local now, timers, chat = 100, {}, {}
GetTime = function() return now end
print = function(_, text) chat[#chat+1] = tostring(text) end
C_Timer.After = function(d, fn) timers[#timers+1] = { now + d, fn } end
C_Timer.NewTimer = function(d, fn) local t = {}; function t:Cancel() self.dead = true end; C_Timer.After(d, function() if not t.dead then fn() end end); return t end
C_Timer.NewTicker = function(d, fn)
  local t = {}; function t:Cancel() self.dead = true end
  local function tick() if t.dead then return end fn(t); if not t.dead then C_Timer.After(d, tick) end end
  C_Timer.After(d, tick); return t
end
local function advance(seconds)
  local stop = now + seconds
  while now < stop do
    now = now + 0.05
    local queue = timers; timers = {}
    for _, t in ipairs(queue) do if t[1] <= now then t[2]() else timers[#timers+1] = t end end
  end
end

-- World state -------------------------------------------------------------
local lockdown, restriction, instance = false, nil, { "none", 0 }
InCombatLockdown = function() return lockdown end
UnitAffectingCombat = function() return lockdown end
Enum = { AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4 } }
C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return t == restriction end }
IsInInstance = function() return instance[1] ~= "none", instance[1] end
GetInstanceInfo = function() return "x", instance[1], 1, "", 20, 0, false, instance[2] end
UNKNOWNOBJECT = "Unknown"
local roster = { { "Me" }, { "Alice" } }
IsInRaid = function() return #roster > 1 end
IsInGroup = IsInRaid
addon.GetGroupMemberCount = function() return #roster end
local function member(u) if u == "player" then return roster[1] end return roster[tonumber(u:match("^raid(%d+)$"))] end
UnitFullName = function(u) local m = member(u); if m then return m[1], m[2] end end
UnitName = UnitFullName
UnitExists = function(u) return member(u) ~= nil end
UnitIsUnit = function(a, b) return member(a) ~= nil and member(a) == member(b) end
UnitIsGroupLeader = function(u) return member(u) == roster[1] end
UnitIsGroupAssistant = function(u) local m = member(u); return m ~= nil and m.assist == true end
local popup, shows, left = nil, 0, 0
StaticPopup_Show = function(which) popup = which; shows = shows + 1 end
StaticPopup_Hide = function() popup = nil end
StaticPopup_Visible = function() return popup end
local promoted = {}
C_PartyInfo = { LeaveParty = function() left = left + 1 end, UninviteUnit = function() end,
  PromoteToAssistant = function(name) promoted[#promoted+1] = name end }
addon.SupportsRaidAssistActions = function() return true end

-- Real event handler ------------------------------------------------------
local frames, stub = {}, dofile("mock.lua").stubFrame
local savedCreate = CreateFrame
CreateFrame = function() local f = stub(); f.SetScript = function(self, k, fn) self[k] = fn end; frames[#frames+1] = f; return f end
assert(loadfile("../Modules/EventBus.lua"))("GroupGuardLFG", addon)
local bus = frames[#frames]
CreateFrame = savedCreate
local function event(name, arg) bus.OnEvent(bus, name, arg) end
addon.Banner = stub(); addon.Banner:Hide(); addon.Flash = nil
local banners = 0
addon.Banner.Show = function(self) self._shown = true; banners = banners + 1 end
addon.Banner.IsShown = function(self) return self._shown end
addon.UpdateBannerGroupButtons = function() end
addon.LayoutBannerActionButtons = function() end
local db = addon.db
db.flag_rules, db.auto_leave, db.confirm_leave = "bad", true, true
db.social_ignore_guild, db.social_ignore_friends = false, false
addon:RebuildCaches()
event("PLAYER_ENTERING_WORLD"); advance(6)

print_orig("\n--- Бій з босом ---")
lockdown, restriction = true, 1
event("PLAYER_REGEN_DISABLED")
roster[3] = { "Badguy", "Realm" }
event("GROUP_ROSTER_UPDATE"); advance(1)
check("під час бою немає ні банера, ні питання про вихід", banners == 0 and shows == 0)
lockdown = false -- the player died, the encounter goes on
event("PLAYER_REGEN_ENABLED"); advance(1)
check("смерть посеред бою з босом нічого не запускає", banners == 0 and shows == 0 and addon._groupDirty == true)
restriction = nil
event("ADDON_RESTRICTION_STATE_CHANGED"); advance(1)
check("після бою сповіщення приходить один раз", banners == 1 and shows == 1, banners .. "/" .. shows)

print_orig("\n--- Автоматичний вихід ---")
for _ = 1, 5 do event("GROUP_ROSTER_UPDATE"); advance(0.3) end
check("відкрите питання не повторюється на кожну подію", shows == 1, shows)
StaticPopupDialogs.GROUP_GUARD_LFG_LEAVE.OnCancel(); popup = nil
instance = { "raid", 2000 }
event("PLAYER_ENTERING_WORLD"); advance(8)
check("відмова діє й після завантаження підземелля", shows == 1 and left == 0, shows)
local b = banners
event("ZONE_CHANGED_NEW_AREA"); advance(6)
check("перехід між зонами рейду нічого не перезапускає", banners == b and addon._groupOffenders["Badguy-Realm"] == true)
db.confirm_leave = false
roster[4] = { "Badtwo" }
event("GROUP_ROSTER_UPDATE"); advance(1)
check("другий порушник не ховається за першим", banners == b + 1, banners - b)
check("в інстансі аддон ніколи не виходить без питання", left == 0 and shows == 2, left .. "/" .. shows)
lockdown = true; event("PLAYER_REGEN_DISABLED")
check("питання ховається на час бою", popup == nil)
lockdown = false; event("PLAYER_REGEN_ENABLED"); advance(1)
check("і повертається після нього, якщо причина лишилася", popup ~= nil and shows == 3, shows)
roster[4], roster[3] = nil, nil
event("GROUP_ROSTER_UPDATE"); advance(1)
check("питання зникає, коли порушники вийшли", popup == nil and left == 0)

print_orig("\n--- Склад, що завантажується ---")
db.auto_leave = false
roster[3] = { "Badguy", "Realm" }
event("GROUP_ROSTER_UPDATE"); advance(1)
b = banners
roster[3] = { "Unknown" }
event("GROUP_ROSTER_UPDATE"); advance(0.2)
check("гравець «Unknown» не вважається людиною", addon.Safe.UnitFullName("raid3") == nil)
check("позначка тримається, поки ім'я вантажиться", addon._groupOffenders["Badguy-Realm"] == true)
roster[3] = { "Badguy", "Realm" }
event("UNIT_NAME_UPDATE", "raid3"); advance(1)
check("і не дає повторного сповіщення", banners == b, banners - b)

print_orig("\n--- Черга видалення ---")
lockdown = true
addon:KickNamesSequential({ { unit = "raid3", name = "Badguy", fullName = "Badguy-Realm" } })
chat = {}
local function pull() lockdown = true; event("PLAYER_REGEN_DISABLED"); lockdown = false; event("PLAYER_REGEN_ENABLED"); advance(6) end
for _ = 1, 4 do pull() end
check("нагадування про чергу одне, а не після кожного пулу", #chat == 1, #chat)
roster[3] = nil
pull()
check("гравець, який вийшов сам, зникає з черги", addon._kickQueue == nil)

print_orig("\n--- Помічник рейду ---")
db.raid_assist_manual_names, db.raid_assist_guild_officers = "Alice", false
promoted = {}
event("GROUP_ROSTER_UPDATE"); advance(1)
check("помічника видано", #promoted == 1, #promoted)
roster[2].assist = true; event("GROUP_ROSTER_UPDATE"); advance(1)
roster[2].assist = false; now = now + 60
event("GROUP_ROSTER_UPDATE"); advance(1)
check("зняте лідером право не повертається само", #promoted == 1, #promoted)
addon:ScheduleRaidAssist(0, "settings_button")
check("кнопка в налаштуваннях видає його знову", #promoted == 2, #promoted)

print_orig("\n--- Застарілі банери ---")
lockdown, b = true, banners
addon:ShowBanner("Removing", "", false, "ACTION", "")
lockdown = false; event("PLAYER_REGEN_ENABLED"); advance(1)
check("банер старої дії не з'являється після бою", banners == b)

print_orig(string.format("\n=== %d пройдено, %d провалено ===", pass, fail))
os.exit(fail==0 and 0 or 1)
