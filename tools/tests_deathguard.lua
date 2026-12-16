-- DeathGuard: raid-only Release Spirit lock on the shared StaticPopup.
local addon = dofile("run.lua")
addon:EnsureDB()
local pass, fail = 0, 0
local function check(n, ok, d)
  if ok then pass=pass+1; print_orig("  ✓ "..n) else fail=fail+1; print_orig("  ✗ "..n..(d and " -> "..tostring(d) or "")) end
end

local scripts = {}
local popup = { which = "DEATH", shown = true }
function popup:IsShown() return self.shown end
function popup:HookScript(name, fn) scripts[name] = fn end
function popup:CreateFontString()
  local l = {}
  for _, m in ipairs({ "SetText", "Show", "Hide", "ClearAllPoints", "SetPoint", "SetJustifyH", "SetTextColor" }) do l[m] = function() end end
  return l
end
local button = { enabled = true }
function button:IsEnabled() return self.enabled end
function button:Disable() self.enabled = false end
function button:Enable() self.enabled = true end
popup.button1 = button
_G.StaticPopup1 = popup
STATICPOPUP_NUMDIALOGS = 1
addon.db.raid_release_lock_seconds = 15
addon.Safe.IsInRaid = function() return true end

local DG = addon.DeathGuard
local function frames(n) for _ = 1, n do scripts.OnUpdate(popup, 1/60) end end
local function cost(n)
  local count = 0
  debug.sethook(function() count = count + 1 end, "", 1)
  frames(n)
  debug.sethook()
  return count / n
end

print_orig("\n--- DeathGuard ---")
DG:Apply(popup)
scripts.OnShow(popup)
frames(60)
check("у рейді кнопку Release вимкнено", button.enabled == false)
button.enabled = true
frames(15)
check("Blizzard увімкнув кнопку — блокування повертається", button.enabled == false)
frames(60 * 15)
check("після закінчення блокування кнопку відновлено", button.enabled == true)

popup.which = "PARTY_INVITE"
DG:CleanupAllPopups()
local perFrame = cost(600)
check("інший діалог у тому ж вікні не чіпає кнопку", button.enabled == true)
check("інший діалог майже нічого не коштує за кадр", perFrame < 30, perFrame)

popup.which = "DEATH"
addon.Safe.IsInRaid = function() return false end
scripts.OnShow(popup)
perFrame = cost(600)
check("смерть поза рейдом не блокує кнопку", button.enabled == true)
check("смерть поза рейдом майже нічого не коштує за кадр", perFrame < 30, perFrame)

addon.Safe.IsInRaid = function() return true end
DG:Refresh()
frames(30)
check("вступ у рейд мертвим вмикає блокування", button.enabled == false)
addon.Safe.IsInRaid = function() return false end
DG:Refresh()
check("вихід з рейду знімає блокування", button.enabled == true)

print_orig(string.format("\n=== %d пройдено, %d провалено ===", pass, fail))
os.exit(fail==0 and 0 or 1)
