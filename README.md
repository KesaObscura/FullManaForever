# Full Mana Forever – mana potion, five-second rule and mana regen addon for WoW Forever

[![Release](https://img.shields.io/github/v/release/KesaObscura/FullManaForever)](https://github.com/KesaObscura/FullManaForever/releases/latest)
[![CurseForge](https://img.shields.io/curseforge/dt/1717647?label=CurseForge)](https://www.curseforge.com/wow/addons/full-mana-forever)
[![License: MIT](https://img.shields.io/github/license/KesaObscura/FullManaForever)](LICENSE)

**Download:** [CurseForge](https://www.curseforge.com/wow/addons/full-mana-forever) (CurseForge app) · [latest release on GitHub](https://github.com/KesaObscura/FullManaForever/releases/latest)

An addon for **World of Warcraft: Forever** (WoW Forever, "Classic+", client 1.60.1, also the 1.60.2 test server) for healers
and every other mana user. It lights up your **mana potion**, Demonic/Dark Rune, mage mana gem,
mana item or **own mana spell** (Evocation, Innervate, Mana Tide Totem, Inner Focus, Life Tap,
Eureka!, Read Leyline, Dark Sacrifice) **the moment it is ready and fits into your missing mana**, so nothing
is wasted: drink on cooldown, stay near full mana, and never panic-chug at 5 %. A compact mana bar
shows the **five-second rule (5SR)**, your **live mana regen per second, also in combat**, and the
**time to full mana** while you drink.

![One fight: the cast cost on the bar, the five-second rule, time to full mana and the mana potion lighting up when it fits](docs/images/full-mana-forever-one-fight.gif)

*Also for WoW Forever: [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever) — time to die (TTD): about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.*

| Right potion for the missing mana | Live regen and five-second rule | Your mana spells |
|---|---|---|
| ![Several potions: the strongest one that will not overflow lights up](docs/images/right-mana-potion-for-missing-mana.png) | ![Regen colours: blue normal, green while drinking, red under Resurrection Sickness](docs/images/live-mana-regen-five-second-rule.png) | ![Evocation, Innervate, Eureka! and other mana spells](docs/images/own-mana-spells-evocation-innervate.png) |

| See it coming: grey with a countdown, then it lights up | Five-second rule: 5 to 1 at the casting regen, then the regen runs again |
|---|---|
| ![The mana potion shows up grey with a countdown, then lights up](docs/images/see-it-coming-mana-potion.gif) | ![A spell starts the five-second rule: gold strip and seconds at the casting regen, then the full regen again](docs/images/five-second-rule-live-regen.gif) |

## Built for WoW Forever's addon rules

Forever has its own rules for addons in combat.
Full Mana Forever is built for them: the right icon still lights up at the right moment.

The addon never uses an item for you. Put your potions on the action bar and press them
when the icon lights up.

## Features: mana potions, mana bar, five-second rule, mana regen

- One icon per cooldown group: mana potions, Demonic/Dark Rune, mage mana gems, other
  mana consumables, and use effects of equipped gear.
- **Right potion for the deficit**: with several potions in your bags the icon shows the
  strongest one that will not overflow.
- **When to light up** setting: *No waste* (default) waits until the whole potion fits;
  *Earlier, more often* uses the average restore (earlier, sometimes a small overflow);
  *Strongest only*.
- **Runes are safe**: shown only if you keep a set share of health after the rune
  (30 % by default) and enough to survive a rare critical hit of it.
- **Your mana spells**: Evocation, Innervate, Mana Tide Totem, Inner Focus, Life Tap and the
  racials Eureka! (gnome), Read Leyline (Skyborne) and Dark Sacrifice (undead priest): every ready spell gets its own icon
  when your mana is at or below its own threshold (sensible defaults per spell, set in the list
  below); Life Tap and Dark Sacrifice when their mana fits, and if you like only at or below a
  threshold of their own.
- **[Almanac Forever](https://www.curseforge.com/wow/addons/almanac-forever)**: the CurseForge app installs this data addon along with
  Full Mana Forever; items it knows and this addon does not yet appear in the item list, marked and
  switched off until you tick them. Full Mana Forever also works without it (for example when you
  install by hand).
- **Mana bar with markers**: a thick marker where an icon lights up, thin ones where a
  stronger potion becomes the best fit. Icons stand in the order they light up (highest
  threshold first), so lit icons never leave a gap. Icons in a row or a column, growing either way
  (to the left: they start at the bar's far end), bar on any side; color, thickness, length, icon size
  and spacing are adjustable (click a number to type it). For unit frame addons: *Markers
  only* (no fill, background or border: lay the markers and the five-second strip over your
  unit frame's mana bar), *Bar in its own place* (apart from the icons) and
  *Above other addons*. On a unit frame: *Style: Markers only*, unlock, *Bar in its own place*, drag the
  bar onto the unit frame's mana bar, match length and thickness, *Above other addons*.
- **Five-second rule and mana regen** on the bar: a gold strip (and the seconds, can be switched off) after a spell
  that costs mana, and the regen running right now ("14.8/s"), also in combat. The regen turns
  green when it is above your normal rate, red while Resurrection Sickness holds it down. Out of
  combat it also says how long until your mana is full ("full in ~27 s"). The
  mana numbers, the seconds and the regen also show without the bar, and each can be dragged anywhere ("Texts in their own place").
- **Mana text** like the game's status text: number, percentage or both, with its own switch
  and text size.
- **When to show**: solo / in a party / in a raid; *Out of combat*: everything, without icons (the
  bar stays) or nothing. *Fade the bar to* any opacity, *When it fades*: at full mana (back as soon
  as you spend mana), at full mana also in combat, or after a fight. *Show icons* off: only the bar.
- **See it coming**: icons already show in the last seconds of their cooldown (5 s by default,
  up to 120), grey and counting down like the action bar; at 0 only when ready.
- **Warn my group** (optional, off by default): "Low mana!" and "Out of mana!" to your group's chat, also
  in your own words.
- **"Drink" between fights** (optional): a hint beside the bar while your mana is at or below a share you set.
- **For new players**: a short note under the bar says at first what it is; it goes away when you open
  the settings, after 10 minutes or after a few fights.
- **Sound when your potion is ready again** (optional, off by default): three sounds of the addon's own.
- **Items and spells** (`/fmf items`): every supported item, on/off per item, add custom items;
  your class's mana spells with their threshold and, if you lack one, why (level, talent,
  trainer).
- **Settings** on four tabs (*Consumables*, *Bar & texts*, *Layout*, *Show & warn*); the settings
  and the item list can be 100 to 150 % large.
- **Profiles**: one shared set of settings or own settings per character; copy another
  character's settings, reset, delete old ones ("Profiles..." in the settings, `/fmf profile`).
- 9 languages: English, Deutsch, Español (EU and AL), Français, Русский, 한국어, Português,
  简体中文, 繁體中文. The addon follows your game language, or pick one in the settings.

Supported items and their restore values are in [`Data.lua`](Data.lua); they were checked
against the Wowhead Forever database (build 1.60.1) and the game's own item data (texts and the
shared potion cooldown). Dreamless Sleep Potions are off by default because they put you to
sleep for 12 seconds, Wildvine Potion because it may restore almost nothing.

## Looking for a mana tick or mp5 tracker in WoW Forever?

Forever's mana regen is continuous: there are no 2-second mana ticks, so classic mana tick
and mp5 trackers do not work there. Full Mana
Forever shows what counts in Forever instead: the five-second rule countdown after each spell
and the regen running right now, per second, in and out of combat.

## FAQ

- **Does it work in combat?** Yes, it was built and tested for combat in Forever.
- **Does it drink for me?** No. The icon tells you when; you press your potion button.
- **Does it work in WoW Classic Era, Hardcore or retail?** No. It is made for World of
  Warcraft: Forever (client 1.60.1 and the 1.60.2 test server) and its addon rules.
- **Why does the icon not light up at 90 % mana?** *No waste*: it waits until the whole potion
  fits into your missing mana. Switch *When to light up* to *Earlier, more often* to drink earlier.
- **Different settings per character?** Yes: Shared or an own profile per character, and copy
  another character's settings.
- **Missing a feature?** Ask in the CurseForge comments or open an issue here: requests are
  read, and features asked for there get built.

## Install

Recommended: install it from [CurseForge](https://www.curseforge.com/wow/addons/full-mana-forever) (the CurseForge app keeps it up to date).

Manual install: download a release zip and unpack it into
`<your WoW Forever client folder>/Interface/AddOns/`. The result must be
`Interface/AddOns/FullManaForever/FullManaForever.toc`. If you use GitHub's
"Download ZIP", rename the folder from `FullManaForever-main` to `FullManaForever`,
otherwise the game does not load it.

## Commands

| Command | Does |
|---|---|
| `/fmf` | open the settings (also in Options → AddOns and the addon menu at the minimap: left-click settings, right-click items and spells) |
| `/fmf items` | open the list of items and spells |
| `/fmf profile` | profile in use and characters with own settings; `/fmf profile shared` / `own` switches, `copy <name>` takes over another character's settings (first name and surname, or the first name alone when it is unique), `undo` takes back the last copy |
| `/fmf hold` | hold mana potions until the end of the next fight (grey "HOLD" icon); again releases them. Tip: put it in a macro |
| `/fmf unlock` / `/fmf lock` | move the icons |
| `/fmf test` | same as `/fmf unlock`: show everything that is switched on, to place the frame |
| `/fmf item <item ID> <max restore> [potion\|rune\|gem\|herb\|gear]` | add a custom item |
| `/fmf item clear` | remove all custom items |
| `/fmf probe` | print a status report for bug reports (also kept in the settings file, the last 3 runs) |
| `/fmf log on` / `/fmf log off` | record what the game reports (casts, regen, in a group also the group's casts) for a bug report; `/fmf log clear` empties it |
| `/fmf probe 5sr` | 30 seconds of casts and regen in the chat, for bug reports |
| `/fmf selftest` | tries every setting for a moment and lists any error (about 20 s; your settings come back at the end; needs a living character with mana), for bug reports |
| `/fmf news` | show the "what's new" window of this version again |
| `/fmf intro` | for testing: show the introduction again |
| `/fmf log chat` | test whether the addon may send addon messages to your group (an invisible addon message and one visible line "[Full Mana Forever] chat test" in the party or raid chat, also in combat); the answer goes into the log |
| `/fmf debug` | debug messages on/off |
| `/fmf reset` | reset the position |
| `/fmf reset size` | reset icon size, icon spacing, bar thickness, bar length and the text sizes on the bar |

## Bug reports

Please open an [issue](https://github.com/KesaObscura/FullManaForever/issues) with the output of `/fmf probe` (or, after a `/reload`, the file `WTF\Account\<account>\SavedVariables\FullManaForever.lua`, which keeps it), your class and level, what you
did and what you expected. Lua errors are easiest to read with BugGrabber + BugSack.

For problems with the five-second rule or the regen display: `/fmf log on`, play until it
happens, `/fmf log off`, `/reload`, then attach
`WTF\Account\<account>\SavedVariables\FullManaForever.lua`. The log holds class, level,
casts, mana costs and regen values, never other players' names. The same file also holds your
settings with the names and realms of your own characters (profiles): remove them before you
share the file, if you like.

## Development

Plain Lua 5.1, no libraries, no Blizzard templates. Files load in TOC order:
`Locale.lua` → `Data.lua` → `Regen.lua` → `Spells.lua` → `Profiles.lua` → `Skin.lua` → `Core.lua` → `Options.lua` →
`Library.lua` → `Diag.lua`.

Tests run outside the game against a small mock of the WoW API:

```
lua5.1 tests/run.lua
```

They cover the mana/cooldown logic, custom items, the UI windows, the locale tables
(every language has every key with the same placeholders) and a per-update performance
budget. The `tests` folder is not part of the release zip (see `.pkgmeta`).

**Translations**: all texts are in `Locale.lua`. Every language must have exactly the
keys of `enUS` with the same `%s`/`%d` placeholders; `tests/run.lua` checks that.

## More Forever addons

- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): time to die (TTD) for WoW Forever — about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.
- [VertiCrop](https://www.curseforge.com/wow/addons/verticrop): 9:16 crop frame with YouTube Shorts, TikTok and Instagram Reels safe zones in WoW, also on WoW Forever: lay out your UI for vertical video before you record.
- [Mooncloth Forever](https://www.curseforge.com/wow/addons/mooncloth-forever): Mooncloth cooldown reminder for WoW Forever: an icon with the tailor's name on any character when one of your tailors can make Mooncloth again.

## License

[MIT](LICENSE)
