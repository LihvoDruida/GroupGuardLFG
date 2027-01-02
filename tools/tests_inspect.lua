-- Item level collection: simulated server with a round trip and a rate limit.
local addon = dofile("run.lua")
addon:EnsureDB()
local pass, fail = 0, 0
local function check(n, ok, d)
  if ok then pass=pass+1; print_orig("  ✓ "..n) else fail=fail+1; print_orig("  ✗ "..n..(d ~= nil and " -> "..tostring(d) or "")) end
end
local now, timers = 100, {}
GetTime = function() return now end
C_Timer.After = function(d, fn) timers[#timers+1] = { now + d, fn } end
C_Timer.NewTimer = nil
local function advance(seconds)
  local stop = now + seconds
  while now < stop do
    now = now + 0.05
    local queue = timers; timers = {}
    for _, t in ipairs(queue) do if t[1] <= now then t[2]() else timers[#timers+1] = t end end
  end
end
local SIZE = 21
local function index(u) return u == "player" and 1 or tonumber(u:match("^raid(%d+)$")) end
local shift = 0
UnitFullName = function(u) local i = index(u); if i then i = i == 1 and 1 or i + shift; return "P" .. i, "Realm" .. i end end
UnitName = UnitFullName
UnitGUID = function(u) local n = UnitFullName(u); return n and "GUID-" .. n end
UnitExists = function(u) return (index(u) or 99) <= SIZE - shift end
UnitIsUnit = function(a, b) return index(a) == index(b) end
UnitIsConnected = function() return true end
IsInRaid = function() return true end
IsInGroup = IsInRaid
addon.GetGroupMemberCount = function() return SIZE - shift end
local farAway = {}
CanInspect = function(u) return not farAway[(UnitFullName(u))] end
local ready, answered, requests, dropped, limit = nil, {}, 0, 0, 0
local lastAccepted, inspected = -10, nil
C_PaperDollInfo = { GetInspectItemLevel = function(u) return inspected == UnitGUID(u) and 600 or 0 end }
NotifyInspect = function(u)
  requests = requests + 1
  if now - lastAccepted < limit then dropped = dropped + 1; return end
  lastAccepted = now
  local guid = UnitGUID(u)
  C_Timer.After(0.2, function() inspected = guid; ready(nil, "INSPECT_READY", guid) end)
end
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function(_, _, fn) ready = fn end } end
local shown = true
addon.PugWindow = { IsShown = function() return shown end }
local function missing()
  local n = 0
  for _, pug in ipairs(addon:ScanRaidPugs()) do if not pug.itemLevel then n = n + 1 end end
  return n
end
addon.RefreshPugWindow = function() missing() end
addon.db.social_ignore_guild = false

print_orig("\n--- Збір рівня предметів ---")
-- Half of the raid applied through our listing.
for i = 2, 11 do addon:RememberApplicantItemLevel("P" .. i .. "-Realm" .. i, 590) end
check("гравці із заявок мають рівень одразу, без огляду", missing() == 10 and requests == 0, missing())
local started = now
while missing() > 0 and now - started < 120 do advance(0.25) end
check("решта 10 зібрана менш ніж за 9 с", now - started < 9, now - started)
print_orig(string.format("    10 оглядів: %.1f с (раніше щонайменше 16)", now - started))
check("кожного оглянуто один раз", requests == 10, requests)

print_orig("\n--- Обмеження сервера ---")
now = now + 1000; limit, requests, dropped, lastAccepted = 1.4, 0, 0, now - 10
inspected = nil
started = now
while missing() > 0 and now - started < 300 do advance(0.25) end
check("утрачені запити повторюються, доки всі не зібрані", missing() == 0, missing())
check("черга пристосовується, а не засипає сервер", dropped < 20 and requests <= 42, dropped .. "/" .. requests)

print_orig("\n--- Без зайвих дій ---")
now = now + 1000; limit, requests, inspected = 0, 0, nil
farAway = { P5 = true }
missing(); advance(0.3)
shown = false; local before = requests
advance(20)
check("закрите вікно зупиняє огляди", requests - before <= 1, requests - before)
shown = true; inspected = nil
InCombatLockdown = function() return true end
before = requests; missing(); advance(5)
check("у бою оглядів немає", requests == before)
InCombatLockdown = function() return false end
shift = 1 -- raid2 left, every token moved by one
missing(); advance(25)
check("після зсуву токенів рівень належить правильному гравцю", addon:GetPugItemLevel("raid9", "P10-Realm10") == 600)
check("недосяжний гравець не блокує інших і зберігає останнє значення", missing() == 0, missing())

print_orig("\n--- Друзі та гільдія ---")
local friends = { "Ann" }
C_FriendList = { GetNumFriends = function() return #friends end, GetFriendInfoByIndex = function(i) return { name = friends[i] } end }
addon:RefreshSocialCache("friends")
check("зміна статусу друга не вважається зміною списку", addon:RefreshSocialCache("friends") == false)
friends[2] = "Eve"
check("новий друг вважається", addon:RefreshSocialCache("friends") == true)

print_orig(string.format("\n=== %d пройдено, %d провалено ===", pass, fail))
os.exit(fail==0 and 0 or 1)
