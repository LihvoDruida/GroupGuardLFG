-- Dumps the widgets created by UI/Settings.lua as JSON for settings_preview.js.
-- usage (from tools/): lua5.1 settings_preview.lua enUS|ukUA > out.json
local lang = arg[1] or "enUS"
local real_print = print
print = function() end
local stubFrame = dofile("mock.lua").stubFrame
local addon
do
  local chunk = io.open("run.lua"):read("*a"):gsub('print_orig%("✓.-\n', "\n")
  addon = assert(loadstring(chunk))()
end
-- Retail capabilities, so that every page is complete.
GetBuildInfo = function() return "12.1.7", "1", "", 120107 end
WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, 1
C_LFGList = setmetatable({}, { __index = function() return function() end end })
C_PartyInfo = { UninviteUnit = function() end, PromoteToAssistant = function() end }
GroupGuardLFGDB = nil
addon:EnsureDB()
addon.db.ui_language = lang
addon._trTable = nil
addon:RefreshClientCapabilities()
for line in io.lines("../GroupGuardLFG.toc") do
  addon.version = line:match("^## Version: (%S+)") or addon.version
  addon.codename = line:match("^## X%-Codename: (.-)%s*$") or addon.codename
end

local nodes, pages, byFrame = {}, {}, {}
local function new(kind, parent, template, name)
  local f = stubFrame()
  local node = { id = #nodes + 1, kind = kind, parent = byFrame[parent] or 0, template = template or "", points = {} }
  nodes[#nodes + 1], byFrame[f] = node, node.id
  function f:GetName() return name end
  function f:SetPoint(p, a, b, c, d)
    if type(a) ~= "table" then a, b, c, d = parent, p, a, b end
    node.points[#node.points + 1] = { p = p, rel = byFrame[a] or 0, rp = b or p, x = tonumber(c) or 0, y = tonumber(d) or 0 }
  end
  function f:SetSize(w, h) node.w, node.h = w, h end
  function f:SetWidth(w) node.w = w end
  function f:SetHeight(h) node.h = h end
  function f:SetText(t) node.text = t end
  function f:SetNumber(t) node.text = tostring(t) end
  function f:GetText() return node.text or "" end
  function f:SetChecked(v) node.checked = v == true end
  function f:SetTextColor(r, g, b) node.color = { r, g, b } end
  function f:SetScrollChild(c) node.child = byFrame[c] end
  function f:CreateFontString(_, _, tpl) return (new("FontString", f, tpl)) end
  function f:CreateTexture() return stubFrame() end
  if name then _G[name] = f end
  return f
end
CreateFrame = function(kind, name, parent, template) return new(kind, parent, template, name) end
UIDropDownMenu_SetWidth = function(f, w) nodes[byFrame[f]].w = w + 50; nodes[byFrame[f]].h = 32 end
UIDropDownMenu_SetText = function(f, t) nodes[byFrame[f]].text = t end
UIDropDownMenu_Initialize = function() end
Settings = {
  RegisterCanvasLayoutCategory = function(f, title) pages[1] = { id = byFrame[f], title = title }; return {} end,
  RegisterAddOnCategory = function() end,
  RegisterCanvasLayoutSubcategory = function(_, f, title) pages[#pages + 1] = { id = byFrame[f], title = title }; return {} end,
}
addon:InitSettingsPages()

local function json(v)
  local t = type(v)
  if t == "table" then
    local out = {}
    if #v > 0 or next(v) == nil then
      for i = 1, #v do out[i] = json(v[i]) end
      return "[" .. table.concat(out, ",") .. "]"
    end
    for k, x in pairs(v) do out[#out + 1] = json(k) .. ":" .. json(x) end
    return "{" .. table.concat(out, ",") .. "}"
  elseif t == "string" then
    return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
  end
  return tostring(v)
end
io.write(json({ lang = lang, pages = pages, nodes = nodes }), "\n")
