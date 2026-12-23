**The right mana potion at the right moment — for World of Warcraft: Forever (WoW Forever, Classic+).**

A mana potion, rune, mana gem or your own mana spell (Evocation, Innervate, Mana Tide, ...) lights up the moment it is ready **and** fits into your missing mana, so you do not waste it. Plus a compact mana bar with the **five-second rule (5SR)**, your **live mana regen per second, also in combat**, the **time to full mana** (in a fight as an estimate) and **what your cast costs**. For healers and every other mana user: priests, druids, shamans, paladins, mages, warlocks and hunters.

![One fight: the cast cost on the bar, the five-second rule, time to full mana and the mana potion lighting up when it fits](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/full-mana-forever-one-fight.gif)

**New in 1.1.4:** time to full mana counts that Spirit Tap, Evocation, Innervate or a drink ends; with two mana trinkets the strongest one that is ready and fits lights up; clearer status lines in the settings. **1.1.3:** new players see at first a short note under the mana bar that says what it is; the frame locks itself when you unlock it during a fight, and a text you drag no longer sticks to the mouse when a fight starts. **1.1.2:** all texts reworked in all 9 languages; tooltips show a setting's default and what a greyed setting needs; item and spell names in your game's language. **1.1.1:** also runs on the WoW Forever 1.60.2 test server (PTR). **1.1.0:** a new settings window with four tabs, a window size of 100 to 150 % for the settings and the item list, and characters with their own settings get them back (since about 20 November they could start on *Shared*). **1.0.6:** runes are safer, they also allow for a rare critical hit of their damage. **1.0.5:** reads the new data of Almanac Forever; "Move texts freely" is now "Texts in their own place". **1.0.4:** time to full mana stays right after a new level or a gear change; new gear items Robes of Insight and Sanctified Orb. **1.0.3:** Dark Sacrifice for undead priests, and more items with the data addon Almanac Forever. **1.0.2:** your own words for "Low mana!" and "Out of mana!". **1.0:** made for the raids: tested in dungeons and on their bosses. Since 0.9.15: Life Tap with its own threshold, "Drink" between fights, a choice of markers on the bar, Burst of Knowledge.

*The CurseForge app installs the data addon [Almanac Forever](https://www.curseforge.com/wow/addons/almanac-forever) along with it: it adds items Full Mana Forever does not know yet to the item list, marked and switched off until you tick them. Full Mana Forever also works without it.*

*Features asked for in the comments get built. Tell us what you need: comment here or open an issue on [GitHub](https://github.com/KesaObscura/FullManaForever/issues).*

*Also for WoW Forever: [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever) — time to die (TTD): about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.*

## Looking for a mana tick, mp5 or five-second rule tracker in WoW Forever?

Forever's mana regen is continuous: there are no 2-second mana ticks, so classic mana tick and mp5 trackers do not work here. Full Mana Forever shows what really counts in Forever: the **five-second rule** countdown after each spell and the **regen running right now, per second**, in and out of combat.

## Features: mana potions, mana bar, five-second rule

### Mana potions, runes, gems and your own mana spells

- **Icons that light up at the right time.** One icon per cooldown group: mana potions, Demonic/Dark Runes, mage mana gems, other mana consumables, and use effects of equipped gear.
- **Right potion for the deficit.** With several potions in your bags, the icon shows the **strongest potion that will not overflow**: a weak one when you are slightly down, a strong one when you are low.
- **One simple setting: When to light up.** *No waste* waits until the whole potion fits. *Earlier, more often* uses the average restore, so you drink earlier and fit more potions into a long fight. *Strongest only* keeps it simple.
- **Runes are safe.** A rune is only shown when you will keep a configurable share of your health after its damage (30 % by default), and enough to survive a rare critical hit of it.
- **Your own mana spells too.** Evocation, Innervate, Mana Tide Totem, Inner Focus, Life Tap and the racials Eureka! (gnome), Read Leyline (Skyborne) and Dark Sacrifice (undead priest) light up when the spell is ready and your mana is at or below its own threshold (a sensible default per spell, changeable in the list). Two spells ready at once? Each gets its own icon. Life Tap lights up like a potion when its mana fits, with the same health check as runes; set a mana threshold for it too if you tap only lower down. Dark Sacrifice works the same way.
- **See it coming.** Potions, runes, gems, gear and your own spells already show in the last seconds of their cooldown — grey, counting down like your action bar — so you are ready the moment they light up. 5 seconds by default, up to 120 (the whole potion cooldown), or off.
- **Made for wanding.** Each wand shot blocks potions and spells for a moment. The icon stays lit and shows that short wait as a sweep, like the action bar: the potion fits, stop shooting and drink.
- **"Low mana!" and "Out of mana!" to your group.** Switch it on (party chat, raid chat, or party or raid: the raid chat in a raid, else the party chat) and the addon warns your group in a fight, at most every 30 seconds each. Not during boss fights: there the game locks the chat for addons (checked in dungeons); and not in battlegrounds (not tested there). Each warning has its own switch, its own mark (30 % and 5 % of your mana by default) and, if you like, your own words. Off by default.
- **Hold potions.** `/fmf hold` (best in a macro) holds mana potions until the end of the next fight, for when you want the potion cooldown for something else. The potion icon turns grey with "HOLD"; after the fight it releases by itself.
- **Only what you can use:** items above your level, other classes' items and battleground-only items outside battlegrounds are skipped.

![Several potions in your bags: the strongest one that will not overflow lights up](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/right-mana-potion-for-missing-mana.png)

![See it coming: the potion shows up grey with a countdown, then lights up](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/see-it-coming-mana-potion.gif)

![Your own mana spells: Evocation, Innervate, Eureka! and more light up at their own threshold](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/own-mana-spells-evocation-innervate.png)

### Mana bar and five-second rule (5SR)

- **Mana bar with markers.** A compact mana bar with the current value and a marker for every potion step. Icons stand in the order they light up, so lit icons never leave a gap. Icons in a row or in a column, growing either way (to the left they start at the bar's far end), bar under, above, left or right; bar color, with or without its border, all marks, one per icon, only the potions' or none, thickness and length (auto: room for the groups you switched on), icon size and spacing are adjustable, and every number can be typed in. Nothing is shown while you are dead or a ghost.
- **See what your cast costs.** While you cast, the end of the fill turns darker by the spell's mana cost: you see where your mana will be when the cast lands, also in combat. A bar faded at full mana shows at once when you start such a cast.

![While you cast, the end of the bar turns darker by the spell's cost](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/see-what-your-cast-costs.gif)
- **Works with unit frame addons.** *Markers only* hides the bar's fill, background and border: lay the potion markers and the five-second strip over the mana bar of your unit frame (see the FAQ for the four steps).
- **Five-second rule.** After a spell that costs mana, a gold strip and the seconds next to the mana bar count down the 5 seconds of reduced regen (wands, potions and food do not start it) — in whole seconds (5, 4, 3 ...) or with tenths, or just the strip without the number. The strip runs down smoothly.
### Know when to drink: live mana regen and time to full mana

- **Time to full mana** out of combat: "full in ~27 s" next to the regen while you drink or rest, the five-second rule and the end of your drink, Spirit Tap or Evocation included. Switch on *In combat too* for an estimate in a fight as well.
- **"Drink" between fights** (optional): out of combat, "Drink" shows under the regen while your mana is at or below a mark you choose (50 % by default) and you are not drinking yet.
- **Live mana regen per second,** also in combat, including Spirit Tap, drinking, Blessing of Wisdom and Mana Spring Totem (in a fight they show next to the number for as long as they are on you: "17.5/s +3.6 +2.0"; one switch turns that off). It turns **green** with a small up arrow when it is above your normal rate of the last minutes (drinking, Spirit Tap, ... out of combat; in combat after your own Evocation or Read Leyline) and **red** with a down arrow while Resurrection Sickness holds it down.
- **Mana text** like the game's status text: numeric value, percentage or both, with its own switch and text size.
- **Your layout.** The mana numbers, the five-second seconds and the regen also show with the mana bar switched off, and *Texts in their own place* lets you drag each of them anywhere.

![Five-second rule: after a spell the gold strip counts 5 to 1 at the lower casting regen, then the full regen runs again](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/five-second-rule-live-regen.gif)

![Regen colours: blue normal, green while drinking, red under Resurrection Sickness](https://raw.githubusercontent.com/KesaObscura/FullManaForever/main/docs/images/live-mana-regen-five-second-rule.png)

### Settings, item list and profiles

- **Settings on four tabs:** *Consumables*, *Bar & texts*, *Layout* and *Show & warn*, in a narrower window with one column; the window and the item list can be 100 to 150 % large.
- **A short introduction for new players.** After the first login one chat line says what the addon does, and a short note under the mana bar explains it at first (until you open the settings, for 10 minutes or a few fights).
- **Settings that explain themselves.** Hover any option for a short explanation. *Reset position* and *Reset size* undo your experiments in one click.
- **Items and spells.** See every supported item with icon, restore value and whether you carry it. Turn single items off (for example to save expensive potions) or add a custom item to any category. Your class's mana spells are listed too, each with its own threshold, and if you do not have one yet, the list says why: the level, a talent or the trainer.
- **Profiles per character.** All characters share one set of settings, or a character gets its own (a copy of the shared ones to start with). Copy the settings of another character in one click, reset a profile or delete the settings of characters you no longer play; one undo if you clicked the wrong one. Language and your custom items stay the same for all.
- **Sound when your potion is ready again** (optional): a short sound when the mana potion cooldown is over, also in combat; three sounds of the addon's own to choose from.
- **Show only where you need it.** Solo, in a party, in a raid — any combination, and optionally only in combat.
- **Fades out of combat if you like.** The bar and its texts fade to the opacity you choose, at full mana (spend mana and the bar is back at once), also in combat if you like, or after every fight. *Out of combat: Without icons* hides the icons between pulls and keeps the bar; *Show icons* off leaves just the bar.
- **9 languages:** English, Deutsch, Español (EU and AL), Français, Русский, 한국어, Português, 简体中文, 繁體中文.

## Made for WoW Forever

Works in combat and follows Forever's addon rules: the right icon lights up at the right moment. No automation: the addon never uses an item or casts for you, you press the button.

## Supported mana potions, runes, gems and gear

- **Mana potions** (shared cooldown, read from the game): Major, Major Rejuvenation, Superior, Combat, Greater, Mana, Lesser, Minor, Minor Rejuvenation, the battleground draughts (Major/Superior Mana Draught), Dreamless Sleep and Greater Dreamless Sleep (off by default — they put you to sleep for 12 s), Wildvine Potion (off by default — it may restore almost nothing).
- **Runes:** Demonic Rune, Dark Rune.
- **Mana gems (mage):** Ruby, Citrine, Jade, Agate.
- **Other:** Night Dragon's Breath, Scroll of Minor Evocation (mage), Forever's Power Recycler (20 % of your max health into 20 % of your max mana, with the health check of the runes).
- **Gear:** Mindtap Talisman, Second Wind, Burst of Knowledge and Robes of Insight (they save mana: light up when about 450 / 600 are missing), Warmth of Forgiveness, Energy Cloak, Earthen Sigil, Major/Minor Recombobulator; for druids the Veildust Medicine Bag; for paladins the Sanctified Orb; for mages Robe of the Archmage, Celestial Orb, Arcane Orb and Ley Orb.

## Commands

| Command | Does |
|---|---|
| `/fmf` | open the settings |
| `/fmf items` | open the list of items and spells |
| `/fmf profile` | profile in use and characters with own settings; `/fmf profile shared` / `own` switches, `copy <name>` takes over another character's settings (first name and surname, or the first name alone when it is unique), `undo` takes back the last copy |
| `/fmf hold` | hold mana potions until the end of the next fight (grey "HOLD" icon); again releases them. Tip: put it in a macro |
| `/fmf unlock` / `/fmf lock` | move the icons |
| `/fmf test` | same as `/fmf unlock`: show everything that is switched on, to place the frame |
| `/fmf reset` | move the icons and the texts back to the default position |
| `/fmf reset size` | icon size, spacing, bar thickness, bar length and text sizes back to the defaults |
| `/fmf probe` | print a status report for bug reports (also kept in the settings file) |
| `/fmf selftest` | tries every setting for a moment and lists any error (about 20 s; your settings come back at the end; needs a living character with mana) |
| `/fmf news` | show the "what's new" window of this version again |
| `/fmf intro` | for testing: show the introduction again |
| `/fmf log on` / `/fmf log off` | record casts and regen for a bug report |

The settings are also in *Options → AddOns → Full Mana Forever* and in the addon menu at the minimap (left-click: settings, right-click: items and spells).

## FAQ

- **Is there a mana potion or five-second rule (5SR) addon for WoW Forever?** Full Mana Forever: the right mana potion, rune, mana gem or mana spell lights up when it fits your missing mana, next to a mana bar with the five-second rule, live regen and time to full mana. Made for the WoW Forever client (1.60.1, also the 1.60.2 test server), no other addons needed.
- **How do I see my mana regen in WoW Forever?** Full Mana Forever shows your regen per second next to the mana bar, also in combat, green while it is above normal (drinking) and red under Resurrection Sickness.
- **Does it work in combat?** Yes, it was built and tested for combat in Forever.
- **Does it work in raids?** It is made for them and tested in dungeons and on dungeon bosses; a player reports it works as a paladin healer in a 10-player raid. In boss fights *Warn my group* stays silent; everything else keeps working.
- **Does it count Insight, Spirit buffs, elixirs and mp5 gear?** Yes: they raise your regen rate, and the regen number is the game's own (a player checked Insight: it counts and turns the number green). Blessing of Wisdom and Mana Spring Totem show as "+" next to it.
- **When should a warlock Life Tap?** Set Life Tap's own threshold in `/fmf items` (for example 50 %): it lights up only when its mana fits and your mana is at or below that.
- **Does it drink for me?** No. The icon tells you when; you press your potion button.
- **Does it work in WoW Classic Era, Hardcore or retail?** No. It is made for World of Warcraft: Forever (client 1.60.1 and the 1.60.2 test server) and its addon rules.
- **Why does the icon not light up at 90 % mana?** *No waste*: it waits until the whole potion fits into your missing mana. Want to drink earlier? Switch *When to light up* to *Earlier, more often*.
- **Different settings for my healer and my mage?** Yes: each character can have its own profile, or copy another character's settings.
- **How do I save my expensive potions?** Switch single items off in `/fmf items`, or hold potions for one fight with `/fmf hold`.
- **Does it work with my unit frames?** Yes, in four steps: set *Style* to *Markers only* (*Bar & texts*), unlock the frame and tick *Bar in its own place* (*Layout*), drag the bar onto your unit frame's mana bar and type its exact length and thickness, then tick *Above other addons* (*Layout*).
- **Does a healing potion block my mana potion?** Yes, in Forever they share the 2-minute cooldown; the icon then shows the wait.
- **How long do I have to drink?** Out of combat the regen shows "full in ~N s": the time until your mana is full at the current rate.

## Tested so far

- **In the live game** since launch (4 Nov) and in the beta, priest level 16–52: in combat, solo, in a party and in full dungeon runs in a group of five (Gnomeregan and more, well over 150 fights and seven bosses recorded without an error).
- Potions (also a second potion after the 2-minute cooldown in the same fight), wanding, Eureka! and Inner Focus, Read Leyline on a Skyborne mage.
- Five-second rule and the regen colours: drinking, Spirit Tap, Read Leyline, Blessing of Wisdom, Mana Spring Totem, Resurrection Sickness; fading out of combat; time to full mana while drinking and in a fight; the cast cost on the bar, also in combat.
- Profiles across several characters, `/fmf hold`, the icon order, the item list as priest, mage and druid.
- "Low mana!" and "Out of mana!" in the party chat: sent on trash, held back on seven dungeon bosses, where the game locks the chat for addons.
- The 1.60.2 test server (PTR): loads, the bar and regen work, the self-test runs without errors in and out of combat.
- The bar over the mana bar of the game's own player frame (markers only, bar in its own place, above other addons).
- Items, restore values and the shared potion cooldown checked against the game's own item data.
- Dark Rune with its health check, in and out of combat. Mana potions and runes checked against raid logs: their mana never crits, a rune's damage sometimes does.
- Raids: a player reports it works as a paladin healer in a 10-player raid.
- **Not confirmed in game yet:** level-60 items (Demonic Rune, raid trinkets such as Burst of Knowledge), Evocation, Innervate, Mana Tide, Life Tap, Dark Sacrifice and druid forms. Playing one of them? Tell us in the comments.

## Planned

Pre-pull checklist (consumables, buffs).

## Bug reports

Please include the output of `/fmf probe` (it is also kept in `FullManaForever.lua`, see below), your class and level, and what you expected. Lua errors are easiest to read with BugGrabber + BugSack.

For the five-second rule or the regen display: `/fmf log on`, play until it happens, `/fmf log off`, `/reload`, and attach `WTF\Account\ACCOUNTNAME\SavedVariables\FullManaForever.lua` (class, level, casts and regen values, never other players' names; the file also holds your own characters' names and realms from the profiles — remove them before sharing if you like).

Source code and issues: [GitHub](https://github.com/KesaObscura/FullManaForever).

Vollständig auf Deutsch · Totalmente en español · Entièrement en français · Полностью на русском · 한국어 완전 지원 · Totalmente em português · 完整简体中文 · 完整繁體中文 — the addon follows your game language.

- **Deutsch:** Zeigt den passenden Manatrank, die Rune, den Manaedelstein oder eigenen Manazauber, sobald er bereit ist und in dein fehlendes Mana passt. Manaleiste mit Fünf-Sekunden-Regel, aktueller Manaregeneration und Zeit bis volles Mana.
- **Español:** Ilumina la poción, runa, gema o hechizo de maná adecuado cuando está listo y cabe en el maná que te falta. Barra de maná con la regla de los cinco segundos, regeneración en tiempo real y tiempo hasta maná lleno.
- **Français :** Affiche la bonne potion de mana, rune, gemme de mana ou sort de mana dès qu'il est prêt et tient dans ton mana manquant. Barre de mana avec la règle des cinq secondes, la régénération en direct et le temps avant mana plein.
- **Русский:** Подсвечивает подходящее зелье маны, руну, камень маны или своё заклинание, когда оно готово и влезает в недостающую ману. Полоса маны с правилом пяти секунд, текущим регеном и временем до полной маны.
- **한국어:** 알맞은 마나 물약, 룬, 마나 보석이나 자신의 마나 주문이 준비되고 부족한 마나를 넘치지 않을 때 켜서 알려 줍니다. 5초 규칙, 실시간 마나 재생, 마나가 가득 찰 때까지의 시간을 보여 주는 마나 바.
- **Português:** Mostra a poção de mana, runa, gema de mana ou feitiço de mana certo quando está pronto e cabe na mana que falta. Barra de mana com a regra dos cinco segundos, regeneração em tempo real e tempo até a mana encher.
- **简体中文：** 当合适的法力药水、符文、法力宝石或自身法力法术就绪，且恢复量不超过你缺少的法力时，将其亮起。另有法力条，显示五秒规则、实时法力回复和法力回满时间。
- **繁體中文：** 當合適的法力藥水、符文、法力寶石或自身法力法術就緒，且恢復量不超過你缺少的法力時，將其亮起。另有法力條，顯示五秒規則、即時法力回復和法力回滿時間。

## More Forever addons

- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): time to die (TTD) for WoW Forever — about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.
- [VertiCrop](https://www.curseforge.com/wow/addons/verticrop): 9:16 crop frame with YouTube Shorts, TikTok and Instagram Reels safe zones in WoW, also on WoW Forever: lay out your UI for vertical video before you record.
- [Mooncloth Forever](https://www.curseforge.com/wow/addons/mooncloth-forever): Mooncloth cooldown reminder for WoW Forever: an icon with the tailor's name on any character when one of your tailors can make Mooncloth again.
