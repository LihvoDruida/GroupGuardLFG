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
-- Current clients expose the button only through GetButton1().
local button = { enabled = true }
function button:GetFrameLevel() return 5 end
function popup:GetButton1() return button end
CreateFrame = function() -- the shade
  local f = { shown = true }
  for _, m in ipairs({ "EnableMouse", "ClearAllPoints", "SetFrameLevel" }) do f[m] = function() end end
  function f:SetAllPoints(target) self.target = target end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:CreateTexture() return { SetAllPoints = function() end, SetColorTexture = function() end } end
  return f
end
_G.StaticPopup1 = popup
STATICPOPUP_NUMDIALOGS = 1
addon.db.raid_release_lock_seconds = 15
addon.Safe.IsInRaid = function() return true end

local DG = addon.DeathGuard
-- Blizzard's DEATH OnUpdate re-enables the button on every frame before hooks run.
local openFrames = 0
local function frames(n)
  for _ = 1, n do
    button.enabled = true
    scripts.OnUpdate(popup, 1/60)
    if button.enabled and not DG:IsReleaseBlocked(popup) then openFrames = openFrames + 1 end
  end
end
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
frames(60 * 14)
check("у рейді Release закрита в кожному кадрі, хоча Blizzard її вмикає", DG:IsReleaseBlocked(popup) and openFrames == 0, openFrames)
check("стан самої кнопки Blizzard не змінюється", button.enabled == true)
frames(60 * 2)
check("після закінчення блокування кнопка доступна", not DG:IsReleaseBlocked(popup))

scripts.OnShow(popup)
frames(60)
check("смерть знову вмикає блокування", DG:IsReleaseBlocked(popup))
popup.which = "PARTY_INVITE"
scripts.OnShow(popup)
check("інший діалог у тому ж вікні не закритий", not DG:IsReleaseBlocked(popup))
local perFrame = cost(600)
check("інший діалог майже нічого не коштує за кадр", perFrame < 60, perFrame)

popup.which = "DEATH"
addon.Safe.IsInRaid = function() return false end
scripts.OnShow(popup)
check("смерть поза рейдом не блокує кнопку", not DG:IsReleaseBlocked(popup))

addon.Safe.IsInRaid = function() return true end
DG:Refresh()
check("вступ у рейд мертвим вмикає блокування", DG:IsReleaseBlocked(popup))
addon.Safe.IsInRaid = function() return false end
DG:Refresh()
check("вихід з рейду знімає блокування", not DG:IsReleaseBlocked(popup))

addon.Safe.IsInRaid = function() return true end
addon.db.raid_release_lock_seconds = 0
DG:Refresh()
check("0 секунд вимикає блокування", not DG:IsReleaseBlocked(popup))
addon.db.raid_release_lock_seconds = 15
popup.GetButton1, popup.button1 = nil, button
DG:Refresh()
check("старі клієнти з полем button1 теж підтримуються", DG:IsReleaseBlocked(popup))

print_orig(string.format("\n=== %d пройдено, %d провалено ===", pass, fail))
os.exit(fail==0 and 0 or 1)
