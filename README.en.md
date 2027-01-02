# GroupGuard LFG

[Українська](README.md) · **English**

A World of Warcraft addon for running groups and raids. It marks unwanted players, friends and guild members in the group finder, filters listings, lists PUGs in your raid and assigns raid assistants.

[CurseForge](https://www.curseforge.com/wow/addons/group-guard-lfg) · [Changelog (mostly Ukrainian)](CHANGELOG.md) · [Report a bug](https://github.com/LihvoDruida/GroupGuardLFG/issues)

## Supported clients

| Client | Interface | What is available |
|---|---|---|
| Retail 12.x | 120007, 120100, 120105, 120107 | Everything, including applicant management |
| WoW Forever | 16001 | Search, filters, search languages, raid tools; no applicant management |

Classic Era, Season of Discovery and other Classic clients are not declared as supported.

## Features

- **Rules.** Mark players by name or guild, or by parts of them, and optionally by the script used in names.
- **Group finder.** Red for rule matches, blue for friends, green for guild members. The tooltip gives the reason and details.
- **Filters.** Roles needed and roles present; on Forever also player class, role and level, search languages and saved presets.
- **Applications (Retail).** Decline marked ones by hand or automatically, plus a GG column with key level or raid progress.
- **Party and raid.** A banner with Remove and Leave buttons, markers on unit frames, and a removal queue for after combat.
- **PUG window.** Raid members outside your guild and friends, with class, role, item level, guild and group.
- **Raid assistant.** Automatic promotion for chosen guild ranks and names.
- **Raid safety.** Release Spirit is covered for the first seconds after death.

The addon stays quiet during combat, boss encounters and active keys, then refreshes once. It is off in battlegrounds and arenas by default.

## Installation

1. Install it with the CurseForge app, or unpack an archive from [releases](https://github.com/LihvoDruida/GroupGuardLFG/releases) into `Interface/AddOns/GroupGuardLFG`.
2. Restart the game or type `/reload`.
3. Open the settings with `/gg` and add names or guilds on the Rules page. **A new profile has an empty list**, so nobody is marked by name until you do.

## Settings

Type `/gg`, or open Options → AddOns → GroupGuard LFG. Change the language on the General page or with `/gglang en`.

<img src="docs/settings/en/overview.png" width="700" alt="Settings in English: Overview">

<details>
<summary><b>1. General</b> — language, scope, actions on a match, Release Spirit safety</summary>

<img src="docs/settings/en/general.png" width="700" alt="Settings in English: 1. General">

</details>

<details>
<summary><b>2. LFG applications</b> — declining, highlights, tooltips, friends and guild</summary>

<img src="docs/settings/en/lfg.png" width="700" alt="Settings in English: 2. LFG applications">

</details>

<details>
<summary><b>3. Raid Assist</b> — who becomes raid assistant</summary>

<img src="docs/settings/en/raid-assist.png" width="700" alt="Settings in English: 3. Raid Assist">

</details>

<details>
<summary><b>4. Rules</b> — names, guilds, scripts</summary>

<img src="docs/settings/en/rules.png" width="700" alt="Settings in English: 4. Rules">

</details>

<details>
<summary><b>5. Notifications</b> — banner, sound, flash, markers</summary>

<img src="docs/settings/en/notifications.png" width="700" alt="Settings in English: 5. Notifications">

</details>

<details>
<summary><b>6. Compatibility</b> — other addons and refresh delays</summary>

<img src="docs/settings/en/compatibility.png" width="700" alt="Settings in English: 6. Compatibility">

</details>

> These are previews, not in-game screenshots. They are built from the settings code (Retail, default values): texts, order and sizes are real, while fonts and frame art differ in the game. Some options are absent on Forever.

## Commands

| Command | What it does |
|---|---|
| `/gg` | Settings |
| `/gglang uk` · `en` · `auto` | Interface language |
| `/ggpugs` | PUG window |
| `/ggscan` | Check the group now |
| `/ggremove` | Remove marked players or run the queue |
| `/ggapps` · `/ggapps dump` | Summary or full list of applications |
| `/gglfgstats` · `/ggadvisor` | Summary of visible listings: marks and role fit |
| `/gglanguages` | Language search diagnostics (Forever) |
| `/gg debug` · `/ggstate` · `/ggperf` · `/ggfilters` | Diagnostics for a bug report |

## Limits set by the game

- The game hides listing titles, descriptions and applicant notes from addons, so rules check only player and guild names.
- Players cannot be removed during combat, boss encounters or active keys. The addon queues them and you run the queue.
- Item levels of PUGs who did not apply to your listing come from inspecting them, at a pace set by the server.
- On Retail, role filters go through Blizzard's own dungeon filter and apply from the next search.

## Other addons

Premade Groups Filter, RaiderIO and Plumber are optional. Premade Groups Filter is only observed through safe hooks; RaiderIO data feeds the raid progress shown in the GG column.

## Development

```bash
bash tools/check_all.sh
```

```bash
node tools/settings_preview.js
```

The first command runs the checks (needs `lua5.1` and `pip install -r tools/requirements-ci.txt`); the second rebuilds the settings previews (needs Playwright). Project rules are in [guidelines.md](.github/guidelines.md).

## License

See [LICENSE](LICENSE). Parts of the Forever language search come from ForeverLFG: [LICENSE-ForeverLFG](LICENSE-ForeverLFG).
