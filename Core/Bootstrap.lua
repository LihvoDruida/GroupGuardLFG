local addonName, addon = ...

local function GetAddonMetadataValue(field, fallback)
  local value = nil

  if C_AddOns and C_AddOns.GetAddOnMetadata then
    local ok, result = pcall(C_AddOns.GetAddOnMetadata, addonName, field)
    if ok and result and result ~= "" then value = result end
  end

  if not value and GetAddOnMetadata then
    local ok, result = pcall(GetAddOnMetadata, addonName, field)
    if ok and result and result ~= "" then value = result end
  end

  return value or fallback
end

addon.version = GetAddonMetadataValue("Version", "dev")
addon.codename = GetAddonMetadataValue("X-Codename", "Clean UI")
addon.displayName = GetAddonMetadataValue("Title", "GroupGuard LFG")
addon.author = GetAddonMetadataValue("Author", "LihvoDruida")
addon.printPrefix = "|cffd33b2fGroupGuard LFG|r:"
addon.debug = false

local pairs, type, string = pairs, type, string
local IsInRaid, IsInGroup, UnitAffectingCombat = IsInRaid, IsInGroup, UnitAffectingCombat
local GetNumGroupMembers, UnitName, GetGuildInfo = GetNumGroupMembers, UnitName, GetGuildInfo
local GetRealmName, GetBuildInfo = GetRealmName, GetBuildInfo
local GetInstanceInfo = GetInstanceInfo
local IsInInstance = IsInInstance

local MEDIA_DIR = "Interface\\AddOns\\GroupGuardLFG\\Media\\"
local WARN_SOUND = MEDIA_DIR .. "warn.ogg"

function addon:SafeGetTime()
  return (GetTime and GetTime()) or 0
end

function addon:CanAccessValue(value)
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

function addon:CallAPI(fn, ...)
  if type(fn) ~= "function" then return false end
  return pcall(fn, ...)
end

function addon:PlayerCanManageGroup()
  -- 12.1 returns secret values from these APIs when the unit identity is secret,
  -- so results are funnelled through addon.Safe instead of being tested directly.
  local Safe = self.Safe
  if Safe and Safe.IsGroupLeader then
    if Safe.IsGroupLeader("player") then return true end

    local inRaid = Safe.IsInRaid and Safe.IsInRaid() or false
    if inRaid then
      if Safe.IsGroupAssistant("player") then return true end
      if Safe.IsRaidOfficer and Safe.IsRaidOfficer("player") then return true end
    end
    return false
  end

  -- SafeAPI is loaded right after Bootstrap; this path only runs if that failed.
  if UnitIsGroupLeader then
    local ok, leader = pcall(UnitIsGroupLeader, "player")
    if ok and self:CanAccessValue(leader) and leader == true then return true end
  end

  return false
end

function addon:GetGroupMemberCount()
  if not GetNumGroupMembers then return 0 end
  local ok, count = pcall(GetNumGroupMembers)
  if not ok or not self:CanAccessValue(count) then return 0 end
  if type(count) == "number" then return count end
  if type(count) == "string" then return tonumber(count) or 0 end
  return 0
end

function addon:IsExemptUnit(name, realm, guild_name)
  return false
end

addon.DEFAULTS = {
  ui_language = "auto",
  startup_silent_seconds = 3.0,
  suppress_action_spam = true,
  show_in_party = true,
  show_in_raid  = true,
  auto_leave    = false,
  show_banner      = true,
  banner_hold_time = 10,
  play_sound  = true,
  sound_kit   = "FILE",
  sound_file  = WARN_SOUND,
  screen_flash = true,
  alert_style = "COMPACT",
  confirm_leave = true,
  flag_rules = "boost, wts, sell, carry, gdkp, gold only, spam",
  -- Language auto-detect is optional and OFF by default.
  -- It detects language/text signals only; it does not infer nationality.
  language_detect_enabled = false,
  language_detect_keywords = true,
  language_detect_scripts = false,
  language_detect_rules = "ru voice, russian voice, russian only, only russian, ru only, only ru, рус voice, русский voice, только русский, только рус, говорим по-русски",
  language_script_cyrillic = true,
  language_script_greek = true,
  language_script_arabic = true,
  language_script_hebrew = true,
  language_script_cjk = true,
  language_script_kana = true,
  language_script_hangul = true,
  scan_group_names = true,
  scan_group_guilds = true,
  sound_presets = { WARN_SOUND },
  lfg_show_button = true,
  lfg_filters_enabled = true,
  lfg_filter_panel_open = false,
  lfg_filter_group_roles = { TANK = false, HEALER = false, DAMAGER = false },
  lfg_filter_group_has_roles = { TANK = false, HEALER = false, DAMAGER = false },
  lfg_filter_player_roles = { TANK = false, HEALER = false, DAMAGER = false },
  lfg_filter_player_classes = {},
  lfg_filter_player_min_level = 0,
  lfg_filter_player_max_level = 0,
  lfg_filter_social_priority = true,
  lfg_filter_presets = {},
  lfg_highlight = true,
  lfg_highlight_search_members = true,
  lfg_button_text = "Decline LFG applications (%d)",
  lfg_auto_decline = false,
  lfg_auto_decline_notify = true,
  lfg_auto_decline_batch_limit = 5,
  lfg_auto_decline_delay = 0.12,
  lfg_tooltips = true,
  lfg_tooltip_reasons = true,
  lfg_tooltip_details = true,
  lfg_role_fit_hints = true,
  lfg_mute_applicant_ping = true,
  realm_insights = true,
  realm_badges = true,
  realm_same_locale_only = true,
  applicant_summary_tooltips = true,
  applicant_context_progress = true,
  applicant_auto_refresh_done = true,
  pgf_integration = true,
  alert_sound_cooldown = 10,
  alert_flash_cooldown = 10,
  scan_debounce = 0.05,
  lfg_debounce = 0.08,
  kick_button_enabled = true,
  disable_in_bg = true,
  disable_in_arena = true,
  frame_markers_enabled = true,
  frame_marker_size = 1,
  social_ignore_friends = true,
  social_ignore_guild = true,
  social_mark_friends = true,
  social_mark_guild = true,
  social_mark_lfg = true,
  raid_assist_enabled = true,
  raid_assist_guild_officers = true,
  raid_assist_officer_rank_max = 2,
  raid_assist_officer_keywords = "Офіцер, офіцер, Officer, officer, Шинкар, шинкар, Raid Leader, raid leader, raidlead, raid lead, RL, rl",
  raid_assist_selected_ranks = "",
  raid_assist_manual_names = "",
  raid_assist_notify = true,
  raid_manager_pug_button = true,
  raid_manager_loot_button = true,
  raid_release_lock_seconds = 15,
}

addon.L10N = {
  enUS = {
    UI_LANG_AUTO = "Game client language",
    UI_LANG_EN = "English",
    UI_LANG_UK = "Ukrainian",
    MARKED = "MARKED",
    AUTO_DECLINED = "AUTO-DECLINED",
    TEST = "TEST",
    DEFAULT_DETAIL = "Check the rules or group roster.",
    LFG_AUTO_TITLE = "Auto-declined: %d",
    LFG_MARKED_RULES = "Marked by LFG rules",
    LFG_AUTO_DETAIL = "Auto-decline is enabled. The manual button stays available if anything remains.",
    TEST_ALERT_TITLE = "Notification test",
    TEST_ALERT_DETAIL = "Compact panel, close button and fade-out.",
    CONFIRM_LEAVE = "Rule match detected. Leave the group?",
    CONFIRM_LEAVE_PARTY = "Rule match detected. Leave the party?",
    CONFIRM_LEAVE_RAID = "Rule match detected. Leave the raid?",
    NONE_SELECTED = "None selected",
    DETECTED_MATCH = "Rule match detected",
    REASON_LANGUAGE = "Language phrase: %s",
    REASON_SCRIPT = "Script: %s",
    REASON_RULE = "Rule: %s",
    LABEL_COMMENT = "Comment",
    LABEL_NAME = "Name",
    LABEL_MEMBER = "Member",
    LABEL_TITLE = "Title",
    LABEL_LEADER = "Leader",
    LABEL_VOICE = "Voice",
    LABEL_FRIEND = "friend",
    LABEL_GUILD = "guild",
    LABEL_MARKED = "marked",
    TOOLTIP_FRIEND_GROUP = "GroupGuard LFG — friend in group",
    TOOLTIP_GUILD_GROUP = "GroupGuard LFG — guild member in group",
    TOOLTIP_FRIEND_APP = "GroupGuard LFG — friend in application",
    TOOLTIP_GUILD_APP = "GroupGuard LFG — guild member in application",
    TOOLTIP_MARKED = "Marked by GroupGuard",
    LFG_DECLINE_BUTTON = "Decline LFG applications",
    LFG_DECLINE_BUTTON_FMT = "Decline LFG applications (%d)",
    LFG_FILTERS = "Filters",
    LFG_FILTERS_TITLE = "GroupGuard Filters",
    LFG_FILTERS_GROUP_TITLE = "Dungeons — composition",
    LFG_FILTERS_GROUP_HELP = "Selected 'needs' and 'already has' roles are combined with AND.",
    LFG_FILTERS_GROUP_HELP_RETAIL = "Applied through Blizzard's dungeon Filter menu on your next search. All selected conditions must match.",
    LFG_FILTERS_PLAYER_RETAIL_UNAVAILABLE = "Player filters are not available on Retail: Blizzard's dungeon filter only supports group roles.",
    LFG_FILTERS_NEXT_SEARCH = "Applies on the next search.",
    LFG_FILTERS_GROUP_HELP_FOREVER = "Filter groups only. All conditions must match. Player filters are separate.",
    LFG_FILTERS_NEEDS = "Needs",
    LFG_FILTERS_HAS = "Already has",
    LFG_FILTERS_PLAYER_TITLE = "Players — class, role & level",
    LFG_FILTERS_PLAYER_HELP = "Show solo players matching the selected class, role and level range.",
    LFG_FILTERS_PLAYER_HELP_FOREVER = "Filter solo players only. Group filters do not affect them.",
    LFG_FILTERS_CLASSES = "Classes",
    LFG_FILTERS_ROLES = "Roles",
    LFG_FILTERS_LEVEL = "Level",
    LFG_FILTERS_LEVEL_MIN = "Min",
    LFG_FILTERS_LEVEL_MAX = "Max",
    LFG_FILTERS_SOCIAL_FIRST = "Friends & guild first",
    LFG_FILTERS_PRESETS = "My filters",
    LFG_FILTERS_PRESET_NAME = "Preset name",
    LFG_FILTERS_PRESET_SAVE = "Save",
    LFG_FILTERS_PRESET_EMPTY = "No saved filters",
    LFG_FILTERS_PRESET_LIMIT = "You can keep up to %d filters.",
    LFG_FILTERS_RESET = "Reset",
    LFG_FILTERS_ACTIVE = "Custom filters active",
    LFG_FILTERS_INACTIVE = "No custom filters",
    LFG_FILTERS_NO_SPACE = "Move Group Finder or close another window to make room for filters.",
    LFG_FILTERS_UNAVAILABLE = "This filter is not available in this client.",
    LFG_FILTERS_RENDER_FAILED = "Could not update filtered results.",
    LFG_FILTERS_NO_MATCHES = "No listings match the selected filters.",
    LFG_FILTERS_DATA_UNAVAILABLE = "Listing data is temporarily unavailable. Waiting for the client to update it.",
    LFG_FILTERS_COUNT = "Filters: %d · %d/%d",
    LFG_FILTERS_WAITING_COUNT = "Waiting for data: %d",
    LFG_FILTER_TANK = "Tank",
    LFG_FILTER_HEALER = "Healer",
    LFG_FILTER_DAMAGE = "Damage",
    LFG_DECLINED_PRINT = "Declined LFG applications: %d",
    LFG_DECLINE_FAILED_PRINT = "Failed to decline LFG applications: %d",
    KICK_BUTTON = "Remove from group",
    KICK_BUTTON_FMT = "Remove from group (%d)",
    LEAVE_GROUP_BUTTON = "Leave group",
    LEAVE_PARTY_BUTTON = "Leave party",
    LEAVE_RAID_BUTTON = "Leave raid",
    IN_COMBAT_KICK_QUEUE = "You are in combat — kick is queued.",
    NO_REMOVE_RIGHTS = "No permission to remove players.",
    ALREADY_NOT_IN_GROUP = "%s is no longer in the group.",
    RIGHTS_LOST = "Lost permissions during the operation.",
    REMOVE_FAILED = "Failed to remove %s. Error: %s",
    STILL_IN_GROUP = "%s is still in the group after the attempt.",
    REMOVED_FROM_GROUP = "%s removed from the group.",
    NO_QUEUE_RIGHTS = "No permission to process the queue.",
    COMBAT_KICK_AFTER = "You are in combat — kick will run after combat.",
    NO_REMOVE_PERMISSION = "No permission to remove.",
    REMOVE_ERROR = "Error while removing %s: %s",
    STILL_IN_GROUP_SHORT = "%s is still in the group.",
    REMOVED_SHORT = "%s removed.",
    RAID_ASSIST_GRANTED = "Raid assistant granted to: %s",
    STARTUP_QUIET = "Startup quiet mode",
    PUG_WINDOW_TITLE = "GroupGuard LFG — PUG List",
    PUG_WINDOW_NOTE = "PUG (Pick-Up Group) is a raid member outside your guild and direct character/Battle.net friends.",
    PUG_COUNT_FMT = "PUGs: %d / %d",
    PUG_RAID_ONLY = "Join a raid to check PUGs.",
    PUG_EMPTY = "No PUGs found. Everyone shown is a guild member or direct friend.",
    PUG_COL_NAME = "Name",
    PUG_COL_CLASS = "Class",
    PUG_COL_ROLE = "Role",
    PUG_COL_ILVL = "iLvl",
    PUG_COL_GUILD = "Guild",
    PUG_COL_GROUP = "Grp",
    PUG_REFRESH = "Refresh",
    PUG_PRINT = "Print",
    PUG_KICK = "Kick",
    PUG_KICK_TOOLTIP = "Remove this PUG from the raid",
    PUG_KICKING_FMT = "Removing %s from the raid...",
    REMOVING_FROM_GROUP = "Removing marked players from group...",
    LEAVING_GROUP = "Leaving the current group...",
    REMOVE_QUEUE_COMBAT = "Remove queued until combat ends.",
    REMOVE_QUEUE_RESTRICTED = "Remove queued: Blizzard addon restrictions are active (%s). Run it again after they end.",
    ACTION_RESTRICTED_FMT = "Action unavailable while Blizzard addon restrictions are active (%s).",
    ACTION_RESTRICTION_COMBAT = "combat",
    ACTION_RESTRICTION_ENCOUNTER = "boss encounter",
    ACTION_RESTRICTION_CHALLENGEMODE = "active Mythic+ key",
    ACTION_RESTRICTION_PVPMATCH = "PvP match",
    ACTION_RESTRICTION_MAP = "restricted zone",
    REMOVE_QUEUE_NEEDS_CLICK = "Remove queue is ready. Use /ggremove or /gg queue after combat to run it from your action.",
    GROUP_REMOVE_SUMMARY = "Group removal: %d removed, %d failed, %d skipped. If failed > 0, check raid permissions and combat state.",
    GROUP_REMOVE_DONE = "Marked players removed.",
    GROUP_REMOVE_FAILED = "Some players could not be removed.",
    LFG_DECLINE_SUMMARY = "LFG decline: %d declined, %d failed.",
    LFG_DECLINE_DONE = "LFG applications declined.",
    LFG_DECLINE_PARTIAL = "Some LFG applications could not be declined.",
    LFG_INSIGHTS_TITLE = "GroupGuard LFG details",
    LFG_INSIGHTS_CREATED = "Created: %s ago",
    LFG_INSIGHTS_COMP = "Composition: T %d / H %d / DPS %d",
    LFG_INSIGHTS_MEMBERS = "Members: %d",
    LFG_INSIGHTS_SOCIAL = "Social: BNet %d / Friends %d / Guild %d",
    LFG_INSIGHTS_ZONE = "Zone: %s",
    LFG_INSIGHTS_PLAYSTYLE = "Playstyle: %s",
    LFG_INSIGHTS_PLAYER_LEVEL = "Player level: %d",
    LFG_INSIGHTS_SUGGESTED_LEVEL = "Suggested level: %s",
    LFG_INSIGHTS_ACTIVITY = "Activity: %s",
    LFG_INSIGHTS_CLASSES = "Classes",
    LFG_INSIGHTS_SHIFT = "Hold Shift for class breakdown",
    LFG_STATS_FMT = "Visible LFG rows: %d, marked: %d, friends: %d, guild: %d",
    LFG_STATS_NO_RESULTS = "No visible LFG search rows found.",
    ROLE_TANK = "tank",
    ROLE_HEALER = "healer",
    ROLE_DAMAGER = "DPS",
    LFG_ROLE_FIT_OK = "Your %s role fits: %d slot(s) open",
    LFG_ROLE_FIT_FULL = "Your %s role looks full",
    LFG_ADVISOR_STATS_FMT = "Visible rows: %d, role-fit: %d, role-full: %d",
    REALM_INSIGHTS_TITLE = "Realm hint",
    REALM_INSIGHTS_LEADER = "Leader realm: %s — %s",
    REALM_INSIGHTS_NOTE = "Realm hint is based on the public realm list. It is not an identity check.",
    LFG_CENSORED_TITLE = "Text hidden by the game",
    LFG_CENSORED_DETAIL = "Title and description are censored, so rules were not checked. Click the row to reveal it.",
    LFG_CENSORED_DETAIL_FOREVER = "Title and description are censored, so rules were not checked.",
    LFG_CENSORED_SHORT = "censored",
    LFG_CENSORED_ENTRY = "Your listing is censored. Open the group finder to edit or keep it.",
    LFG_CENSORED_STATS = "Censored rows: %d",
    APPLICANT_TOOLTIP_SUPPLEMENT = "extra",
    APPLICANT_TOOLTIP_PARTY = "Party: T %d / H %d / DPS %d • members %d/%d",
    APPLICANT_TOOLTIP_LEAVER = "⚠ Leaver warning: %d",
    APPLICANT_CONTEXT_COLUMN = "GG",
    APPLICANT_CONTEXT_COLUMN_TOOLTIP = "Current dungeon key / raid progress",

    APPLICANT_DUMP_HEADER = "Applicant details: %d application(s)",
    APPLICANT_DUMP_APP = "application %s | status=%s members=%s note=%s",
    APPLICANT_DUMP_APP_MISSING = "application %s | details unavailable",
    APPLICANT_DUMP_MEMBER = "  %s. %s | %s | ilvl %s | M+ %s | key %s | GG %s | leaver %s",
    APPLICANT_DUMP_MEMBER_MISSING = "  %s. member details unavailable",
    DUMP_PROTECTED = "<unavailable>",
    DUMP_TABLE = "<details>",
    DUMP_TRUE = "true",
    DUMP_FALSE = "false",
    DUMP_NIL = "—",
    APPLICATION_STATUS_APPLIED = "applied",
    APPLICATION_STATUS_INVITED = "invited",
    APPLICATION_STATUS_INVITEACCEPTED = "invite accepted",
    APPLICATION_STATUS_INVITEDECLINED = "invite declined",
    APPLICATION_STATUS_CANCELLED = "cancelled",
    APPLICATION_STATUS_DECLINED = "declined",
    APPLICATION_STATUS_DECLINED_FULL = "declined: group full",
    APPLICATION_STATUS_TIMEDOUT = "timed out",
    APPLICANT_MEMBER_LEVEL = "lvl %d",
    APPLICANT_MEMBER_ILVL = "ilvl %.0f",
    APPLICANT_MEMBER_PVP_ILVL = "PvP %.0f",
    APPLICANT_MEMBER_SCORE = "M+ %.0f",
    APPLICANT_MEMBER_HONOR = "honor %d",
    APPLICANT_MEMBER_RACE = "raceID %d",
    APPLICANT_MEMBER_RELATION = "relation %s",
    APPLICANT_MEMBER_FACTION = "%s",
    APPLICANT_MEMBER_LEAVER = "leaver warning",
    APPLICANT_MEMBER_LEAVER_SHORT = "⚠ leaver",
    ROLE_NONE = "no role",
    APPLICANT_STATS_FMT = "Visible applications: %d, members: %d, T %d / H %d / DPS %d, leavers: %d, best ilvl: %.0f, best M+: %.0f",
    APPLICANT_STATS_NO_ROWS = "No visible applicant rows found.",
    CMD_USAGE_LANG = "Usage: /gglang auto | en | uk",
    CMD_LANGUAGE_SET = "Language set to: %s. Reloading UI...",
    CMD_NO_MARKED_REMOVE = "No marked players found for removal.",
    CMD_SCAN_COMPLETE = "Scan complete. Marked group players: %d",
    CMD_STATE_TITLE = "== GroupGuard LFG /ggstate ==",
    CMD_DEBUG_TITLE = "== GroupGuard LFG status ==",
    CMD_YES = "yes",
    CMD_NO = "no",
    CMD_LOADED = "loaded",
    CMD_NOT_LOADED = "not loaded",
    CMD_NIL = "nil",
    CMD_VERSION = "Version: %s - %s",
    CMD_IS_IN_INSTANCE = "Instance: %s %s",
    CMD_GET_INSTANCE_INFO = "Instance info: %s %s",
    CMD_DB_RESTRICTED = "Restrictions: BG disabled %s / arena disabled %s",
    CMD_DB_BEHAVIOR = "Behavior: party %s / raid %s / auto-leave %s / auto-decline %s",
    CMD_SOCIAL_STATE = "Social: ignore friends %s / ignore guild %s / mark friends %s / mark guild %s",
    CMD_RAID_ASSIST_STATE = "Raid Assist: enabled %s / officers %s / ranks %s",
    CMD_GROUP_OFFENDERS = "Marked in group: %d / can remove: %s",
    CMD_LOCKOUT_ACTIVE = "Instance lockout: %s",
    CMD_RESTRICTED_NOW = "Restricted zone: %s",
    CMD_DISABLED_NOW = "Addon paused here: %s",
    CMD_LFG_FRAME_STATE = "%s: %s",
    CMD_BUTTON_COUNT = "%s rows: %s",
    CMD_APPLICANTS_COUNT = "Applicants: %d",
    CMD_FIRST_APPLICANT = "First application: %s members: %s",
    PUG_PRINT_ROW = "%d. %s • %s • %s • iLvl %s • %s",
    RAID_MANAGER_PUG_BUTTON = "PUG List",
    RAID_MANAGER_PUG_TOOLTIP = "Show raid members outside your guild and direct friends.",
    RAID_MANAGER_LOOT_BUTTON = "Loot",
    RAID_MANAGER_LOOT_TOOLTIP = "Open the loot history window, the same as /loot.",
  },
  ukUA = {
    UI_LANG_AUTO = "Мова клієнта гри",
    UI_LANG_EN = "Англійська",
    UI_LANG_UK = "Українська",
    MARKED = "ПОЗНАЧЕНО",
    AUTO_DECLINED = "АВТО-ВІДХИЛЕНО",
    TEST = "ТЕСТ",
    DEFAULT_DETAIL = "Перевір правила або склад групи.",
    LFG_AUTO_TITLE = "Авто-відхилено: %d",
    LFG_MARKED_RULES = "Позначено правилами LFG",
    LFG_AUTO_DETAIL = "Авто-відхилення увімкнено. Ручна кнопка лишається доступною, якщо щось залишиться.",
    TEST_ALERT_TITLE = "Тест сповіщення",
    TEST_ALERT_DETAIL = "Компактна панель, кнопка закриття та fade-out.",
    CONFIRM_LEAVE = "Виявлено збіг за правилами. Вийти з групи?",
    CONFIRM_LEAVE_PARTY = "Виявлено збіг за правилами. Вийти з групи?",
    CONFIRM_LEAVE_RAID = "Виявлено збіг за правилами. Вийти з рейду?",
    NONE_SELECTED = "Не вибрано",
    DETECTED_MATCH = "Виявлено збіг",
    REASON_LANGUAGE = "Мовна фраза: %s",
    REASON_SCRIPT = "Скрипт: %s",
    REASON_RULE = "Правило: %s",
    LABEL_COMMENT = "Коментар",
    LABEL_NAME = "Ім'я",
    LABEL_MEMBER = "Учасник",
    LABEL_TITLE = "Назва",
    LABEL_LEADER = "Лідер",
    LABEL_VOICE = "Голосовий чат",
    LABEL_FRIEND = "друг",
    LABEL_GUILD = "гільдія",
    LABEL_MARKED = "позначено",
    TOOLTIP_FRIEND_GROUP = "GroupGuard LFG — друг у складі",
    TOOLTIP_GUILD_GROUP = "GroupGuard LFG — гільдія у складі",
    TOOLTIP_FRIEND_APP = "GroupGuard LFG — друг у заявці",
    TOOLTIP_GUILD_APP = "GroupGuard LFG — гільдія у заявці",
    TOOLTIP_MARKED = "Позначено GroupGuard",
    LFG_DECLINE_BUTTON = "Відхилити LFG-заявки",
    LFG_DECLINE_BUTTON_FMT = "Відхилити LFG-заявки (%d)",
    LFG_FILTERS = "Фільтри",
    LFG_FILTERS_TITLE = "Фільтри GroupGuard",
    LFG_FILTERS_GROUP_TITLE = "Підземелля — склад групи",
    LFG_FILTERS_GROUP_HELP = "Вибрані «потрібні» та «вже є» ролі поєднуються через І.",
    LFG_FILTERS_GROUP_HELP_RETAIL = "Застосовується через меню «Фільтр» підземель Blizzard під час наступного пошуку. Мають виконуватися всі вибрані умови.",
    LFG_FILTERS_PLAYER_RETAIL_UNAVAILABLE = "Фільтри гравців недоступні на Retail: фільтр підземель Blizzard підтримує лише ролі групи.",
    LFG_FILTERS_NEXT_SEARCH = "Діє з наступного пошуку.",
    LFG_FILTERS_GROUP_HELP_FOREVER = "Групи фільтруються окремо. Усі вибрані умови мають виконуватися.",
    LFG_FILTERS_NEEDS = "Потрібні",
    LFG_FILTERS_HAS = "Вже є",
    LFG_FILTERS_PLAYER_TITLE = "Гравці — клас, роль і рівень",
    LFG_FILTERS_PLAYER_HELP = "Показувати одиночних гравців, що відповідають класу, ролі та діапазону рівнів.",
    LFG_FILTERS_PLAYER_HELP_FOREVER = "Лише соло-гравці. Фільтри груп на них не впливають.",
    LFG_FILTERS_CLASSES = "Класи",
    LFG_FILTERS_ROLES = "Ролі",
    LFG_FILTERS_LEVEL = "Рівень",
    LFG_FILTERS_LEVEL_MIN = "Мін",
    LFG_FILTERS_LEVEL_MAX = "Макс",
    LFG_FILTERS_SOCIAL_FIRST = "Друзі та гільдія першими",
    LFG_FILTERS_PRESETS = "Мої фільтри",
    LFG_FILTERS_PRESET_NAME = "Назва пресету",
    LFG_FILTERS_PRESET_SAVE = "Зберегти",
    LFG_FILTERS_PRESET_EMPTY = "Немає збережених фільтрів",
    LFG_FILTERS_PRESET_LIMIT = "Можна зберегти до %d фільтрів.",
    LFG_FILTERS_RESET = "Скинути",
    LFG_FILTERS_ACTIVE = "Власні фільтри активні",
    LFG_FILTERS_INACTIVE = "Власні фільтри не задані",
    LFG_FILTERS_NO_SPACE = "Пересуньте пошук груп або закрийте інше вікно, щоб звільнити місце для фільтрів.",
    LFG_FILTERS_UNAVAILABLE = "Цей фільтр недоступний у цьому клієнті.",
    LFG_FILTERS_RENDER_FAILED = "Не вдалося оновити відфільтрований список.",
    LFG_FILTERS_NO_MATCHES = "Немає оголошень за вибраними фільтрами.",
    LFG_FILTERS_DATA_UNAVAILABLE = "Дані оголошень тимчасово недоступні. Очікуємо оновлення від клієнта.",
    LFG_FILTERS_COUNT = "Фільтри: %d · %d/%d",
    LFG_FILTERS_WAITING_COUNT = "Очікуємо дані: %d",
    LFG_FILTER_TANK = "Танк",
    LFG_FILTER_HEALER = "Хілер",
    LFG_FILTER_DAMAGE = "Боєць",
    LFG_DECLINED_PRINT = "Відхилено LFG-заявки: %d",
    LFG_DECLINE_FAILED_PRINT = "Не вдалося відхилити LFG-заявки: %d",
    KICK_BUTTON = "Прибрати з групи",
    KICK_BUTTON_FMT = "Прибрати з групи (%d)",
    LEAVE_GROUP_BUTTON = "Покинути групу",
    LEAVE_PARTY_BUTTON = "Покинути групу",
    LEAVE_RAID_BUTTON = "Покинути рейд",
    IN_COMBAT_KICK_QUEUE = "Ви в бою — кик відкладено.",
    NO_REMOVE_RIGHTS = "Немає прав для видалення гравців.",
    ALREADY_NOT_IN_GROUP = "%s вже не в групі.",
    RIGHTS_LOST = "Втрачено права під час операції.",
    REMOVE_FAILED = "Не вдалося видалити %s. Помилка: %s",
    STILL_IN_GROUP = "%s все ще в групі після спроби.",
    REMOVED_FROM_GROUP = "%s видалено з групи.",
    NO_QUEUE_RIGHTS = "Немає прав для виконання черги.",
    COMBAT_KICK_AFTER = "Ви в бою — кик буде після бою.",
    NO_REMOVE_PERMISSION = "Немає прав для видалення.",
    REMOVE_ERROR = "Помилка при видаленні %s: %s",
    STILL_IN_GROUP_SHORT = "%s все ще в групі.",
    REMOVED_SHORT = "%s видалено.",
    RAID_ASSIST_GRANTED = "Помічник рейду видано: %s",
    STARTUP_QUIET = "Тихий запуск",
    PUG_WINDOW_TITLE = "GroupGuard LFG — список пугів",
    PUG_WINDOW_NOTE = "Пуг — гравець у рейді не з твоєї гільдії та не з прямих друзів персонажа або Battle.net.",
    PUG_COUNT_FMT = "Пуги: %d / %d",
    PUG_RAID_ONLY = "Зайди в рейд, щоб перевірити пугів.",
    PUG_EMPTY = "Пугів не знайдено. Усі учасники — з гільдії або прямі друзі.",
    PUG_COL_NAME = "Ім'я",
    PUG_COL_CLASS = "Клас",
    PUG_COL_ROLE = "Роль",
    PUG_COL_ILVL = "iLvl",
    PUG_COL_GUILD = "Гільдія",
    PUG_COL_GROUP = "Гр",
    PUG_REFRESH = "Оновити",
    PUG_PRINT = "В чат",
    PUG_KICK = "Кик",
    PUG_KICK_TOOLTIP = "Прибрати цього пуга з рейду",
    PUG_KICKING_FMT = "Прибираю %s з рейду...",
    REMOVING_FROM_GROUP = "Прибираю позначених гравців із групи...",
    LEAVING_GROUP = "Покидаю поточну групу...",
    REMOVE_QUEUE_COMBAT = "Видалення відкладено до кінця бою.",
    REMOVE_QUEUE_RESTRICTED = "Видалення відкладено: діють обмеження Blizzard для аддонів (%s). Запусти його знову, коли вони закінчаться.",
    ACTION_RESTRICTED_FMT = "Дія недоступна, поки діють обмеження Blizzard для аддонів (%s).",
    ACTION_RESTRICTION_COMBAT = "бій",
    ACTION_RESTRICTION_ENCOUNTER = "бій з босом",
    ACTION_RESTRICTION_CHALLENGEMODE = "активний ключ Міфічного+",
    ACTION_RESTRICTION_PVPMATCH = "PvP-матч",
    ACTION_RESTRICTION_MAP = "зона з обмеженнями",
    REMOVE_QUEUE_NEEDS_CLICK = "Черга видалення готова. Використай /ggremove або /gg queue після бою, щоб виконати її своєю дією.",
    GROUP_REMOVE_SUMMARY = "Видалення з групи: %d видалено, %d помилок, %d пропущено. Якщо є помилки — перевір права рейду та стан бою.",
    GROUP_REMOVE_DONE = "Позначених гравців прибрано.",
    GROUP_REMOVE_FAILED = "Частину гравців не вдалося прибрати.",
    LFG_DECLINE_SUMMARY = "LFG-відхилення: %d відхилено, %d помилок.",
    LFG_DECLINE_DONE = "LFG-заявки відхилено.",
    LFG_DECLINE_PARTIAL = "Частину LFG-заявок не вдалося відхилити.",
    LFG_INSIGHTS_TITLE = "GroupGuard LFG деталі",
    LFG_INSIGHTS_CREATED = "Створено: %s тому",
    LFG_INSIGHTS_COMP = "Склад: T %d / H %d / DPS %d",
    LFG_INSIGHTS_MEMBERS = "Учасників: %d",
    LFG_INSIGHTS_SOCIAL = "Соціальне: BNet %d / друзі %d / гільдія %d",
    LFG_INSIGHTS_ZONE = "Зона: %s",
    LFG_INSIGHTS_PLAYSTYLE = "Стиль гри: %s",
    LFG_INSIGHTS_PLAYER_LEVEL = "Рівень гравця: %d",
    LFG_INSIGHTS_SUGGESTED_LEVEL = "Рекомендований рівень: %s",
    LFG_INSIGHTS_ACTIVITY = "Активність: %s",
    LFG_INSIGHTS_CLASSES = "Класи",
    LFG_INSIGHTS_SHIFT = "Утримуй Shift для розбивки класів",
    LFG_STATS_FMT = "Видимі LFG-рядки: %d, позначено: %d, друзі: %d, гільдія: %d",
    LFG_STATS_NO_RESULTS = "Видимих LFG-рядків пошуку не знайдено.",
    ROLE_TANK = "танк",
    ROLE_HEALER = "хіл",
    ROLE_DAMAGER = "ДД",
    LFG_ROLE_FIT_OK = "Твоя роль %s підходить: відкрито слотів %d",
    LFG_ROLE_FIT_FULL = "Твоя роль %s схожа на заповнену",
    LFG_ADVISOR_STATS_FMT = "Видимі рядки: %d, роль підходить: %d, роль заповнена: %d",
    REALM_INSIGHTS_TITLE = "Підказка реалму",
    REALM_INSIGHTS_LEADER = "Реалм лідера: %s — %s",
    REALM_INSIGHTS_NOTE = "Підказка реалму базується на публічному списку реалмів. Це не перевірка особистості.",
    LFG_CENSORED_TITLE = "Текст приховано грою",
    LFG_CENSORED_DETAIL = "Назву й опис зацензуровано, тому правила не перевірялися. Клікни рядок, щоб показати текст.",
    LFG_CENSORED_DETAIL_FOREVER = "Назву й опис зацензуровано, тому правила не перевірялися.",
    LFG_CENSORED_SHORT = "цензура",
    LFG_CENSORED_ENTRY = "Твоє оголошення зацензуровано. Відкрий пошук груп, щоб змінити або лишити його.",
    LFG_CENSORED_STATS = "Зацензурованих рядків: %d",
    APPLICANT_TOOLTIP_SUPPLEMENT = "додатково",
    APPLICANT_TOOLTIP_PARTY = "Паті: T %d / H %d / DPS %d • учасники %d/%d",
    APPLICANT_TOOLTIP_LEAVER = "⚠ Попередження leaver: %d",
    APPLICANT_CONTEXT_COLUMN = "GG",
    APPLICANT_CONTEXT_COLUMN_TOOLTIP = "Поточний ключ підземелля / прогрес рейду",

    APPLICANT_DUMP_HEADER = "Деталі заявок: %d",
    APPLICANT_DUMP_APP = "заявка %s | статус=%s учасників=%s нотатка=%s",
    APPLICANT_DUMP_APP_MISSING = "заявка %s | деталі недоступні",
    APPLICANT_DUMP_MEMBER = "  %s. %s | %s | ilvl %s | M+ %s | ключ %s | GG %s | leaver %s",
    APPLICANT_DUMP_MEMBER_MISSING = "  %s. деталі учасника недоступні",
    DUMP_PROTECTED = "<недоступно>",
    DUMP_TABLE = "<деталі>",
    DUMP_TRUE = "так",
    DUMP_FALSE = "ні",
    DUMP_NIL = "—",
    APPLICATION_STATUS_APPLIED = "подано",
    APPLICATION_STATUS_INVITED = "запрошено",
    APPLICATION_STATUS_INVITEACCEPTED = "запрошення прийнято",
    APPLICATION_STATUS_INVITEDECLINED = "запрошення відхилено",
    APPLICATION_STATUS_CANCELLED = "скасовано",
    APPLICATION_STATUS_DECLINED = "відхилено",
    APPLICATION_STATUS_DECLINED_FULL = "відхилено: група повна",
    APPLICATION_STATUS_TIMEDOUT = "час вийшов",
    APPLICANT_MEMBER_LEVEL = "рів. %d",
    APPLICANT_MEMBER_ILVL = "ilvl %.0f",
    APPLICANT_MEMBER_PVP_ILVL = "PvP %.0f",
    APPLICANT_MEMBER_SCORE = "M+ %.0f",
    APPLICANT_MEMBER_HONOR = "honor %d",
    APPLICANT_MEMBER_RACE = "raceID %d",
    APPLICANT_MEMBER_RELATION = "зв'язок %s",
    APPLICANT_MEMBER_FACTION = "%s",
    APPLICANT_MEMBER_LEAVER = "попередження leaver",
    APPLICANT_MEMBER_LEAVER_SHORT = "⚠ leaver",
    ROLE_NONE = "без ролі",
    APPLICANT_STATS_FMT = "Видимі заявки: %d, учасників: %d, T %d / H %d / DPS %d, leavers: %d, найкращий ilvl: %.0f, найкращий M+: %.0f",
    APPLICANT_STATS_NO_ROWS = "Видимих рядків заявок не знайдено.",
    CMD_USAGE_LANG = "Використання: /gglang auto | en | uk",
    CMD_LANGUAGE_SET = "Мову змінено на: %s. Перезавантажую UI...",
    CMD_NO_MARKED_REMOVE = "Позначених гравців для видалення не знайдено.",
    CMD_SCAN_COMPLETE = "Сканування завершено. Позначено гравців у групі: %d",
    CMD_STATE_TITLE = "== GroupGuard LFG /ggstate ==",
    CMD_DEBUG_TITLE = "== GroupGuard LFG status ==",
    CMD_YES = "так",
    CMD_NO = "ні",
    CMD_LOADED = "завантажено",
    CMD_NOT_LOADED = "не завантажено",
    CMD_NIL = "nil",
    CMD_VERSION = "Версія: %s - %s",
    CMD_IS_IN_INSTANCE = "Інстанс: %s %s",
    CMD_GET_INSTANCE_INFO = "Дані інстансу: %s %s",
    CMD_DB_RESTRICTED = "Обмеження: BG вимкнено %s / арена вимкнено %s",
    CMD_DB_BEHAVIOR = "Поведінка: party %s / raid %s / авто-вихід %s / авто-відхилення %s",
    CMD_SOCIAL_STATE = "Соціальне: ігнор друзів %s / ігнор гільдії %s / позначати друзів %s / позначати гільдію %s",
    CMD_RAID_ASSIST_STATE = "Raid Assist: увімкнено %s / офіцери %s / ранги %s",
    CMD_GROUP_OFFENDERS = "Позначені в групі: %d / можна видаляти: %s",
    CMD_LOCKOUT_ACTIVE = "Інстанс-обмеження: %s",
    CMD_RESTRICTED_NOW = "Обмежена зона: %s",
    CMD_DISABLED_NOW = "Аддон тут на паузі: %s",
    CMD_LFG_FRAME_STATE = "%s: %s",
    CMD_BUTTON_COUNT = "%s рядків: %s",
    CMD_APPLICANTS_COUNT = "Заявок: %d",
    CMD_FIRST_APPLICANT = "Перша заявка: %s учасників: %s",
    PUG_PRINT_ROW = "%d. %s • %s • %s • iLvl %s • %s",
    RAID_MANAGER_PUG_BUTTON = "Пуги",
    RAID_MANAGER_PUG_TOOLTIP = "Показати учасників рейду не з гільдії та не з друзів.",
    RAID_MANAGER_LOOT_BUTTON = "Здобич",
    RAID_MANAGER_LOOT_TOOLTIP = "Відкрити вікно історії здобичі, як команда /loot.",
  },
}

function addon:GetUILanguage()
  local lang = self.db and self.db.ui_language or "auto"
  if lang == "enUS" or lang == "ukUA" then return lang end
  local client = (GetLocale and GetLocale()) or "enUS"
  if client == "ukUA" or client == "uk" then return "ukUA" end
  return "enUS"
end

function addon:Tr(key, ...)
  -- PERF: Tr runs per row, per tooltip line and per flag reason.  Resolving
  -- the language and the L10N table on every call was pure overhead; both are
  -- cached and invalidated by SetUILanguage.
  local tableForLang = self._trTable
  if tableForLang == nil then
    local lang = self:GetUILanguage()
    tableForLang = self.L10N and (self.L10N[lang] or self.L10N.enUS) or false
    self._trLang, self._trTable = lang, tableForLang
  end
  local text = tableForLang and tableForLang[key]
  if text == nil and self.L10N and self.L10N.enUS then text = self.L10N.enUS[key] end
  if text == nil then text = tostring(key) end
  if select("#", ...) > 0 then
    local ok, formatted = pcall(string.format, text, ...)
    if ok then return formatted end
  end
  return text
end

function addon:DefaultLFGButtonText()
  return self:Tr("LFG_DECLINE_BUTTON_FMT")
end

function addon:SetUILanguage(lang)
  if not self.db then self:EnsureDB() end
  if lang ~= "auto" and lang ~= "enUS" and lang ~= "ukUA" then lang = "auto" end
  local oldDefaultEN = self.L10N and self.L10N.enUS and self.L10N.enUS.LFG_DECLINE_BUTTON_FMT
  local oldDefaultUK = self.L10N and self.L10N.ukUA and self.L10N.ukUA.LFG_DECLINE_BUTTON_FMT
  local oldValue = self.db.lfg_button_text
  self.db.ui_language = lang
  self._trLang, self._trTable = nil, nil
  if self.ClearRuleMemo then self:ClearRuleMemo() end
  if oldValue == nil or oldValue == "" or oldValue == oldDefaultEN or oldValue == oldDefaultUK or oldValue == "Відхилити позначені (%d)" then
    self.db.lfg_button_text = self:DefaultLFGButtonText()
  end
end

-- Етап 1: доповнити профіль значеннями за замовчуванням і полагодити типи.
-- Рядок замість числа у SavedVariables (ручне редагування, старий профіль)
-- раніше кидав помилку порівняння в EnsureDB, і аддон не запускався зовсім.
local function CopyDefaults(src, dst)
  if type(dst) ~= "table" then dst = {} end
  for k, v in pairs(src) do
    local current = dst[k]
    if type(v) == "table" then
      dst[k] = CopyDefaults(v, current)
    elseif current == nil then
      dst[k] = v
    elseif type(current) ~= type(v) then
      -- Зберегти вибір користувача, якщо його можна перетворити без втрат.
      if type(v) == "number" then
        dst[k] = tonumber(current) or v
      elseif type(v) == "string" and type(current) == "number" then
        dst[k] = tostring(current)
      else
        dst[k] = v
      end
    end
  end
  return dst
end

function addon:EnsureDB()
  _G.GroupGuardLFGDB = CopyDefaults(self.DEFAULTS, _G.GroupGuardLFGDB)
  self.db = _G.GroupGuardLFGDB
  -- Етап 2: міграції старих значень і межі діапазонів.
  if self.db.ui_language == nil then self.db.ui_language = "auto" end
  if self.db.startup_silent_seconds == nil then self.db.startup_silent_seconds = 3.0 end
  if self.db.suppress_action_spam == nil then self.db.suppress_action_spam = true end
  if type(self.db.sound_file) == "string" and (
      self.db.sound_file:find("pig_burp%.ogg") or self.db.sound_file:find("burp%.ogg")) then
    self.db.sound_file = WARN_SOUND
  end
  self.db.sound_presets = { WARN_SOUND }
  if self.db.banner_hold_time == nil or self.db.banner_hold_time == 5 then self.db.banner_hold_time = 10 end
  if self.db.alert_sound_cooldown == nil or self.db.alert_sound_cooldown == 1.25 then self.db.alert_sound_cooldown = 10 end
  if self.db.alert_flash_cooldown == nil or self.db.alert_flash_cooldown == 0.75 then self.db.alert_flash_cooldown = 10 end
  if self.db.frame_markers_enabled == nil then self.db.frame_markers_enabled = true end
  if self.db.frame_marker_size == nil then self.db.frame_marker_size = 1 end
  if self.db.social_ignore_friends == nil then self.db.social_ignore_friends = true end
  if self.db.social_ignore_guild == nil then self.db.social_ignore_guild = true end
  if self.db.social_mark_friends == nil then self.db.social_mark_friends = true end
  if self.db.social_mark_guild == nil then self.db.social_mark_guild = true end
  if self.db.social_mark_lfg == nil then self.db.social_mark_lfg = true end
  if self.db.raid_assist_enabled == nil then self.db.raid_assist_enabled = true end
  if self.db.raid_assist_guild_officers == nil then self.db.raid_assist_guild_officers = true end
  if self.db.raid_assist_officer_rank_max == nil then self.db.raid_assist_officer_rank_max = 2 end
  if self.db.raid_assist_officer_keywords == nil then self.db.raid_assist_officer_keywords = "Офіцер, офіцер, Officer, officer, Шинкар, шинкар, Raid Leader, raid leader, raidlead, raid lead, RL, rl" end
  if self.db.raid_assist_selected_ranks == nil then self.db.raid_assist_selected_ranks = "" end
  if self.db.raid_assist_manual_names == nil then self.db.raid_assist_manual_names = "" end
  if self.db.raid_assist_notify == nil then self.db.raid_assist_notify = true end
  if self.db.raid_manager_pug_button == nil then self.db.raid_manager_pug_button = true end
  if self.db.raid_manager_loot_button == nil then self.db.raid_manager_loot_button = true end
  if self.db.raid_release_lock_seconds == nil then self.db.raid_release_lock_seconds = 15 end
  self.db.raid_release_lock_seconds = tonumber(self.db.raid_release_lock_seconds) or 15
  if self.db.raid_release_lock_seconds < 0 then self.db.raid_release_lock_seconds = 0 end
  if self.db.raid_release_lock_seconds > 120 then self.db.raid_release_lock_seconds = 120 end
  if self.db.scan_debounce == nil or self.db.scan_debounce < 0.04 then self.db.scan_debounce = 0.05 end
  if self.db.lfg_debounce == nil or self.db.lfg_debounce < 0.06 then self.db.lfg_debounce = 0.08 end
  if self.db.lfg_tooltip_details == nil then self.db.lfg_tooltip_details = true end
  if self.db.lfg_role_fit_hints == nil then self.db.lfg_role_fit_hints = true end
  if self.db.lfg_mute_applicant_ping == nil then self.db.lfg_mute_applicant_ping = true end
  if self.db.lfg_filters_enabled == nil then self.db.lfg_filters_enabled = true end
  if self.db.lfg_filter_panel_open == nil then self.db.lfg_filter_panel_open = false end
  if type(self.db.lfg_filter_group_roles) ~= "table" then self.db.lfg_filter_group_roles = { TANK = false, HEALER = false, DAMAGER = false } end
  if type(self.db.lfg_filter_group_has_roles) ~= "table" then self.db.lfg_filter_group_has_roles = { TANK = false, HEALER = false, DAMAGER = false } end
  if type(self.db.lfg_filter_player_roles) ~= "table" then self.db.lfg_filter_player_roles = { TANK = false, HEALER = false, DAMAGER = false } end
  if type(self.db.lfg_filter_player_classes) ~= "table" then self.db.lfg_filter_player_classes = {} end
  self.db.lfg_filter_player_min_level = tonumber(self.db.lfg_filter_player_min_level) or 0
  self.db.lfg_filter_player_max_level = tonumber(self.db.lfg_filter_player_max_level) or 0
  if self.db.lfg_filter_player_min_level < 0 then self.db.lfg_filter_player_min_level = 0 end
  if self.db.lfg_filter_player_max_level < 0 then self.db.lfg_filter_player_max_level = 0 end
  if self.db.lfg_filter_player_min_level > 0 and self.db.lfg_filter_player_max_level > 0
      and self.db.lfg_filter_player_min_level > self.db.lfg_filter_player_max_level then
    self.db.lfg_filter_player_min_level, self.db.lfg_filter_player_max_level = self.db.lfg_filter_player_max_level, self.db.lfg_filter_player_min_level
  end
  if self.db.lfg_filter_social_priority == nil then self.db.lfg_filter_social_priority = true end
  if type(self.db.lfg_filter_presets) ~= "table" then self.db.lfg_filter_presets = {} end
  if self.db.realm_insights == nil then self.db.realm_insights = true end
  if self.db.realm_badges == nil then self.db.realm_badges = true end
  if self.db.realm_same_locale_only == nil then self.db.realm_same_locale_only = true end
  -- Deprecated row-level applicant decorations were removed in 4.2.11.
  self.db.applicant_summary_chips = nil
  self.db.applicant_cards_enabled = nil
  if self.db.applicant_summary_tooltips == nil then self.db.applicant_summary_tooltips = true end
  if self.db.applicant_context_progress == nil then self.db.applicant_context_progress = true end
  if self.db.applicant_auto_refresh_done == nil then self.db.applicant_auto_refresh_done = true end
  if self.db.lfg_button_text == "Decline LFG applications (%d)" or self.db.lfg_button_text == "Відхилити позначені (%d)" or self.db.lfg_button_text == "Відхилити LFG-заявки (%d)" then self.db.lfg_button_text = self:DefaultLFGButtonText() end
  -- Етап 3: перебудувати похідні кеші вже з коректного профілю.
  self:RebuildCaches()
end

