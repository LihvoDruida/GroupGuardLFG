local addonName, addon = ...


local SETTINGS_UK = {
  ["Saved"] = "Збережено",
  ["Apply"] = "Застосувати",

  ["GroupGuard LFG — Settings"] = "GroupGuard LFG — Налаштування",
  ["GroupGuard LFG — Settings (Fallback)"] = "GroupGuard LFG — Налаштування (Fallback)",
  ["Version: %s — %s"] = "Версія: %s — %s",

  ["Settings are grouped by how the addon works:\n• General — where the addon works and what to do on a match.\n• LFG applications — application actions, highlights and the GG column.\n• Raid Assist — automatic raid assistant assignment.\n• Rules — keywords, guild names and optional text checks.\n• Notifications — banner, sound, flash and frame markers.\n• Compatibility — other LFG addons and manual refresh."] =
    "Налаштування згруповані за логікою роботи аддона:\n• Основне — де працює аддон і що робити при збігу.\n• LFG-заявки — дії із заявками, підсвітка та GG-колонка.\n• Raid Assist — автоматична видача помічника рейду.\n• Правила — ключові слова, гільдії та додаткові текстові перевірки.\n• Сповіщення — банер, звук, спалах і мітки на фреймах.\n• Сумісність — інші LFG-аддони та ручне оновлення.",
  ["Settings are grouped by how the addon works:\n• General — where the addon works and what to do on a match.\n• LFG search — search highlights, filters, tooltips and social hints.\n• Raid Assist — automatic raid assistant assignment when supported.\n• Rules — keywords, guild names and optional text checks.\n• Notifications — banner, sound, flash and frame markers.\n• Compatibility — refresh and performance controls."] =
    "Налаштування згруповані за логікою роботи аддона:\n• Основне — де працює аддон і що робити при збігу.\n• LFG-пошук — підсвітка, фільтри, tooltip та соціальні підказки.\n• Raid Assist — автоматична видача помічника рейду, якщо підтримується.\n• Правила — ключові слова, гільдії та додаткові текстові перевірки.\n• Сповіщення — банер, звук, спалах і мітки на фреймах.\n• Сумісність — керування оновленням і продуктивністю.",

  ["Interface language:"] = "Мова інтерфейсу:",
  ["Default is Game client language. Change takes effect immediately for addon messages; reopen settings to refresh all labels."] =
    "За замовчуванням використовується мова клієнта гри. Після зміни мови UI автоматично перезавантажиться.",

  ["General"] = "Основне",
  ["1. General"] = "1. Основне",
  ["Base behavior: where to scan, when to stay silent, and what to do on a match."] =
    "Базова поведінка аддона: де сканувати, коли мовчати й що робити при збігу.",
  ["Scope"] = "Де працює",
  ["Scan party"] = "Сканувати party",
  ["Scan raid"] = "Сканувати raid",
  ["Disable in Battlegrounds / BG"] = "Вимкнути на Полях бою / BG",
  ["Disable in Arenas"] = "Вимкнути на Аренах",
  ["Actions on match"] = "Дії при збігу",
  ["Show “Remove from group” button in the banner"] = "Показувати кнопку «Прибрати з групи» у банері",
  ["Automatically leave the group after detection"] = "Автоматично виходити з групи після виявлення",
  ["Confirm leaving with a popup"] = "Підтверджувати вихід спливаючим вікном",
  ["The banner can show action buttons both for removing flagged players and for leaving the current party/raid. LFG applications are handled by the separate button on the Premade Groups page."] =
    "У банері можуть з'являтися кнопки як для видалення позначених гравців, так і для виходу з поточної групи/рейду. LFG-заявки обробляє окрема кнопка на сторінці Premade Groups.",
  ["The banner can show actions for removing flagged players and leaving the current party/raid. Applicant-only actions are hidden on clients without the Retail applicant interface."] =
    "У банері можуть бути дії для видалення позначених гравців і виходу з поточної групи/рейду. Дії лише для заявок приховані на клієнтах без Retail-інтерфейсу заявок.",
  ["Raid death safety"] = "Захист від випадкового виходу з тіла",
  ["Disable Release Spirit in raids for (sec):"] = "Блокувати «Release Spirit» у рейді на (сек):",
  ["The Release Spirit button stays visible, but GroupGuard temporarily disables it in raids. Default: 15 sec. Set 0 to disable this extra delay; Blizzard's own timer is never shortened."] =
    "Кнопка «Release Spirit» залишається видимою, але GroupGuard тимчасово робить її неактивною в рейді. За замовчуванням: 15 сек. Вкажи 0, щоб вимкнути цю додаткову затримку; власний таймер Blizzard ніколи не скорочується.",

  ["LFG applications"] = "LFG-заявки",
  ["2. LFG applications"] = "2. LFG-заявки",
  ["LFG search"] = "LFG-пошук",
  ["2. LFG search"] = "2. LFG-пошук",
  ["This client exposes LFG search tools but not the Retail applicant-management interface. Unsupported applicant settings are hidden automatically."] =
    "Цей клієнт надає LFG-пошук, але не Retail-інтерфейс керування заявками. Непідтримувані налаштування заявок автоматично приховані.",
  ["This page only controls LFG applications and LFG search. It does not remove players from party/raid."] =
    "Ця сторінка керує тільки LFG-заявками та LFG-пошуком. Вона не видаляє людей із party/raid.",
  ["Application decline"] = "Відхилення заявок",
  ["Automatically decline marked LFG applications when you have permission"] =
    "Автоматично відхиляти позначені LFG-заявки, якщо є права",
  ["Notify about auto-declines"] = "Сповіщати про авто-відхилення",
  ["Show the manual “Decline LFG applications” button"] =
    "Показувати ручну кнопку «Відхилити LFG-заявки»",
  ["Auto-decline works only for marked applications and only while you can manage the active listing. The manual button remains available for anything that needs review."] =
    "Авто-відхилення працює лише для позначених заявок і тільки коли ти можеш керувати активним оголошенням. Ручна кнопка залишається для випадків, які треба перевірити вручну.",
  ["Auto-decline limit per pass:"] = "Ліміт авто-відхилень за один прохід:",
  ["Pause between auto-declines (sec):"] = "Пауза між авто-відхиленнями (сек):",
  ["Manual LFG button text:"] = "Текст ручної LFG-кнопки:",
  ["Decline LFG applications (%d)"] = "Відхилити LFG-заявки (%d)",
  ["LFG highlighting"] = "Підсвітка LFG",
  ["Highlight marked applications in the list"] = "Підсвічувати позначені заявки у списку",
  ["Highlight marked LFG results"] = "Підсвічувати позначені результати LFG",
  ["Check LFG members against rules"] = "Перевіряти учасників LFG за правилами",
  ["Show GroupGuard tooltip in LFG"] = "Показувати GroupGuard tooltip у LFG",
  ["Show reason in tooltip"] = "Показувати причину в tooltip",
  ["Show extra group details in tooltip"] =
    "Показувати додаткові деталі групи в tooltip",
  ["Mute duplicate applicant ping while auto-decline is running"] =
    "Приглушувати зайвий звук нової заявки під час авто-відхилення",
  ["LFG tooltip details are optional. Hold Shift on a search result tooltip to show a class breakdown."] =
    "Деталі в LFG tooltip є опціональними. Утримуй Shift на tooltip результату пошуку, щоб побачити розбивку класів.",
  ["Show role-fit hints for your current spec"] = "Показувати підказки відповідності ролі для поточної спеціалізації",
  ["Show realm hints in LFG tooltips"] = "Показувати підказки реалму в LFG tooltip",
  ["Show compact realm badges on search rows"] = "Показувати компактні бейджі реалму на рядках пошуку",
  ["Hide realm badge when it is not useful"] = "Ховати бейдж реалму, якщо він не потрібний",

  ["Show whether your current role fits the searched group"] = "Показувати, чи твоя поточна роль підходить знайденій групі",
  ["Show realm hints in search tooltips"] = "Показувати підказки реалму в tooltip пошуку",
  ["Show compact realm badges on LFG search rows"] = "Показувати компактні бейджі реалму на LFG-рядках пошуку",
  ["Only show realm hints when they are useful"] = "Показувати підказки реалму тільки коли вони корисні",
  ["Show GroupGuard warnings in applicant tooltips"] = "Показувати попередження GroupGuard у tooltip заявок",
  ["Refresh applicant list after status changes"] = "Оновлювати список заявок після зміни статусу",
  ["Show current dungeon key / raid progress in the GG column"] = "Показувати поточний ключ / прогрес рейду в GG-колонці",
  ["These options add small hints to the LFG window. The GG column shows the current dungeon key or raid progress when available. GroupGuard keeps the normal iLvl and Rating columns unchanged."] =
    "Ці опції додають невеликі підказки у вікно LFG. GG-колонка показує поточний ключ або прогрес рейду, якщо ці дані доступні. GroupGuard не змінює стандартні колонки iLvl і Rating.",
  ["These options add hints directly to Forever LFG search results and tooltips. Applicant-only GG column controls are hidden because Forever has no Retail ApplicationViewer."] =
    "Ці опції додають підказки безпосередньо до результатів пошуку та tooltip у Forever LFG. Налаштування GG-колонки заявок приховані, бо у Forever немає Retail ApplicationViewer.",

  ["Forever uses nickname-only LFG identity. GroupGuard checks the visible leader and, when enabled, every available group member against the same rules and script detection. Realm controls are hidden because Forever does not expose reliable realm identity for these results."] =
    "У Forever гравців у LFG видно лише за ніком. GroupGuard перевіряє видимого лідера та, якщо ввімкнено, кожного доступного учасника за тими самими правилами й скриптами. Налаштування реалмів приховані, бо Forever не надає надійних даних про реалм у цих результатах.",

  ["Friends / guild in LFG"] = "Друзі / гільдія у LFG",
  ["Ignore friends even if they match filters"] = "Не реагувати на друзів, навіть якщо вони підпадають під фільтр",
  ["Ignore your guild members even if they match filters"] =
    "Не реагувати на учасників твоєї гільдії, навіть якщо вони підпадають під фільтр",
  ["Detect friends/guild in LFG and highlight them with different colors"] =
    "Виявляти друзів/гільдію у LFG і підсвічувати іншими кольорами",
  ["Highlight friends in LFG in blue"] = "Підсвічувати друзів у LFG синім",
  ["Highlight guild members in LFG in green"] = "Підсвічувати учасників гільдії у LFG зеленим",
  ["Friends/guild are not shown on party/raid frames. Social colors work only in LFG lists and tooltips."] =
    "Друзі/гільдія не показуються на party/raid фреймах. Соціальні кольори працюють тільки в LFG-списках і tooltip-ах.",

  ["Raid Assist"] = "Raid Assist",
  ["3. Raid Assist"] = "3. Raid Assist",
  ["Automatically grants raid assistant only when you are the raid leader. Works only in raid, not party."] =
    "Автоматично видає помічника рейду тільки коли ти рейд-лідер. Працює лише в raid, не в party.",
  ["Enable automatic raid assistant assignment"] = "Увімкнути авто-видачу помічника в рейді",
  ["Automatically grant assistant to selected ranks / officers"] = "Автоматично давати помічника вибраним рангам / офіцерам",
  ["Print who received assistant in chat"] = "Писати в чат, кому видано помічника",
  ["Raid frame manager buttons"] = "Кнопки під менеджером рейду",
  ["Show the “PUG List” button"] = "Показувати кнопку «Пуги»",
  ["Show the “Loot” button (loot history, same as /loot)"] = "Показувати кнопку «Здобич» (історія здобичі, як /loot)",
  ["Guild ranks that should automatically receive assistant:"] = "Ранги гільдії, яким автоматично видавати помічника:",
  ["Additional assistant names, comma-separated:"] = "Додаткові імена для помічника через кому:",
  ["Ranks are loaded from the guild roster. You can select multiple ranks. Names can be written without realm: Khayen, Forchun."] =
    "Ранги завантажуються з guild roster. Можна вибрати кілька рангів. Імена можна писати без realm: Khayen, Forchun.",
  ["Refresh assistants now"] = "Оновити помічників зараз",
  ["Refresh ranks"] = "Оновити ранги",
  ["Guild ranks are not loaded yet — open Guild/Roster or click Refresh ranks"] =
    "Ранги ще не завантажені — відкрий Guild/Roster або натисни «Оновити ранги»",

  ["Filter rules"] = "Правила фільтрів",
  ["4. Rules"] = "4. Правила",
  ["Neutral marking rules: keywords, names, guilds and optional text checks."] =
    "Нейтральні правила позначення: ключові слова, імена, гільдії та додаткові текстові перевірки.",
  ["What to scan"] = "Що перевіряти",
  ["Check player names in party/raid"] = "Перевіряти імена гравців у party/raid",
  ["Check guild names in party/raid"] = "Перевіряти назви гільдій у party/raid",
  ["Keywords / names / guilds, comma-separated:"] = "Ключові слова / імена / гільдії через кому:",
  ["Example: boost, wts, carry, gdkp, spam, guild-name, player-name"] =
    "Приклад: boost, wts, carry, gdkp, spam, назва-гільдії, ім'я-гравця",
  ["Language auto-detect"] = "Мовний автодетект",
  ["Enable language auto-detect"] = "Увімкнути мовний автодетект",
  ["Use language keyword phrases"] = "Використовувати мовні ключові фрази",
  ["Detect UTF-8 scripts"] = "Виявляти UTF-8 скрипти",
  ["Scripts for UTF-8 detection"] = "Скрипти для UTF-8 перевірки",
  ["Cyrillic"] = "Кирилиця",
  ["Greek"] = "Грецький",
  ["Arabic"] = "Арабський",
  ["Hebrew"] = "Іврит",
  ["CJK"] = "CJK",
  ["Kana"] = "Kana",
  ["Hangul"] = "Hangul",
  ["Script detection may produce false positives. Cyrillic includes Ukrainian, Russian, Bulgarian, Serbian, etc."] =
    "Скрипт-детект може давати хибні спрацювання. Кирилиця включає українську, російську, болгарську, сербську тощо.",
  ["Language phrases, comma-separated:"] = "Мовні фрази через кому:",

  ["Notifications and appearance"] = "Сповіщення та вигляд",
  ["5. Notifications"] = "5. Сповіщення",
  ["Banner, sound, screen flash and corner marker on party/raid frames."] =
    "Банер, звук, спалах екрана та кутова мітка на party/raid фреймах.",
  ["Banner and visuals"] = "Банер і візуал",
  ["Show compact notification"] = "Показувати компактне сповіщення",
  ["Screen flash"] = "Спалах екрана",
  ["Play sound"] = "Відтворювати звук",
  ["Show compact corner marker on party/raid frames"] = "Показувати компактну кутову мітку на party/raid фреймах",
  ["Marker is shown in the frame corner, hidden during combat, and appears only for real filter matches. Friends/guild are not highlighted on party/raid frames."] =
    "Мітка показується в куті фрейма, ховається в бою і з’являється тільки для реального збігу фільтра. Друзі/гільдія на party/raid фреймах не підсвічуються.",
  ["Banner duration (sec):"] = "Тривалість банера (сек):",
  ["Sound cooldown (sec):"] = "Cooldown звуку (сек):",
  ["Flash cooldown (sec):"] = "Cooldown спалаху (сек):",
  ["Sound"] = "Звук",
  ["Sound source:"] = "Джерело звуку:",
  ["System RAID_WARNING"] = "Системний RAID_WARNING",
  ["Custom file"] = "Власний файл",
  ["Custom sound path:"] = "Шлях до власного звуку:",
  ["Default bundled sound is Media\\warn.ogg. Put custom sound files into Interface\\AddOns\\GroupGuardLFG\\Media and use /reload."] =
    "Стандартний звук: Media\\warn.ogg. Власні звуки клади в Interface\\AddOns\\GroupGuardLFG\\Media і зроби /reload.",
  ["Detection test"] = "Тест виявлення",
  ["Auto-decline test"] = "Тест авто-відхилення",
  ["Auto-declined: 2"] = "Авто-відхилено: 2",
  ["Comment — test"] = "Коментар — test",
  ["Test banner."] = "Тестовий банер.",

  ["Compatibility"] = "Сумісність",
  ["6. Compatibility"] = "6. Сумісність",
  ["Compatibility with other LFG addons and manual refresh tools."] =
    "Сумісність з іншими LFG-аддонами та ручне оновлення.",
  ["Improve Premade Groups Filter compatibility"] = "Покращити сумісність з Premade Groups Filter",
  ["Client-safe refresh and performance controls. Unsupported addon integrations are hidden automatically."] = "Безпечні для клієнта налаштування оновлення та продуктивності. Непідтримувані інтеграції з іншими аддонами автоматично приховані.",
  ["Group refresh delay (sec):"] = "Затримка оновлення групи (сек):",
  ["LFG refresh delay (sec):"] = "Затримка оновлення LFG (сек):",
  ["Quiet startup after /reload (sec):"] = "Тихий запуск після /reload (сек):",
  ["Reduce repeated chat messages"] = "Зменшити повтори повідомлень у чаті",
  ["Refresh GroupGuard UI"] = "Оновити UI GroupGuard",
}

local function LS(text)
  if text == nil then return text end
  if addon and addon.GetUILanguage and addon:GetUILanguage() == "ukUA" then
    return SETTINGS_UK[text] or text
  end
  return text
end

local function LSF(text, ...)
  local translated = LS(text)
  if select("#", ...) > 0 then
    local ok, result = pcall(string.format, translated, ...)
    if ok then return result end
  end
  return translated
end

--------------------------------------------------
-- Утиліти
--------------------------------------------------

local function FS(parent, template, text)
  local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontNormal")
  fs:SetJustifyH("LEFT")
  if text then fs:SetText(LS(text)) end
  return fs
end

-- One reusable label per page: font strings can never be freed, and every
-- click used to create another one.
local savedHints = setmetatable({}, { __mode = "k" })

local function showSavedHint(parent, anchorTo)
  local state = savedHints[parent]
  if not state then
    state = { label = parent:CreateFontString(nil, "ARTWORK", "GameFontGreenSmall"), token = 0 }
    savedHints[parent] = state
  end
  local hint = state.label
  state.token = state.token + 1
  local token = state.token
  hint:SetText(LS("Saved"))
  hint:ClearAllPoints()
  hint:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 2, -4)
  hint:SetAlpha(1)
  hint:Show()
  if C_Timer and C_Timer.After then
    C_Timer.After(1.2, function() if state.token == token then hint:Hide() end end)
  end
end

local function AddCheck(parent, anchor, label, key, onToggle)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  if anchor then
    cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -12)
  else
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -4)
  end

  cb.text = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  cb.text:SetPoint("LEFT", cb, "RIGHT", 0, 1)
  cb.text:SetWidth(535)
  cb.text:SetJustifyH("LEFT")
  cb.text:SetText(LS(label))

  if not addon.db then addon:EnsureDB() end
  cb:SetChecked(addon.db[key] and true or false)

  cb:SetScript("OnClick", function(self)
    addon.db[key] = self:GetChecked() and true or false
    showSavedHint(parent, cb.text)
    if onToggle then
      onToggle()
    elseif addon.SyncSettingsState then
      addon:SyncSettingsState("checkbox:" .. tostring(key))
    end
  end)

  return cb
end

local function AddSlider(parent, anchor, label, minV, maxV, step, getFunc, setFunc, sliderName, width)
  local labelFS = FS(parent, "GameFontNormal", label)
  if anchor then
    labelFS:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
  else
    labelFS:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -4)
  end

  local name = sliderName or (parent:GetName() and (parent:GetName() .. "_Slider_" .. tostring(math.random(1000000)))) or ("GroupGuardLFG_Slider_" .. tostring(math.random(1000000)))
  local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
  slider:SetPoint("TOPLEFT", labelFS, "BOTTOMLEFT", 0, -8)
  slider:SetMinMaxValues(minV, maxV)
  slider:SetValueStep(step)
  slider:SetObeyStepOnDrag(true)
  slider:SetWidth(width or 300)

  local low  = _G[name .. "Low"]
  local high = _G[name .. "High"]
  local text = _G[name .. "Text"]
  if low  then low:SetText(tostring(minV)) end
  if high then high:SetText(tostring(maxV)) end
  if text then text:SetText("") end

  local syncing = false
  slider:SetScript("OnValueChanged", function(self, value)
    if syncing then return end
    setFunc(value)
    showSavedHint(parent, labelFS)
  end)

  -- первинна ініціалізація
  local ok, v = pcall(getFunc)
  if not ok then v = minV end
  syncing = true
  slider:SetValue(v or minV)
  syncing = false

  slider:HookScript("OnShow", function(self)
    local ok2, v2 = pcall(getFunc)
    if not ok2 then v2 = minV end
    syncing = true
    self:SetValue(v2 or minV)
    syncing = false
  end)

  return slider, labelFS
end

local function AddEdit(parent, anchor, labelText, getter, onApply, numeric)
  -- Row-based layout prevents labels/editboxes from overlapping when the returned
  -- first value is used as the anchor for the next option.
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(560, 66)
  if anchor then
    row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -14)
  else
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -4)
  end

  local label = FS(row, "GameFontNormal", labelText)
  label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  label:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  label:SetJustifyH("LEFT")

  local edit = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  edit:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -28)
  edit:SetSize(410, 22)
  edit:SetAutoFocus(false)
  if numeric then edit:SetNumeric(true) end

  local function init()
    if not addon.db then addon:EnsureDB() end
    local v = getter() or ""
    if numeric then
      edit:SetNumber(tonumber(v) or 0)
      edit:SetCursorPosition(0)
    else
      edit:SetText(tostring(v))
      edit:SetCursorPosition(0)
    end
  end

  init()

  local apply = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  apply:SetSize(104, 22)
  apply:SetPoint("LEFT", edit, "RIGHT", 10, 0)
  apply:SetText(LS("Apply"))
  apply:SetScript("OnClick", function()
    onApply(edit:GetText())
    edit:SetCursorPosition(0)
    edit:ClearFocus()
    showSavedHint(parent, apply)
    if addon.SyncSettingsState then addon:SyncSettingsState("edit:" .. tostring(labelText)) end
  end)

  row.label = label
  row.edit = edit
  row.apply = apply
  return row, edit, apply
end

local function CreateScrolledPage(name, width, height, titleText)
  local page = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  page:SetSize(width, height)
  page:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 16,
    insets = { left = 8, right = 8, top = 8, bottom = 8 }
  })

  local scroll = CreateFrame("ScrollFrame", name .. "Scroll", page, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", -32, 8)

  local child = CreateFrame("Frame", name .. "Child", scroll)
  child:SetWidth(width - 40)
  child:SetHeight(math.max(height - 16, 1550))
  scroll:SetScrollChild(child)
  -- Preserve the designed control widths while fitting a narrow Settings canvas.
  -- Scale the content, not the Blizzard Settings frame or its protected parents.
  local designWidth = width - 40
  local function fitContent()
    local available = addon:SafeNumber(scroll:GetWidth(), designWidth)
    if available > 0 and type(child.SetScale) == "function" then
      child:SetScale(math.min(1, available / designWidth))
    end
  end
  scroll:HookScript("OnSizeChanged", fitContent)
  page:HookScript("OnShow", fitContent)

  local title = FS(child, "GameFontNormalLarge", titleText)
  title:SetPoint("TOPLEFT", 16, -12)

  return page, child, title
end

local function SyncAll(reason)
  if addon and addon.SyncSettingsState then
    addon:SyncSettingsState(reason or "settings")
  else
    if addon and addon.RebuildCaches then addon:RebuildCaches() end
    if addon and addon.ScanGroupOffenders then addon:ScanGroupOffenders() end
    if addon and addon.LFG_ScanApplicants then addon:LFG_ScanApplicants() end
    if addon and addon.LFG_UpdateButton then addon:LFG_UpdateButton() end
    if addon and addon.LFG_RetryHighlightSearchResults then addon:LFG_RetryHighlightSearchResults() end
    if addon and addon.UpdateFrameMarkers then addon:UpdateFrameMarkers() end
  end
end

local function AddSection(parent, anchor, text)
  local fs = FS(parent, "GameFontNormal", text)
  if anchor then
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -22)
  else
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -14)
  end
  fs:SetTextColor(1.0, 0.82, 0.28)
  return fs
end

local function AddNote(parent, anchor, text, offsetX, offsetY)
  local fs = FS(parent, "GameFontDisableSmall", text)
  fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", offsetX or 0, offsetY or -8)
  fs:SetPoint("RIGHT", parent, "RIGHT", -24, 0)
  fs:SetJustifyH("LEFT")
  return fs
end

local function CreateMultiRankDropdown(parent, anchor, labelText)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(560, 76)
  row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -18)

  local label = FS(row, "GameFontNormal", labelText)
  label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  label:SetPoint("RIGHT", row, "RIGHT", -24, 0)
  label:SetJustifyH("LEFT")

  local dropdownName = "GroupGuardLFGRaidAssistRankDropdown"
  local dropdown = CreateFrame("Frame", dropdownName, row, "UIDropDownMenuTemplate")
  dropdown:SetPoint("TOPLEFT", row, "TOPLEFT", -16, -22)

  local function refreshText()
    if addon.GetRaidAssistSelectedRankText then
      UIDropDownMenu_SetText(dropdown, addon:GetRaidAssistSelectedRankText())
    else
      UIDropDownMenu_SetText(dropdown, addon and addon.Tr and addon:Tr("NONE_SELECTED") or "None selected")
    end
  end

  UIDropDownMenu_SetWidth(dropdown, 285)
  UIDropDownMenu_Initialize(dropdown, function(self, level)
    if not addon.db then addon:EnsureDB() end
    if addon.Safe and addon.Safe.RequestGuildRoster then addon.Safe.RequestGuildRoster() end
    if addon.RebuildGuildCache then addon:RebuildGuildCache(true) end

    local opts = addon.GetGuildRankOptions and addon:GetGuildRankOptions() or {}
    if #opts == 0 then
      local info = UIDropDownMenu_CreateInfo()
      info.text = LS("Guild ranks are not loaded yet — open Guild/Roster or click Refresh ranks")
      info.disabled = true
      UIDropDownMenu_AddButton(info, level)
      return
    end

    local set = addon.GetRaidAssistSelectedRankSet and addon:GetRaidAssistSelectedRankSet() or {}
    for _, opt in ipairs(opts) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = ("[%d] %s"):format(opt.index or 0, opt.name or "?")
      info.arg1 = opt.index
      info.keepShownOnClick = true
      info.isNotRadio = true
      info.checked = set[opt.index] and true or false
      info.func = function(_, rankIndex, _, checked)
        if addon.SetRaidAssistRankSelected then
          addon:SetRaidAssistRankSelected(rankIndex, checked and true or false)
        end
        addon._raidAssistRankSet = nil
        addon._raidAssistRankSetText = nil
        refreshText()
        SyncAll("raid_assist_rank_dropdown")
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)

  refreshText()

  local reload = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  reload:SetSize(128, 23)
  reload:SetPoint("LEFT", dropdown, "RIGHT", -8, 2)
  reload:SetText(LS("Refresh ranks"))
  reload:SetScript("OnClick", function()
    if addon.Safe and addon.Safe.RequestGuildRoster then addon.Safe.RequestGuildRoster() end
    if addon.RebuildGuildCache then addon:RebuildGuildCache(true) end
    refreshText()
    SyncAll("raid_assist_rank_refresh")
  end)

  row.dropdown = dropdown
  row.reloadButton = reload
  row.refreshText = refreshText
  return row, label, reload
end

local function CreateLanguageDropdown(parent, anchor)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(560, 90)
  row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -18)

  local label = FS(row, "GameFontNormal", LS("Interface language:"))
  label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)

  local dropdown = CreateFrame("Frame", "GroupGuardLFGLanguageDropdown", row, "UIDropDownMenuTemplate")
  dropdown:SetPoint("TOPLEFT", row, "TOPLEFT", -16, -22)
  UIDropDownMenu_SetWidth(dropdown, 260)

  local function LanguageText(value)
    if value == "enUS" then return addon:Tr("UI_LANG_EN") end
    if value == "ukUA" then return addon:Tr("UI_LANG_UK") end
    return addon:Tr("UI_LANG_AUTO")
  end

  local function refreshText()
    if not addon.db then addon:EnsureDB() end
    UIDropDownMenu_SetText(dropdown, LanguageText(addon.db.ui_language or "auto"))
  end

  UIDropDownMenu_Initialize(dropdown, function(self, level)
    local options = {
      { value = "auto", text = addon:Tr("UI_LANG_AUTO") },
      { value = "enUS", text = addon:Tr("UI_LANG_EN") },
      { value = "ukUA", text = addon:Tr("UI_LANG_UK") },
    }

    for _, opt in ipairs(options) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = opt.text
      info.arg1 = opt.value
      info.checked = (addon.db and addon.db.ui_language or "auto") == opt.value
      info.func = function(_, value)
        local selected = value or opt.value
        if addon.SetUILanguage then addon:SetUILanguage(selected) end
        refreshText()
        SyncAll("ui_language")

        -- Full WoW UI reload is required because Blizzard Settings category
        -- labels and already-created controls do not rebuild reliably in-place.
        if ReloadUI then
          if C_Timer and C_Timer.After then C_Timer.After(0.05, function() ReloadUI() end) else ReloadUI() end
        end
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)

  refreshText()

  local note = FS(row, "GameFontDisableSmall", LS("Default is Game client language. Change takes effect immediately for addon messages; reopen settings to refresh all labels."))
  note:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 16, -4)
  note:SetPoint("RIGHT", row, "RIGHT", -10, 0)
  note:SetJustifyH("LEFT")

  return row, dropdown
end

--------------------------------------------------
-- InitSettingsPages
--------------------------------------------------

function addon:InitSettingsPages()
  if not addon.db then addon:EnsureDB() end

  if not Settings or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then
    self.configFrame = self:CreateFallbackPanel()
    self.settingsRoot = nil
    return
  end

  --------------------------------------------------
  -- Root / Overview
  --------------------------------------------------
  local rootPanel = CreateFrame("Frame", "GroupGuardLFGConfigRoot", UIParent, "BackdropTemplate")
  rootPanel:SetSize(640, 480)

  local title = FS(rootPanel, "GameFontNormalLarge", LS("GroupGuard LFG — Settings"))
  title:SetPoint("TOPLEFT", 16, -12)

  local subtitle = FS(rootPanel, "GameFontHighlightSmall",
    LSF("Version: %s — %s", addon.version or "4.0.0", addon.codename or "Clean UI"))
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

  local rootForever = addon.IsForeverClient and addon:IsForeverClient()
  local overviewText
  if rootForever then
    overviewText = "Settings are grouped by how the addon works:\n" ..
      "• General — where the addon works and what to do on a match.\n" ..
      "• LFG search — search highlights, filters, tooltips and social hints.\n" ..
      "• Raid Assist — automatic raid assistant assignment when supported.\n" ..
      "• Rules — keywords, guild names and optional text checks.\n" ..
      "• Notifications — banner, sound, flash and frame markers.\n" ..
      "• Compatibility — refresh and performance controls."
  else
    overviewText = "Settings are grouped by how the addon works:\n" ..
      "• General — where the addon works and what to do on a match.\n" ..
      "• LFG applications — application actions, highlights and the GG column.\n" ..
      "• Raid Assist — automatic raid assistant assignment.\n" ..
      "• Rules — keywords, guild names and optional text checks.\n" ..
      "• Notifications — banner, sound, flash and frame markers.\n" ..
      "• Compatibility — other LFG addons and manual refresh."
  end
  local overview = FS(rootPanel, "GameFontHighlight", overviewText)
  overview:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -18)
  overview:SetPoint("RIGHT", rootPanel, "RIGHT", -24, 0)
  overview:SetJustifyH("LEFT")

  local rootCategory = Settings.RegisterCanvasLayoutCategory(rootPanel, "GroupGuard LFG")
  Settings.RegisterAddOnCategory(rootCategory)
  self.settingsRoot = rootCategory

  rootPanel:SetScript("OnHide", function()
    -- Top-screen text overlay removed in 2.3.0.
  end)

  local function RegisterPage(frameName, pageTitle, categoryTitle)
    local page, child, titleText = CreateScrolledPage(frameName, 640, 480, LS(pageTitle))
    local cat = Settings.RegisterCanvasLayoutSubcategory(rootCategory, page, LS(categoryTitle or pageTitle))
    return page, child, titleText, cat
  end

  local function AddActionButton(parent, anchor, text, width, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width or 190, 26)
    btn:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -14)
    btn:SetText(LS(text))
    btn:SetScript("OnClick", onClick)
    return btn
  end

  local function AddSoundDropdown(parent, anchor)
    local soundHeader = AddSection(parent, anchor, "Sound")

    local soundRow = CreateFrame("Frame", nil, parent)
    soundRow:SetSize(560, 64)
    soundRow:SetPoint("TOPLEFT", soundHeader, "BOTTOMLEFT", 0, -12)

    local soundLabel = FS(soundRow, "GameFontNormal", "Sound source:")
    soundLabel:SetPoint("TOPLEFT", soundRow, "TOPLEFT", 0, 0)

    local soundDropdown = CreateFrame("Frame", "GroupGuardLFGSoundDropDown", soundRow, "UIDropDownMenuTemplate")
    soundDropdown:SetPoint("TOPLEFT", soundRow, "TOPLEFT", -16, -24)
    UIDropDownMenu_SetWidth(soundDropdown, 275)

    local warnPath = "Interface\\AddOns\\GroupGuardLFG\\Media\\warn.ogg"

    local function basename(path)
      local p = (path or ""):gsub("\\", "/")
      return p:match("([^/]+)$") or path
    end

    local function RefreshSoundText()
      if not addon.db then addon:EnsureDB() end
      if addon.db.sound_kit == "RAID_WARNING" then
        UIDropDownMenu_SetText(soundDropdown, LS("System RAID_WARNING"))
      else
        local current = type(addon.db.sound_file) == "string" and addon.db.sound_file or ""
        if current:lower() == warnPath:lower() then
          UIDropDownMenu_SetText(soundDropdown, "WARN")
        elseif current ~= "" then
          UIDropDownMenu_SetText(soundDropdown, basename(current))
        else
          UIDropDownMenu_SetText(soundDropdown, "WARN")
        end
      end
    end

    local function SetSoundSource(mode, path)
      if mode == "RAID_WARNING" then
        addon.db.sound_kit = "RAID_WARNING"
      elseif mode == "WARN" then
        addon.db.sound_kit = "FILE"
        addon.db.sound_file = warnPath
      elseif mode == "FILE_CUSTOM" then
        addon.db.sound_kit = "FILE"
      end
      RefreshSoundText()
      showSavedHint(parent, soundDropdown)
      SyncAll("sound_source")
    end

    UIDropDownMenu_Initialize(soundDropdown, function(self, level)
      local info = UIDropDownMenu_CreateInfo()
      info.text = "WARN"
      info.func = function() SetSoundSource("WARN") end
      UIDropDownMenu_AddButton(info, level)

      info = UIDropDownMenu_CreateInfo()
      info.text = LS("System RAID_WARNING")
      info.func = function() SetSoundSource("RAID_WARNING") end
      UIDropDownMenu_AddButton(info, level)

      info = UIDropDownMenu_CreateInfo()
      info.text = LS("Custom file")
      info.func = function() SetSoundSource("FILE_CUSTOM") end
      UIDropDownMenu_AddButton(info, level)
    end)

    soundDropdown:HookScript("OnShow", RefreshSoundText)
    RefreshSoundText()

    local soundFileRow = AddEdit(
      parent, soundRow, "Custom sound path:",
      function() return addon.db.sound_file or warnPath end,
      function(txt)
        addon.db.sound_kit = "FILE"
        addon.db.sound_file = txt or warnPath
        RefreshSoundText()
        SyncAll("sound_file")
      end,
      false
    )

    -- Extra spacing below the edit row so the note does not overlap the input/button.
    local infoText = FS(parent, "GameFontDisableSmall",
      "Default bundled sound is Media\\warn.ogg. Put custom sound files into Interface\\AddOns\\GroupGuardLFG\\Media and use /reload.")
    infoText:SetPoint("TOPLEFT", soundFileRow, "BOTTOMLEFT", 0, -14)
    infoText:SetPoint("RIGHT", parent, "RIGHT", -24, 0)
    infoText:SetJustifyH("LEFT")
    return infoText
  end

  -- Resolve feature support once while constructing pages. These capabilities
  -- are API-based so load-on-demand Blizzard frames do not make valid settings disappear.
  local foreverClient = addon.IsForeverClient and addon:IsForeverClient()
  local supportsApplicants = addon.SupportsLFGApplicantSettings and addon:SupportsLFGApplicantSettings() or false
  if not addon.SupportsLFGApplicantSettings then supportsApplicants = not foreverClient end
  local supportsSearchMembers = addon.HasClientCapability and addon:HasClientCapability("lfgSearchMemberRules")
  local supportsRoleNeeds = addon.HasClientCapability and addon:HasClientCapability("lfgSearchRoleNeeds")
  local supportsSearchTooltips = addon.HasClientCapability and addon:HasClientCapability("lfgSearchTooltips")
  local supportsRealmInsights = addon.HasClientCapability and addon:HasClientCapability("lfgRealmInsights")
  local supportsPGF = addon.SupportsPGFIntegration and addon:SupportsPGFIntegration() or false
  if not addon.SupportsPGFIntegration then supportsPGF = not foreverClient end
  local supportsPartyUninvite = not addon.SupportsPartyUninvite or addon:SupportsPartyUninvite()
  local supportsRaidAssist = not addon.SupportsRaidAssistActions or addon:SupportsRaidAssistActions()
  local supportsFrameMarkers = not addon.HasClientCapability or addon:HasClientCapability("frameMarkers")

  --------------------------------------------------
  -- 1. General
  --------------------------------------------------
  local generalPage, generalChild, generalTitle = RegisterPage("GroupGuardLFGConfigGeneral", "General", "1. General")

  local generalNote = FS(generalChild, "GameFontHighlightSmall",
    "Base behavior: where to scan, when to stay silent, and what to do on a match.")
  generalNote:SetPoint("TOPLEFT", generalTitle, "BOTTOMLEFT", 0, -10)
  generalNote:SetPoint("RIGHT", generalChild, "RIGHT", -24, 0)
  generalNote:SetJustifyH("LEFT")

  local langRow = CreateLanguageDropdown(generalChild, generalNote)

  local secScope = AddSection(generalChild, langRow, "Scope")
  local g1 = AddCheck(generalChild, secScope, "Scan party", "show_in_party", function() SyncAll("show_in_party") end)
  local g2 = AddCheck(generalChild, g1, "Scan raid", "show_in_raid", function() SyncAll("show_in_raid") end)
  local g3 = AddCheck(generalChild, g2, "Disable in Battlegrounds / BG", "disable_in_bg", function() SyncAll("disable_in_bg") end)
  local g4 = AddCheck(generalChild, g3, "Disable in Arenas", "disable_in_arena", function() SyncAll("disable_in_arena") end)

  local secActions = AddSection(generalChild, g4, "Actions on match")
  local actionAnchor = secActions
  if supportsPartyUninvite then
    actionAnchor = AddCheck(generalChild, actionAnchor, "Show “Remove from group” button in the banner", "kick_button_enabled", function() SyncAll("kick_button_enabled") end)
  end
  local g6 = AddCheck(generalChild, actionAnchor, "Automatically leave the group after detection", "auto_leave", function() SyncAll("auto_leave") end)
  local g7 = AddCheck(generalChild, g6, "Confirm leaving with a popup", "confirm_leave", function() SyncAll("confirm_leave") end)

  local generalWarnText = supportsApplicants
    and "The banner can show action buttons both for removing flagged players and for leaving the current party/raid. LFG applications are handled by the separate button on the Premade Groups page."
    or "The banner can show actions for removing flagged players and leaving the current party/raid. Applicant-only actions are hidden on clients without the Retail applicant interface."
  local generalWarn = AddNote(generalChild, g7, generalWarnText)

  local deathSafety = AddSection(generalChild, generalWarn, "Raid death safety")
  local releaseLockRow = AddEdit(
    generalChild, deathSafety, "Disable Release Spirit in raids for (sec):",
    function() return addon.db.raid_release_lock_seconds or 15 end,
    function(txt)
      local v = tonumber(txt) or 15
      if v < 0 then v = 0 elseif v > 120 then v = 120 end
      addon.db.raid_release_lock_seconds = v
      if addon.DeathGuard and addon.DeathGuard.Refresh then addon.DeathGuard:Refresh() end
      SyncAll("raid_release_lock_seconds")
    end,
    true
  )
  local releaseLockNote = AddNote(generalChild, releaseLockRow,
    "The Release Spirit button stays visible, but GroupGuard temporarily disables it in raids. Default: 15 sec. Set 0 to disable this extra delay; Blizzard's own timer is never shortened.")

  local managerButtons = AddSection(generalChild, releaseLockNote, "Raid frame manager buttons")
  local refreshManagerButtons = function(key)
    if addon.RefreshRaidManagerPugButton then addon:RefreshRaidManagerPugButton() end
    SyncAll(key)
  end
  local pugButtonCheck = AddCheck(generalChild, managerButtons, "Show the “PUG List” button", "raid_manager_pug_button",
    function() refreshManagerButtons("raid_manager_pug_button") end)
  AddCheck(generalChild, pugButtonCheck, "Show the “Loot” button (loot history, same as /loot)", "raid_manager_loot_button",
    function() refreshManagerButtons("raid_manager_loot_button") end)

  --------------------------------------------------
  -- 2. LFG заявки
  --------------------------------------------------
  local lfgPageName = foreverClient and "LFG search" or "LFG applications"
  local lfgPageTitle = foreverClient and "2. LFG search" or "2. LFG applications"
  local lfgPage, lfgChild, lfgTitle = RegisterPage("GroupGuardLFGConfigLFG", lfgPageName, lfgPageTitle)

  local lfgNoteText = foreverClient
    and "This client exposes LFG search tools but not the Retail applicant-management interface. Unsupported applicant settings are hidden automatically."
    or "This page only controls LFG applications and LFG search. It does not remove players from party/raid."
  local lfgNote = FS(lfgChild, "GameFontHighlightSmall", lfgNoteText)
  lfgNote:SetPoint("TOPLEFT", lfgTitle, "BOTTOMLEFT", 0, -10)
  lfgNote:SetPoint("RIGHT", lfgChild, "RIGHT", -24, 0)
  lfgNote:SetJustifyH("LEFT")

  local lfgSectionAnchor = lfgNote

  -- Forever's VanillaStyle browser has no Mainline ApplicationViewer. Keep the
  -- search features, but do not present controls that cannot have an effect.
  if supportsApplicants then
    local secDecline = AddSection(lfgChild, lfgNote, "Application decline")
    local l1 = AddCheck(lfgChild, secDecline, "Automatically decline marked LFG applications when you have permission", "lfg_auto_decline", function() SyncAll("lfg_auto_decline") end)
    local l2 = AddCheck(lfgChild, l1, "Notify about auto-declines", "lfg_auto_decline_notify", function() SyncAll("lfg_auto_decline_notify") end)
    local l3 = AddCheck(lfgChild, l2, "Show the manual “Decline LFG applications” button", "lfg_show_button", function() SyncAll("lfg_show_button") end)
    local lfgAutoNote = AddNote(lfgChild, l3,
      "Auto-decline works only for marked applications and only while you can manage the active listing. The manual button remains available for anything that needs review.")

    local limitRow = AddEdit(
      lfgChild, lfgAutoNote, "Auto-decline limit per pass:",
      function() return addon.db.lfg_auto_decline_batch_limit or 5 end,
      function(txt)
        local v = tonumber(txt) or 5
        if v < 1 then v = 1 elseif v > 20 then v = 20 end
        addon.db.lfg_auto_decline_batch_limit = v
        SyncAll("lfg_auto_decline_batch_limit")
      end,
      true
    )

    local delayRow = AddEdit(
      lfgChild, limitRow, "Pause between auto-declines (sec):",
      function() return addon.db.lfg_auto_decline_delay or 0.12 end,
      function(txt)
        local v = tonumber(txt) or 0.12
        if v < 0.03 then v = 0.03 elseif v > 1.0 then v = 1.0 end
        addon.db.lfg_auto_decline_delay = v
        SyncAll("lfg_auto_decline_delay")
      end,
      false
    )

    lfgSectionAnchor = AddEdit(
      lfgChild, delayRow, "Manual LFG button text:",
      function() return addon.db.lfg_button_text or "Decline LFG applications (%d)" end,
      function(txt)
        if txt == "" then txt = "Decline LFG applications (%d)" end
        addon.db.lfg_button_text = txt
        SyncAll("lfg_button_text")
      end,
      false
    )
  end

  local secHighlight = AddSection(lfgChild, lfgSectionAnchor, "LFG highlighting")
  local highlightLabel = foreverClient and "Highlight marked LFG results" or "Highlight marked applications in the list"
  local lfgInsightAnchor = AddCheck(lfgChild, secHighlight, highlightLabel, "lfg_highlight", function() SyncAll("lfg_highlight") end)

  if supportsSearchMembers then
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Check LFG members against rules", "lfg_highlight_search_members", function() SyncAll("lfg_members") end)
  end
  if supportsSearchTooltips then
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show GroupGuard tooltip in LFG", "lfg_tooltips", function() SyncAll("lfg_tooltips") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show reason in tooltip", "lfg_tooltip_reasons", function() SyncAll("lfg_tooltip_reasons") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show extra group details in tooltip", "lfg_tooltip_details", function() SyncAll("lfg_tooltip_details") end)
  end
  if supportsRoleNeeds then
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show whether your current role fits the searched group", "lfg_role_fit_hints", function() SyncAll("lfg_role_fit_hints") end)
  end
  if supportsRealmInsights then
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show realm hints in search tooltips", "realm_insights", function() SyncAll("realm_insights") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show compact realm badges on LFG search rows", "realm_badges", function() SyncAll("realm_badges") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Only show realm hints when they are useful", "realm_same_locale_only", function() SyncAll("realm_same_locale_only") end)
  end
  if supportsApplicants then
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show GroupGuard warnings in applicant tooltips", "applicant_summary_tooltips", function() SyncAll("applicant_summary_tooltips") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Show current dungeon key / raid progress in the GG column", "applicant_context_progress", function() SyncAll("applicant_context_progress") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Refresh applicant list after status changes", "applicant_auto_refresh_done", function() SyncAll("applicant_auto_refresh_done") end)
    lfgInsightAnchor = AddCheck(lfgChild, lfgInsightAnchor, "Mute duplicate applicant ping while auto-decline is running", "lfg_mute_applicant_ping", function() SyncAll("lfg_mute_applicant_ping") end)
  end
  local lfgInsightNoteText = foreverClient
    and "Forever uses nickname-only LFG identity. GroupGuard checks the visible leader and, when enabled, every available group member against the same rules and script detection. Realm controls are hidden because Forever does not expose reliable realm identity for these results."
    or "These options add small hints to the LFG window. The GG column shows the current dungeon key or raid progress when available. GroupGuard keeps the normal iLvl and Rating columns unchanged."
  local lfgInsightNote = AddNote(lfgChild, lfgInsightAnchor, lfgInsightNoteText)

  local secSocial = AddSection(lfgChild, lfgInsightNote, "Friends / guild in LFG")
  local l8 = AddCheck(lfgChild, secSocial, "Ignore friends even if they match filters", "social_ignore_friends", function() SyncAll("social_ignore_friends") end)
  local l9 = AddCheck(lfgChild, l8, "Ignore your guild members even if they match filters", "social_ignore_guild", function() SyncAll("social_ignore_guild") end)
  local l10 = AddCheck(lfgChild, l9, "Detect friends/guild in LFG and highlight them with different colors", "social_mark_lfg", function() SyncAll("social_mark_lfg") end)
  local l11 = AddCheck(lfgChild, l10, "Highlight friends in LFG in blue", "social_mark_friends", function() SyncAll("social_mark_friends") end)
  local l12 = AddCheck(lfgChild, l11, "Highlight guild members in LFG in green", "social_mark_guild", function() SyncAll("social_mark_guild") end)

  AddNote(lfgChild, l12,
    "Friends/guild are not shown on party/raid frames. Social colors work only in LFG lists and tooltips.")

  --------------------------------------------------
  -- 3. Raid Assist
  --------------------------------------------------
  if supportsRaidAssist then
    local raidPage, raidChild, raidTitle = RegisterPage("GroupGuardLFGConfigRaidAssist", "Raid Assist", "3. Raid Assist")

    local raidNote = FS(raidChild, "GameFontHighlightSmall",
      "Automatically grants raid assistant only when you are the raid leader. Works only in raid, not party.")
    raidNote:SetPoint("TOPLEFT", raidTitle, "BOTTOMLEFT", 0, -10)
    raidNote:SetPoint("RIGHT", raidChild, "RIGHT", -24, 0)
    raidNote:SetJustifyH("LEFT")

    local r1 = AddCheck(raidChild, raidNote, "Enable automatic raid assistant assignment", "raid_assist_enabled", function() SyncAll("raid_assist_enabled") end)
    local r2 = AddCheck(raidChild, r1, "Automatically grant assistant to selected ranks / officers", "raid_assist_guild_officers", function() SyncAll("raid_assist_guild_officers") end)
    local r3 = AddCheck(raidChild, r2, "Print who received assistant in chat", "raid_assist_notify", function() SyncAll("raid_assist_notify") end)

    local rankDropdown = CreateMultiRankDropdown(
      raidChild, r3, "Guild ranks that should automatically receive assistant:"
    )

    local manualNamesRow = AddEdit(
      raidChild, rankDropdown, "Additional assistant names, comma-separated:",
      function() return addon.db.raid_assist_manual_names or "" end,
      function(txt)
        addon.db.raid_assist_manual_names = txt or ""
        addon._raidAssistManualSet = nil
        addon._raidAssistManualSetText = nil
        SyncAll("raid_assist_manual_names")
      end,
      false
    )

    local raidHint = AddNote(raidChild, manualNamesRow,
      "Ranks are loaded from the guild roster. You can select multiple ranks. Names can be written without realm: Khayen, Forchun.")

    AddActionButton(raidChild, raidHint, "Refresh assistants now", 200, function()
      if addon.ScheduleRaidAssist then addon:ScheduleRaidAssist(0, "settings_button") end
      SyncAll("raid_assist_button")
    end)

  end

  --------------------------------------------------
  -- 4. Filter rules
  --------------------------------------------------
  local rulesPage, rulesChild, rulesTitle = RegisterPage("GroupGuardLFGConfigRules", "Filter rules", "4. Rules")

  local rulesNote = FS(rulesChild, "GameFontHighlightSmall",
    "Neutral marking rules: keywords, names, guilds and optional text checks.")
  rulesNote:SetPoint("TOPLEFT", rulesTitle, "BOTTOMLEFT", 0, -10)
  rulesNote:SetPoint("RIGHT", rulesChild, "RIGHT", -24, 0)
  rulesNote:SetJustifyH("LEFT")

  local secTargets = AddSection(rulesChild, rulesNote, "What to scan")
  local f1 = AddCheck(rulesChild, secTargets, "Check player names in party/raid", "scan_group_names", function() SyncAll("scan_group_names") end)
  local f2 = AddCheck(rulesChild, f1, "Check guild names in party/raid", "scan_group_guilds", function() SyncAll("scan_group_guilds") end)

  local rulesRow = AddEdit(
    rulesChild, f2, "Keywords / names / guilds, comma-separated:",
    function() return addon.db.flag_rules or "" end,
    function(txt)
      addon.db.flag_rules = txt or ""
      SyncAll("flag_rules")
    end,
    false
  )

  local rulesExample = AddNote(rulesChild, rulesRow,
    "Example: boost, wts, carry, gdkp, spam, guild-name, player-name")

  local secLang = AddSection(rulesChild, rulesExample, "Language auto-detect")
  local m1 = AddCheck(rulesChild, secLang, "Enable language auto-detect", "language_detect_enabled", function() SyncAll("language_detect_enabled") end)
  local m2 = AddCheck(rulesChild, m1, "Use language keyword phrases", "language_detect_keywords", function() SyncAll("language_detect_keywords") end)
  local m3 = AddCheck(rulesChild, m2, "Detect UTF-8 scripts", "language_detect_scripts", function() SyncAll("language_detect_scripts") end)

  local scriptHeader = AddSection(rulesChild, m3, "Scripts for UTF-8 detection")
  local s1 = AddCheck(rulesChild, scriptHeader, "Cyrillic", "language_script_cyrillic", function() SyncAll("script_cyrillic") end)
  local s2 = AddCheck(rulesChild, s1, "Greek", "language_script_greek", function() SyncAll("script_greek") end)
  local s3 = AddCheck(rulesChild, s2, "Arabic", "language_script_arabic", function() SyncAll("script_arabic") end)
  local s4 = AddCheck(rulesChild, s3, "Hebrew", "language_script_hebrew", function() SyncAll("script_hebrew") end)
  local s5 = AddCheck(rulesChild, s4, "CJK", "language_script_cjk", function() SyncAll("script_cjk") end)
  local s6 = AddCheck(rulesChild, s5, "Kana", "language_script_kana", function() SyncAll("script_kana") end)
  local s7 = AddCheck(rulesChild, s6, "Hangul", "language_script_hangul", function() SyncAll("script_hangul") end)

  local langWarn = AddNote(rulesChild, s7,
    "Script detection may produce false positives. Cyrillic includes Ukrainian, Russian, Bulgarian, Serbian, etc.")

  AddEdit(
    rulesChild, langWarn, "Language phrases, comma-separated:",
    function() return addon.db.language_detect_rules or "" end,
    function(txt)
      addon.db.language_detect_rules = txt or ""
      SyncAll("language_detect_rules")
    end,
    false
  )

  --------------------------------------------------
  -- 5. Notifications and appearance
  --------------------------------------------------
  local visualPage, visualChild, visualTitle = RegisterPage("GroupGuardLFGConfigVisual", "Notifications and appearance", "5. Notifications")

  local visualNote = FS(visualChild, "GameFontHighlightSmall",
    "Banner, sound, screen flash and corner marker on party/raid frames.")
  visualNote:SetPoint("TOPLEFT", visualTitle, "BOTTOMLEFT", 0, -10)
  visualNote:SetPoint("RIGHT", visualChild, "RIGHT", -24, 0)
  visualNote:SetJustifyH("LEFT")

  local vSec = AddSection(visualChild, visualNote, "Banner and visuals")
  local v1 = AddCheck(visualChild, vSec, "Show compact notification", "show_banner", function() SyncAll("show_banner") end)
  local v2 = AddCheck(visualChild, v1, "Screen flash", "screen_flash", function() SyncAll("screen_flash") end)
  local v3 = AddCheck(visualChild, v2, "Play sound", "play_sound", function() SyncAll("play_sound") end)
  local markerAnchor = v3
  if supportsFrameMarkers then
    markerAnchor = AddCheck(visualChild, markerAnchor, "Show compact corner marker on party/raid frames", "frame_markers_enabled", function()
      if addon.UpdateFrameMarkers then addon:UpdateFrameMarkers() end
      SyncAll("frame_markers_enabled")
    end)
  end

  local markerNote = supportsFrameMarkers and AddNote(visualChild, markerAnchor,
    "Marker is shown in the frame corner, hidden during combat, and appears only for real filter matches. Friends/guild are not highlighted on party/raid frames.") or markerAnchor

  local durRow = AddEdit(
    visualChild, markerNote, "Banner duration (sec):",
    function() return addon.db.banner_hold_time or 10 end,
    function(txt)
      local v = tonumber(txt) or 10
      if v < 1 then v = 1 elseif v > 30 then v = 30 end
      addon.db.banner_hold_time = v
      SyncAll("banner_hold_time")
    end,
    true
  )

  local soundCdRow = AddEdit(
    visualChild, durRow, "Sound cooldown (sec):",
    function() return addon.db.alert_sound_cooldown or 10 end,
    function(txt)
      local v = tonumber(txt) or 10
      if v < 0.2 then v = 0.2 elseif v > 30 then v = 30 end
      addon.db.alert_sound_cooldown = v
      SyncAll("alert_sound_cooldown")
    end,
    false
  )

  local flashCdRow = AddEdit(
    visualChild, soundCdRow, "Flash cooldown (sec):",
    function() return addon.db.alert_flash_cooldown or 10 end,
    function(txt)
      local v = tonumber(txt) or 10
      if v < 0.2 then v = 0.2 elseif v > 30 then v = 30 end
      addon.db.alert_flash_cooldown = v
      SyncAll("alert_flash_cooldown")
    end,
    false
  )

  local soundInfo = AddSoundDropdown(visualChild, flashCdRow)

  local testBtn = AddActionButton(visualChild, soundInfo, "Detection test", 160, function()
    if addon.TestAlert then addon:TestAlert() end
  end)
  if supportsApplicants then
    local testAutoBtn = CreateFrame("Button", nil, visualChild, "UIPanelButtonTemplate")
    testAutoBtn:SetSize(180, 26)
    testAutoBtn:SetPoint("LEFT", testBtn, "RIGHT", 10, 0)
    testAutoBtn:SetText(LS("Auto-decline test"))
    testAutoBtn:SetScript("OnClick", function()
      if addon.ShowBanner then addon:ShowBanner(LS("Auto-declined: 2"), LS("Comment — test"), false, "AUTO_DECLINE", LS("Test banner.")) end
    end)
  end

  --------------------------------------------------
  -- 6. Compatibility
  --------------------------------------------------
  local compatPage, compatChild, compatTitle = RegisterPage("GroupGuardLFGConfigCompat", "Compatibility", "6. Compatibility")

  local compatNoteText = supportsPGF
    and "Compatibility with other LFG addons and manual refresh tools."
    or "Client-safe refresh and performance controls. Unsupported addon integrations are hidden automatically."
  local compatNote = FS(compatChild, "GameFontHighlightSmall", compatNoteText)
  compatNote:SetPoint("TOPLEFT", compatTitle, "BOTTOMLEFT", 0, -10)
  compatNote:SetPoint("RIGHT", compatChild, "RIGHT", -24, 0)
  compatNote:SetJustifyH("LEFT")

  local compatAnchor = compatNote
  if supportsPGF then
    compatAnchor = AddCheck(compatChild, compatAnchor, "Improve Premade Groups Filter compatibility", "pgf_integration", function() SyncAll("pgf_integration") end)
  end

  local scanRow = AddEdit(
    compatChild, compatAnchor, "Group refresh delay (sec):",
    function() return addon.db.scan_debounce or 0.05 end,
    function(txt)
      local v = tonumber(txt) or 0.05
      if v < 0.04 then v = 0.04 elseif v > 1.0 then v = 1.0 end
      addon.db.scan_debounce = v
      SyncAll("scan_debounce")
    end,
    false
  )

  local lfgDebounceRow = AddEdit(
    compatChild, scanRow, "LFG refresh delay (sec):",
    function() return addon.db.lfg_debounce or 0.08 end,
    function(txt)
      local v = tonumber(txt) or 0.08
      if v < 0.06 then v = 0.06 elseif v > 1.0 then v = 1.0 end
      addon.db.lfg_debounce = v
      SyncAll("lfg_debounce")
    end,
    false
  )

  local silentRow = AddEdit(
    compatChild, lfgDebounceRow, "Quiet startup after /reload (sec):",
    function() return addon.db.startup_silent_seconds or 3.0 end,
    function(txt)
      local v = tonumber(txt) or 3.0
      if v < 0 then v = 0 elseif v > 15 then v = 15 end
      addon.db.startup_silent_seconds = v
      SyncAll("startup_silent_seconds")
    end,
    false
  )

  local spamCheck = AddCheck(compatChild, silentRow, "Reduce repeated chat messages", "suppress_action_spam", function()
    SyncAll("suppress_action_spam")
  end)

  AddActionButton(compatChild, spamCheck, "Refresh GroupGuard UI", 190, function()
    SyncAll("manual_full_sync")
  end)
end

--------------------------------------------------
-- Fallback панель
--------------------------------------------------

function addon:CreateFallbackPanel()
  local panel = CreateFrame("Frame", "GroupGuardLFGFallbackConfig", UIParent, "BackdropTemplate")
  panel:SetSize(720, 580)
  panel:HookScript("OnShow", function() addon:FitWindowToScreen(panel, 720, 580) end)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("DIALOG")
  panel:EnableMouse(true)
  panel:SetMovable(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:SetScript("OnHide", function()
    -- Top-screen text overlay removed in 2.3.0.
  end)
  panel:SetClampedToScreen(true)
  panel:Hide()
  panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 16,
    insets = { left = 8, right = 8, top = 8, bottom = 8 }
  })
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(LS("GroupGuard LFG — Settings (Fallback)"))
  return panel
end

--------------------------------------------------
-- Команди
--------------------------------------------------

SLASH_GROUPGUARDLFG1 = "/gg"
SLASH_GROUPGUARDLFG2 = "/gglfg"
SLASH_GROUPGUARDLFG3 = "/groupguard"
SLASH_GROUPGUARDLFG4 = "/gguard"
SLASH_GROUPGUARDLFG5 = "/guardlfg"

local function PrintDebugInfo(mode)
  mode = tostring(mode or ""):lower()
  local viewer = addon.GetLFGApplicantViewer and addon:GetLFGApplicantViewer() or (LFGListFrame and LFGListFrame.ApplicationViewer)
  local sp = addon.GetLFGSearchFrame and addon:GetLFGSearchFrame() or (LFGListFrame and LFGListFrame.SearchPanel)
  local root = addon.GetLFGRootFrame and addon:GetLFGRootFrame() or LFGListFrame

  print(addon:Tr("CMD_DEBUG_TITLE"))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "debug", tostring(addon.debug == true)))

  -- Failures used to be invisible: a broken step just meant a missing feature
  -- with nothing in the log. /gg debug now names what did not come up.
  local initFailures = addon._initFailures
  if type(initFailures) == "table" and next(initFailures) then
    for label, err in pairs(initFailures) do
      print(addon:Tr("CMD_LFG_FRAME_STATE", "init FAILED: " .. tostring(label), tostring(err)))
    end
  else
    print(addon:Tr("CMD_LFG_FRAME_STATE", "init", addon:Tr("CMD_YES")))
  end

  local hookFailures = addon._hookFailures
  if type(hookFailures) == "table" and next(hookFailures) then
    for label, count in pairs(hookFailures) do
      print(addon:Tr("CMD_BUTTON_COUNT", "hook errors: " .. tostring(label), tostring(count)))
    end
  end

  local clientName = addon.Client and addon.Client.flavor or "unknown"
  print(addon:Tr("CMD_LFG_FRAME_STATE", "Client", clientName))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "LFG root", root and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "Search/Browse", sp and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "ApplicationViewer", viewer and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "Premade Groups Filter", addon.IsPremadeGroupsFilterLoaded and addon:IsPremadeGroupsFilterLoaded() and addon:Tr("CMD_LOADED") or addon:Tr("CMD_NOT_LOADED")))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "RaiderIO", _G.RaiderIO and addon:Tr("CMD_LOADED") or addon:Tr("CMD_NOT_LOADED")))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "Plumber", _G.Plumber and addon:Tr("CMD_LOADED") or addon:Tr("CMD_NOT_LOADED")))

  if viewer then
    print(addon:Tr("CMD_LFG_FRAME_STATE", "viewer.ScrollFrame", viewer.ScrollFrame and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "viewer.ScrollBox", viewer.ScrollBox and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG header", viewer._ggContextHeaderFrame and viewer._ggContextHeaderFrame:IsShown() and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG layout reason", tostring(viewer._ggApplicantColumnLayoutReason or "nil")))
    local found = viewer._ggApplicantColumnFound or {}
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG found Name/Role/iLvl/Rating", tostring(found.name == true) .. "/" .. tostring(found.role == true) .. "/" .. tostring(found.ilvl == true) .. "/" .. tostring(found.rating == true)))
    local layout = viewer._ggApplicantColumnLayout
    local widths = layout and layout.widths or {}
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG widths Name/R/GG/iLvl/Rating", tostring(widths.name or "nil") .. "/" .. tostring(widths.role or "nil") .. "/" .. tostring(widths.gg or "nil") .. "/" .. tostring(widths.ilvl or "nil") .. "/" .. tostring(widths.rating or "nil")))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG role stack", viewer._ggRoleStackEnabled and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG role icon rows/max", tostring(viewer._ggRoleIconRows or 0) .. "/" .. tostring(viewer._ggMaxRoleIconsDetected or 0)))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "GG role fallback", tostring(viewer._ggRoleStackFallbackReason or "nil")))
    print(addon:Tr("CMD_BUTTON_COUNT", "viewer.ScrollFrame", tostring(viewer.ScrollFrame and viewer.ScrollFrame.buttons and #viewer.ScrollFrame.buttons or addon:Tr("CMD_NIL"))))
  end

  if sp then
    print(addon:Tr("CMD_LFG_FRAME_STATE", "search.ScrollFrame", sp.ScrollFrame and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "search.ScrollBox", sp.ScrollBox and addon:Tr("CMD_YES") or addon:Tr("CMD_NO")))
    print(addon:Tr("CMD_BUTTON_COUNT", "search.ScrollFrame", tostring(sp.ScrollFrame and sp.ScrollFrame.buttons and #sp.ScrollFrame.buttons or addon:Tr("CMD_NIL"))))
  end

  if addon.LFG_API_GetApplicants then
    local apps = addon:LFG_API_GetApplicants() or {}
    print(addon:Tr("CMD_APPLICANTS_COUNT", #apps))
    if apps[1] and addon.LFG_API_GetApplicantInfo then
      local info = addon:LFG_API_GetApplicantInfo(apps[1]) or nil
      print(addon:Tr("CMD_FIRST_APPLICANT", tostring(apps[1]), tostring(info and info.numMembers or addon:Tr("CMD_NIL"))))
    end
  end

  if mode == "social" and addon.GetSocialDebugInfo then
    local info = addon:GetSocialDebugInfo()
    print(addon:Tr("CMD_LFG_FRAME_STATE", "friend cache", tostring(info.friends)))
    print(addon:Tr("CMD_LFG_FRAME_STATE", "guild cache", tostring(info.guild)))
  end

  if addon.LFG_API_DebugDump then
    local dump = addon:LFG_API_DebugDump()
    print(addon:Tr("CMD_LFG_FRAME_STATE", "LFG API cache", tostring(dump.buckets) .. " / " .. tostring(dump.entries)))
  end

  if mode == "lfg" and addon.LFGFilters_DebugDump then
    addon:LFGFilters_DebugDump(8)
  end
end

local function PrintPerfInfo()
  local dump = addon.LFG_API_DebugDump and addon:LFG_API_DebugDump() or { buckets = 0, entries = 0 }
  local inspectCache = 0
  if type(addon._pugIlvlCache) == "table" then for _ in pairs(addon._pugIlvlCache) do inspectCache = inspectCache + 1 end end
  print(addon:Tr("CMD_DEBUG_TITLE"))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "LFG API cache", tostring(dump.buckets) .. " buckets / " .. tostring(dump.entries) .. " entries"))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "PUG inspect cache", tostring(inspectCache)))
  print(addon:Tr("CMD_LFG_FRAME_STATE", "last inspect request", tostring(addon._lastPugInspectRequest or 0)))

  -- The rule memo is the single biggest performance lever: a warm memo turns
  -- rule matching into a table lookup. A count stuck at 0 means something is
  -- clearing it, which is worth seeing.
  print(addon:Tr("CMD_LFG_FRAME_STATE", "rule memo", tostring(addon._ruleMemoCount or 0) .. " / 512"))

  local friends, guildies = 0, 0
  if type(addon._friendCache) == "table" then for _ in pairs(addon._friendCache) do friends = friends + 1 end end
  if type(addon._guildCache) == "table" then for _ in pairs(addon._guildCache) do guildies = guildies + 1 end end
  print(addon:Tr("CMD_LFG_FRAME_STATE", "social cache", tostring(friends) .. " friends / " .. tostring(guildies) .. " guild"))

  if addon.GetFriendSystemState then
    local enabled, legacy, bnet = addon:GetFriendSystemState()
    print(addon:Tr("CMD_LFG_FRAME_STATE", "friend systems",
      "all=" .. tostring(enabled) .. " legacy=" .. tostring(legacy) .. " bnet=" .. tostring(bnet)))
  end

  local hookFailures = addon._hookFailures
  if type(hookFailures) == "table" then
    for label, count in pairs(hookFailures) do
      print(addon:Tr("CMD_LFG_FRAME_STATE", "hook errors: " .. tostring(label), tostring(count)))
    end
  end
end

local function HandleSlash(msg)
  msg = tostring(msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "pugs" or msg == "pug" or msg == "raidpugs" or msg == "пуги" then
    if addon.TogglePugWindow then addon:TogglePugWindow() end
    return
  end
  if msg == "settings" or msg == "options" then
    msg = ""
  elseif msg == "debug on" then
    addon.debug = true
    print((addon.printPrefix or "GroupGuard LFG:"), "debug on")
    return
  elseif msg == "debug off" then
    addon.debug = false
    print((addon.printPrefix or "GroupGuard LFG:"), "debug off")
    return
  elseif msg == "debug" or msg == "debug api" or msg == "debug lfg" or msg == "debug deps" or msg == "debug social" then
    PrintDebugInfo(msg:match("debug%s+(.+)") or "")
    return
  elseif msg == "perf" then
    PrintPerfInfo()
    return
  elseif msg == "queue" or msg == "kickqueue" then
    if addon.RunQueuedKicksFromUserAction then addon:RunQueuedKicksFromUserAction() end
    return
  end
  if not addon.settingsRoot then addon:InitSettingsPages() end
  if Settings and addon.settingsRoot and Settings.OpenToCategory then
    local id = addon.settingsRoot.ID or (addon.settingsRoot.GetID and addon.settingsRoot:GetID()) or addon.settingsRoot
    local ok = pcall(Settings.OpenToCategory, id)
    if ok then return end
  end
  if not addon.configFrame then addon.configFrame = addon:CreateFallbackPanel() end
  addon.configFrame:Show()
end
SlashCmdList.GROUPGUARDLFG = HandleSlash



SLASH_GROUPGUARDLFGLANG1 = "/gglang"
SlashCmdList.GROUPGUARDLFGLANG = function(msg)
  msg = tostring(msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local lang = nil
  if msg == "uk" or msg == "ua" or msg == "ukua" or msg == "українська" then
    lang = "ukUA"
  elseif msg == "en" or msg == "enus" or msg == "english" then
    lang = "enUS"
  elseif msg == "auto" or msg == "" then
    lang = "auto"
  end

  if not lang then
    print((addon.printPrefix or "GroupGuard LFG:"), addon:Tr("CMD_USAGE_LANG"))
    return
  end

  if addon.SetUILanguage then addon:SetUILanguage(lang) end
  print((addon.printPrefix or "GroupGuard LFG:"), addon:Tr("CMD_LANGUAGE_SET", lang))
  if ReloadUI then if C_Timer and C_Timer.After then C_Timer.After(0.05, function() ReloadUI() end) else ReloadUI() end end
end


SLASH_GROUPGUARDLFGREMOVE1 = "/ggremove"
SlashCmdList.GROUPGUARDLFGREMOVE = function()
  if addon.RunQueuedKicksFromUserAction and addon._kickQueue and #addon._kickQueue > 0 then
    if addon:RunQueuedKicksFromUserAction() then return end
  end
  if not addon.db and addon.EnsureDB then addon:EnsureDB() end
  if addon.ScanGroupOffenders then addon:ScanGroupOffenders() end

  local toKick = {}
  if addon._groupOffenders then
    for name in pairs(addon._groupOffenders) do
      local target = addon._groupOffenderTargets and addon._groupOffenderTargets[name]
      toKick[#toKick + 1] = target or name
    end
  end

  if #toKick == 0 then
    print((addon.printPrefix or "GroupGuard LFG:"), addon:Tr("CMD_NO_MARKED_REMOVE"))
    return
  end

  if addon.KickNamesSequential then
    addon:KickNamesSequential(toKick, 0.15)
  end
end

SLASH_GROUPGUARDLFGSCAN1 = "/ggscan"
SlashCmdList.GROUPGUARDLFGSCAN = function()
  if not addon.db and addon.EnsureDB then addon:EnsureDB() end
  if addon.RebuildCaches then addon:RebuildCaches() end
  if addon.ScanGroupOffenders then addon:ScanGroupOffenders() end
  if addon.RequestGroupRefresh then addon:RequestGroupRefresh(0) end
  if addon.RequestLFGRefresh then addon:RequestLFGRefresh(nil, true, true) end
  if addon.ScheduleFrameMarkerUpdate then addon:ScheduleFrameMarkerUpdate(0.01) end

  local count = 0
  if addon._groupOffenders then for _ in pairs(addon._groupOffenders) do count = count + 1 end end
  print((addon.printPrefix or "GroupGuard LFG:"), addon:Tr("CMD_SCAN_COMPLETE", count))
end

SLASH_GROUPGUARDLFGSTATE1 = "/ggstate"
SlashCmdList.GROUPGUARDLFGSTATE = function()
  -- Ensure DB so settings exist
  if not addon.db and addon.EnsureDB then addon:EnsureDB() end

  local inInst, instType = false, "nil"
  if type(IsInInstance) == "function" then
    inInst, instType = IsInInstance()
  end

  local name, instanceType = "nil", "nil"
  if type(GetInstanceInfo) == "function" then
    name, instanceType = GetInstanceInfo()
  end

  local disabledNow = "nil"
  if addon and addon.IsDisabledNow then
    local ok, v = pcall(function() return addon:IsDisabledNow() end)
    disabledNow = ok and tostring(v) or ("error: " .. tostring(v))
  end

  local restrictedNow = "nil"
  if addon and addon.IsInRestrictedInstance then
    local ok, v = pcall(function() return addon:IsInRestrictedInstance() end)
    restrictedNow = ok and tostring(v) or ("error: " .. tostring(v))
  end

  local lockout = "n/a"
  if addon and addon.IsInInstanceLockout then
    local ok, v = pcall(function() return addon:IsInInstanceLockout() end)
    lockout = ok and tostring(v) or ("error: " .. tostring(v))
  end

  local db = addon and addon.db or nil
  local disBG = db and tostring(db.disable_in_bg) or "nil"
  local disArena = db and tostring(db.disable_in_arena) or "nil"
  local showParty = db and tostring(db.show_in_party) or "nil"
  local showRaid  = db and tostring(db.show_in_raid) or "nil"
  local autoLeave = db and tostring(db.auto_leave) or "nil"
  local autoDecline = db and tostring(db.lfg_auto_decline) or "nil"

  print(addon:Tr("CMD_STATE_TITLE"))
  print(addon:Tr("CMD_VERSION", tostring(addon.version), tostring(addon.codename)))
  print(addon:Tr("CMD_IS_IN_INSTANCE", tostring(inInst), tostring(instType)))
  print(addon:Tr("CMD_GET_INSTANCE_INFO", tostring(name), tostring(instanceType)))
  print(addon:Tr("CMD_DB_RESTRICTED", disBG, disArena))
  print(addon:Tr("CMD_DB_BEHAVIOR", showParty, showRaid, autoLeave, autoDecline))
  print(addon:Tr("CMD_SOCIAL_STATE", tostring(db and db.social_ignore_friends), tostring(db and db.social_ignore_guild), tostring(db and db.social_mark_friends), tostring(db and db.social_mark_guild)))
  print(addon:Tr("CMD_RAID_ASSIST_STATE", tostring(db and db.raid_assist_enabled), tostring(db and db.raid_assist_guild_officers), tostring(db and db.raid_assist_selected_ranks or "")))
  local offenderCount = 0
  if addon._groupOffenders then for _ in pairs(addon._groupOffenders) do offenderCount = offenderCount + 1 end end
  print(addon:Tr("CMD_GROUP_OFFENDERS", offenderCount, tostring(addon.KickNamesSequential ~= nil)))
  print(addon:Tr("CMD_LOCKOUT_ACTIVE", lockout))
  print(addon:Tr("CMD_RESTRICTED_NOW", restrictedNow))
  print(addon:Tr("CMD_DISABLED_NOW", disabledNow))
end


SLASH_GROUPGUARDLFGDEBUG1 = "/ggdebug"
SlashCmdList.GROUPGUARDLFGDEBUG = function(msg)
  PrintDebugInfo(msg)
end

SLASH_GROUPGUARDLFGPERF1 = "/ggperf"
SlashCmdList.GROUPGUARDLFGPERF = function()
  PrintPerfInfo()
end
