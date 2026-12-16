-- Raid tools: assistant auto-promotion.
local addon = dofile("run.lua")
addon:EnsureDB()
local pass, fail = 0, 0
local function check(n, ok, d)
  if ok then pass=pass+1; print_orig("  ✓ "..n) else fail=fail+1; print_orig("  ✗ "..n..(d and " -> "..tostring(d) or "")) end
end

print_orig("\n--- Автопромоут асистента ---")
GetNormalizedRealmName = function() return "TestRealm" end
local roster = {
  { "Leader", nil },
  { "Officer", "OtherRealm" },   -- guild officer from a connected realm
  { "Member", nil },              -- local guild member, low rank
  { "Bob", "Stranger" },          -- not in the guild; a local officer is also called Bob
}
local guild = {
  { "Officer-OtherRealm", "Officer", 1 },
  { "Member-TestRealm", "Member", 5 },
  { "Bob-TestRealm", "Officer", 1 },
}
GetNumGuildMembers = function() return #guild end
GetGuildRosterInfo = function(i) local g = guild[i]; return g[1], g[2], g[3] end
UnitFullName = function(unit)
  if unit == "player" then return "Leader", "TestRealm" end
  local i = tonumber(unit:match("^raid(%d+)$"))
  local r = i and roster[i]
  if r then return r[1], r[2] end
end
UnitName = UnitFullName
UnitExists = function(unit) return unit == "player" or (tonumber((unit:match("^raid(%d+)$"))) or 99) <= #roster end
UnitIsUnit = function(a, b) return a == b or (a == "raid1" and b == "player") end
IsInRaid = function() return true end
IsInGroup = function() return true end
addon.GetGroupMemberCount = function() return #roster end
UnitIsGroupLeader = function(unit) return unit == "player" or unit == "raid1" end
UnitIsGroupAssistant = function() return false end
local promoted = {}
C_PartyInfo = { PromoteToAssistant = function(name) promoted[#promoted + 1] = name end }
addon.Safe.IsInGuild = function() return true end
addon.Safe.RequestGuildRoster = function() return true end
addon.SupportsRaidAssistActions = function() return true end

addon.db.raid_assist_enabled = true
addon.db.raid_assist_guild_officers = true
addon.db.raid_assist_officer_rank_max = 2
addon.db.raid_assist_selected_ranks = ""
addon.db.raid_assist_notify = false
addon:InvalidateSocialCaches()
local count = addon:ApplyRaidAssistNow("test")
local got = table.concat(promoted, ",")
check("офіцер гільдії з підключеного реалму отримує асистента", got:find("Officer-OtherRealm", 1, true) ~= nil, got)
check("рядовий учасник гільдії не отримує асистента", got:find("Member", 1, true) == nil, got)
check("однофамілець офіцера з чужого реалму не отримує асистента", got:find("Bob", 1, true) == nil, got)
check("промоутовано рівно одного", count == 1, count)

print_orig("\n--- Друзі з інших реалмів у скані групи ---")
-- raid2 "Officer-OtherRealm" is now a friend whose name matches a flag rule.
C_FriendList = {
  GetNumFriends = function() return 1 end,
  GetFriendInfoByIndex = function() return { name = "Officer-OtherRealm" } end,
}
addon.db.flag_rules = "officer"
addon.db.scan_group_names = true
addon.db.show_in_raid = true
addon.db.social_ignore_friends = true
addon.db.social_ignore_guild = false
addon.IsDisabledNow = function() return false end
guild = {}
roster = { { "Leader", nil }, { "Officer", "OtherRealm" } }
addon:RebuildCaches()
addon:InvalidateSocialCaches()
local detected, who = addon:CheckGroup()
check("друг з іншого реалму не спрацьовує, коли друзів ігнорують", not detected, who)
addon.db.social_ignore_friends = false
detected = addon:CheckGroup()
check("без ігнорування друзів правило спрацьовує", detected == true)

print_orig(string.format("\n=== %d пройдено, %d провалено ===", pass, fail))
os.exit(fail==0 and 0 or 1)
