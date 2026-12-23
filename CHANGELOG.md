# Changelog

**Full Mana Forever 1.1.4**

- *Time to full mana* now counts that Spirit Tap, Evocation, Innervate and Read Leyline end, and a drink during the five-second rule. Before, it showed too few seconds
- *Time to full mana* with *In combat too* now also works when everything is hidden out of combat
- Two mana trinkets, or two items under *Other consumables*: the strongest one that is ready and fits your missing mana lights up. Before, a big one could hide a smaller one that already fit
- *Strongest only* now picks the item with the most mana that is ready. Sleep potions come last
- Up to six kinds of mana potions share the icon (was four)
- A rune that can never light up with your maximum health no longer keeps an empty place and a marker
- The status lines in the settings now say when an item gives more than your full mana, is switched off or works only in battlegrounds
- *Fade the bar to*: the word for "off" no longer covers the arrows (German, French, Portuguese)
- Life Tap and Dark Sacrifice also light up at the right time when they give 1,000 mana or more
- *"Drink" between fights* no longer stays away until `/reload` after an error
- `/fmf selftest` needs a living character with mana and tests every setting with the bar, icons and texts on; opening the settings ends it
- `/fmf reset` with a word it does not know shows the help and resets nothing
- Characters keep their own settings if the game's realm name changes from empty to a name

**Full Mana Forever 1.1.3**

- For new players: at first, a short note under the mana bar says what it is. It goes away when you open the settings, after 10 minutes or after a few fights
- The welcome line after installing now comes a few seconds after login and names spells too
- Fixed: a frame unlocked during a fight showed every icon lit until the next one. Now it locks itself, also when you switch to a profile with an unlocked frame
- Fixed: a text you were dragging when a fight started stuck to the mouse
- Fixed: the command help in the chat lost some letters
- Fixed: the test command `/fmf scale` stayed on after logging out and lit icons at any mana. It now ends with the next login or `/reload`

**Full Mana Forever 1.1.2**

- **All texts reworked in all 9 languages**, reviewed language by language: clearer names and tooltips, one word for one thing
- A setting's tooltip shows its default; a greyed setting says what it needs, e.g. *Needs: Show icons*
- Item and spell names in the tooltips now come in your game's language
- Renamed settings, among others: *Show icons early* (was *Show icons before ready*), *Earlier, more often* (was *More per fight*), *Bar in its own place* (was *Move the bar separately*), *Above other addons* (was *Above other frames*), *Show mana bar* (was *Mana bar with markers*), *Unlock frame* (was *Unlock frame (test mode)*), *Show what's new* (was *Show what's new after an update*), *Channel* (was *Write to*), *Arrange* (was *Layout*), *Markers only* (was *Only markers*), *Blessing/totem as "+"* (was *Blessing and totem as "+" in combat*), *Your mana spells* (was *Own mana spells*), *Light up at or below* (was *Light up at mana <=*), *"Drink" at or below* (was *Drink at mana <=*); in the item list *Add custom item* and *Icon group*. Every setting keeps its value
- The self-test messages come in the addon's language
- *Show icons early* is greyed while *Show icons* is off
- With *Out of combat: Nothing*, *Fade the bar to* and *When it fades* can now be set (they were greyed): with *At full mana, in combat too* the bar fades in combat
- Fixed: a dark box stuck out around the item list and the profiles window when they opened over the settings

**Full Mana Forever 1.1.1**

- Also loads on the WoW Forever 1.60.2 test server (PTR) without being marked out of date; tested there with the self-test in and out of combat
- The name *Full Mana Forever* in the addon list and the addon menu is now blue, like the FMF in the chat

**Full Mana Forever 1.1.0**

- **New settings window:** four tabs (*Consumables*, *Bar & texts*, *Layout*, *Show & warn*), narrower, with one column, so more of the screen stays free. The profile and *Unlock frame* stay at the top on every tab. Every setting keeps its name and value; the tab you used last opens again
- **Window size:** 100 to 150 % for the settings and the item list (*Show & warn*, *All characters*), as far as your screen holds them
- The "what's new" window has the box *Show what's new after an update*, the same switch as in the settings
- *Texts in their own place* and *Move the bar separately* always show on *Layout*, greyed while the frame is locked
- An open list in the settings closes when you click anywhere else, open another window or switch tabs; a greyed list no longer opens
- The settings window stays open as it is when you lock or unlock the frame, switch between row and column or change the profile
- Fixed: changing the language in the settings could end with an error and keep the old language until /reload
- Fixed: since about 20 November a character with its own settings could start on *Shared* and be listed twice under *Profiles*; it now uses its own settings again and the second entry is gone

**Full Mana Forever 1.0.6**

- Runes are safer: Demonic and Dark Rune now light up only if a rare critical hit of their damage would not kill you either (5 % of your health stays), and their normal damage is counted a little higher. With high health little changes; with about 3000 health a rune waits until you are close to full; below about 2600 maximum health it no longer lights up
- Power Recycler keeps its health check at every moment of a fight

**Full Mana Forever 1.0.5**

- Reads the new data of Almanac Forever (from 11 December): items it knows and this addon does not still appear in the item list, marked "(Almanac, unchecked)" and switched off until you tick them. Only items you use for your own mana are offered
- Settings: *Move texts freely* is now called *Texts in their own place*: while it is ticked the texts stay where you dragged them, also after locking the frame; untick it and they sit at the bar again
- Tooltips in the settings and the item list now sit beside the window, level with the line they explain, and no longer cover it

**Full Mana Forever 1.0.4**

- *Time to full mana* stays right after a new level or a gear change: a drink, Spirit Tap or Evocation running at that moment is no longer taken for your normal regen (the time no longer ran out too early, and drinking stays green)
- New in the gear group: **Robes of Insight** (saves mana, like Burst of Knowledge: lights up when about 600 mana are missing) and, for paladins, **Sanctified Orb**
- Wildvine Potion now reads 1 to 1875 mana, as the game says (still off by default)
- A few items that Almanac Forever lists are no longer offered: one-time quest consumables (Tea with Sugar, Mug of Shimmer Stout, Tessa's Tonic), Lily Root (needs a necklace equipped), Windstone, and a potion players cannot get
- Texts: Almanac Forever is installed along by the CurseForge app; Full Mana Forever also works without it

**Full Mana Forever 1.0.3**

- **Dark Sacrifice** (undead priests, asked for in a comment): lights up like Life Tap when its mana fits into your missing mana, with the same health check; its own threshold in the item list. Not tested in game yet: undead priests, tell us what you see
- **Almanac Forever (optional):** Full Mana Forever works on its own as before. With the data addon Almanac Forever installed (the CurseForge app installs it along), items it knows and this addon does not yet appear in the item list, marked "(Almanac, unchecked)" and switched off until you tick them

**Full Mana Forever 1.0.2**

- **Your own words for the warnings:** under *Low mana!* and *Out of mana!* in *Warn my group*, type what your group should read instead (one line); leave it empty for the addon's text
- The "what's new" window no longer shows news you have already seen again after a small update; `/fmf news` shows the news of the version you have
- Switching profiles while `/fmf selftest` runs no longer mixes the settings of the two profiles

**Full Mana Forever 1.0.1**

- *Time to full mana* no longer shows "full in ~0 s" in the last moment before your mana is full
- Updating from an older version still shows the 1.0 "what's new" window, and `/fmf news` shows the latest news

**Full Mana Forever 1.0.0**

Made for the raids that open on 9 December. No new features in this version: it is 0.9.20, tested in dungeons in a group of five, on seven dungeon bosses and with the self-test in and out of combat. Raids themselves are not tested yet; tell us what you see there. What came since 0.9.15:
- **Life Tap with its own threshold** (0.9.16)
- **"Drink" between fights** and a short **what's new** window after an update (0.9.17)
- **Markers on the bar:** all, one per icon, potions only or none (0.9.18)
- **A shorter settings window** (0.9.19)
- **Burst of Knowledge**, and everything checked once more before the raids (0.9.20)

**Full Mana Forever 0.9.20**

Checked before the raids:
- **Warn my group** also stays silent when the game's answer about the chat cannot be read, and in battlegrounds (not tested there)
- A potion that was seen cooling down stays dark until its cooldown is over
- `/fmf selftest` lists only this addon's errors, not those of other addons
- The settings window is no longer built anew at the pull when the frame was unlocked
- The "what's new" window is not lost after a long loading screen or a quick /reload
- Less work while you rest or drink
- `/fmf log` also records the state of the chat at the start of every fight and boss fight, and `/fmf log chat` sends one test line to the group chat: for reports from dungeons and raids

Also new:
- **Burst of Knowledge** in the gear group: it saves mana instead of restoring it, so it lights up when about 450 are missing (about three spells' worth, like Eureka!)

**Full Mana Forever 0.9.19**

- **A shorter settings window:** *Move texts freely* and *Move the bar separately* show only while the frame is unlocked; the text size of the five-second rule and of the regen sits on the row of their own switch. The window is shorter and easier to read
- Greyed-out settings are easier to read; in English *Mana to chat* is now *Warn my group* and the new list is called *Markers on the bar*

**Full Mana Forever 0.9.18**

Asked for in the comments:
- **Marks on the bar** (new list under *Mana bar*): *All* (as before), *One per icon* (only the thick marks, no thin ones for stronger potions), *Potions only* or *None*. Fewer marks over your unit frame with *Only markers*

**Full Mana Forever 0.9.17**

Also new:
- **"Drink" between fights** (new switch under *Texts*, off by default): out of combat, "Drink" shows under the regen while your mana is at or below a mark you set (50 % by default) and you are not drinking yet
- **What's new after an update:** after an update with something new, a short window lists it once, out of combat; *Open settings* takes you there. Switch it off at the bottom of the settings; `/fmf news` shows it again

**Full Mana Forever 0.9.16**

Asked for in the comments:
- **Life Tap with its own threshold:** in `/fmf items` Life Tap now has - / + like the other mana spells. At the top it stays *when it fits* (as before); lower it, for example to 50 %, and Life Tap lights up only when its mana fits and your mana is at or below that

Also new:
- **Time to full mana** also counts the Refreshing Red Apple while you eat it
- **`/fmf selftest`** now also tries *Solo*, *In a party* and *In a raid*, *Show icons before ready* and *Keep health above*

**Full Mana Forever 0.9.15**

Asked for by players:
- **Time to full mana in a fight** (new switch *In combat too* under *Time to full mana*, off by default): an estimate counted with your regen from before the fight; the "+" of Blessing of Wisdom and Mana Spring Totem then sit under the regen
- **The "+" in a fight can be switched off:** new switch *Blessing and totem as "+" in combat* under *Mana regen* (on by default). Off, a fight shows only the regen number

Also new:
- **What your cast costs:** while you cast a spell, the end of the bar's fill turns darker by the spell's mana cost, so you see where your mana will be when the cast lands (also in combat; not with *Only markers*). A bar faded at full mana shows at once when you start such a cast
- **New icon**, sharper and clearer at every size, in one style with the other Forever addons
- **`/fmf selftest`:** tries every setting for a moment and lists any error, for bug reports (about 20 s; your settings come back at the end)

Fixed:
- *Only markers*: the markers and the five-second strip no longer vanish

**Full Mana Forever 0.9.14**

- Uses far less memory (about a tenth when you stand still): the addon now looks at your buffs, your spell book and your spells' cooldowns only when they change, and the icons ask the game for a plain number instead of a colour
- Fading: when your mana fills up the bar now fades once, a moment later, instead of fading, coming back and fading again

**Full Mana Forever 0.9.13**

- In a fight Blessing of Wisdom and Mana Spring Totem now show next to the regen for exactly as long as they are on you: "17.5/s +3.6 +2.0"
- A blessing gained or lost during a fight shows at once; walking away from the totem shows a few seconds later, when the game takes its buff off
- The texts at the mana bar (mana numbers, seconds, regen, time to full mana) get a dark outline, so they read on any ground
- The Lock and Settings buttons of the unlocked frame get gold text, like the settings window

Asked for in the comments:
- **Style: Full bar, no border** (new entry in the Style list): the mana bar without its dark outline and shadow

**Full Mana Forever 0.9.12**

Asked for in the comments:
- Blessing of Wisdom (also the Greater one) and Mana Spring Totem now count in your mana per second, in the time to full mana and in the green regen
- In a fight the blessing shows as its own part next to the regen: "17.5+3.6/s"; the totem counts out of combat

**Full Mana Forever 0.9.11**

A new look, in the style of the game's own windows:
- The settings, the item list and the profiles window get the frame of Forever's own windows: the metal edge, the title in its band, the close button, and the addon's logo in the round corner
- Labels in gold and values in white, like the game's settings; section headers with the game's divider
- New check boxes, dropdowns and red buttons; values with arrows on both sides: ◄ 48 ►
- The icons get the frame of the game's action buttons; red buttons on the unlocked frame
- Settings stay as they are

**Full Mana Forever 0.9.10**

Asked for in the comments:
- **Mana to chat** (new section in the settings: Off / Party chat / Raid chat / Party or raid): in a fight the addon tells your group **"Low mana!"** and **"Out of mana!"**, each at most every 30 seconds. Off by default
- Each warning has its own switch and its own mark: "Low mana!" under 30 % and "Out of mana!" under 5 % of your mana by default (click the number to type another)
- Druids: the mana warnings keep working after a fight in cat or bear form

**Full Mana Forever 0.9.9**

Settings window, easier to find things:
- Left column, one section per part of the display: **Placement** (unlock, move texts / the bar, above other frames), **Icons**, **Mana bar**, **Texts**
- Right column: **When to show** and **Consumables** as before
- **Language** and the two **Reset** buttons in a row at the bottom of the window: they belong to the whole window (the language to all characters), not to one section
- Saved settings stay as they are

Diagnostics:
- `/fmf probe` also checks whether the game lets an addon read the mana check back (for a possible "out of mana" warning); nothing is sent to the chat

**Full Mana Forever 0.9.8**

- **Time to full mana** now knows the Forever teas (Peace Tea, Royal Tea, ... "Nutritious Drink") and the other drinks, rations and biscuits with mana: the end of the drink is counted for them too
- New in the gear group: **Mindtap Talisman** (1250 mana over 10 s) and **Second Wind** (630 mana over 10 s), both trinkets that the game hands out since the launch

**Full Mana Forever 0.9.7**

Asked for by players:
- **Time to full mana**: out of combat, next to the regen, "full in ~27 s": how long until your mana is full at the current rate, the five-second rule and the end of your drink included. Hidden in combat and at full mana; switch: *Time to full mana* under *Mana regen*
- The mana potion group says that healing potions share its cooldown (confirmed in game: after a healing potion the mana potion waits)

**Full Mana Forever 0.9.6**

Asked for in the comments:
- **Icons grow: to the right / to the left** (in a column: down / up): to the left, the icons start at the far end of the bar and grow back, so in a row they sit in the empty part of the bar as your mana drops
- **Type a value**: click the number of any setting with - / + and type it (Enter applies, Esc cancels). Exact sizes, for example a bar length of 233 to match your unit frame
- *Style: Only markers* keeps the bar's fill fully transparent at all times (it could show up again, for example in a druid form, and cover the unit frame's energy bar)

**Full Mana Forever 0.9.5**

New:
- **Out of combat: Everything / Without icons / Nothing**: *Without icons* hides the icons out of combat (no potion wasted between pulls) while the mana bar, the five-second rule and the regen stay; the potion sound follows the icons. *Nothing* is the old *Show only in combat*
- **When it fades: At full mana / At full mana, also in combat / After a fight**: the fading can now also work in a fight while your mana is full
- **Show icons**: one switch for all icons and markers; off leaves only the mana bar and its texts, the groups keep their own settings

Simpler settings (three reviews of the settings window):
- One list instead of a switch with sub-switches: *Mana text* (Off / Number / Percent / Both), the rule's *Seconds* (Off / 5, 4, 3 / 4.3), the bar's *Style* (Full bar / Only markers, right under the bar switch); your settings carry over
- *Fade the bar to: no fade* instead of "Fade out of combat to: off" (which read as "hidden out of combat"); the bar's place is called *Position*
- *Keep health above* sits with *When to light up*: it is for runes, Life Tap and the Power Recycler alike
- The consumable rows no longer jump when a group is switched off
- Tooltips: solo / party / raid hides the bar and its texts too, not just the icons
- `/fmf probe` is also kept in the settings file (the last 3 runs) and now shows where you are (dungeon, raid) and which game restrictions are on: a bug report can send the file instead of a screenshot

**Full Mana Forever 0.9.4**

Asked for in the comments:
- **Fade out of combat to**: out of combat the mana bar and its texts (mana, seconds, regen) fade to the opacity you choose, down to hidden; in combat they are always fully shown
- **Only at full mana** (on by default): the bar fades only while your mana is full and comes back as soon as it is not full any more (mana spent, or more maximum mana from a buff)
- While the frame is unlocked the bar is fully shown, so it can be set up even at 0%; with the settings open a change shows at once; after a login or /reload it is faded at once, without a flash; the icons never fade
- Tip: if you only want the bar, switch off the groups under *Consumables* in the settings

**Full Mana Forever 0.9.3**

From three reviews by experienced players:
- The regen no longer stays green all the time under a group buff (Blessing of Wisdom, Mana Spring, Arcane Intellect, ...): your normal rate is now the lowest regen of your last 5 minutes out of combat, so a buff that stays up becomes normal, while drinking and Spirit Tap still turn it green
- *Keep health above* now also works (and is no longer greyed out) when only Life Tap or the Power Recycler use it, not just runes; its tooltip names all three
- *Show icons before ready* goes up to 120 s, the whole potion cooldown
- The "potion ready" sound follows *Show only in combat* and the solo / party / raid choice, like the icons
- *No waste* says that a weaker potion also starts the shared 2-minute potion cooldown
- `/fmf help`, `/fmf probe` and the first warning show where to report bugs (the GitHub issues page)
- Russian and French texts speak to you informally everywhere, like the other languages
- Bug reports: the help text no longer says the log holds your group members' names (it has not since 0.9.2); it says the file holds your own characters' names and realms (profiles)

**Full Mana Forever 0.9.2**

Steadier (a review of the code for bugs, speed and safety):
- Druids in cat or bear form: the regen next to the mana bar no longer shows energy or rage, and normal mana regen no longer stays green afterwards
- A wand shot right after drinking can no longer hide the potion's 2-minute cooldown (the potion icon could stay lit while it waited)
- A frame left unlocked also locks itself after a reload in combat; a frame being dragged when a fight starts keeps its new place
- If something unexpected fails (for example after a game patch), the icons are hidden instead of staying lit; a broken spell part no longer stops the potions, and an odd spell book answer no longer stops the whole addon
- A damaged settings file (edited by hand) no longer stops the addon: wrong values fall back to the defaults
- A held potion (HOLD) no longer flashes "ready"; the mana numbers come back after a run of errors instead of staying away until the next loading screen
- Settings: a reset question no longer waits for the next opening; a profile switch updates the open window instead of rebuilding it; the profiles window shrinks to fit with many characters
- Own items cannot be added to another class's group any more (they were out of sight); `/fmf profile copy shared` no longer replaces your kept own profile while you use Shared
- `/fmf log` no longer writes other players' names (the file goes into bug reports), counts addon messages against its limit and writes the long potion line only when it changes; `/fmf log chat` sends no whisper any more
- Less work every 0.1 s: items not in the bags are no longer looked up, each item's cooldown is read once per update, and the spell book is read at most once a second

**Full Mana Forever 0.9.1**

Easier to read and to set up (a review of the whole display, the settings and the first steps):
- The markers on the bar are one calm colour: thick where an icon lights up, thin where a stronger item becomes the best fit (six group colours clashed with the gold rule strip and the green / red regen)
- Icons that show before they are ready are dimmer, so the one to press stands out; when the wait is over the icon flashes once
- The glow of a lit icon pulses more calmly; "HOLD" is white; the five-second seconds are a bit bigger for new players
- The settings window opens at the right edge and keeps its place, so it no longer covers the icons while you place them; on a small screen it shrinks to fit
- The unlocked frame has its own **Lock** and **Settings** buttons, and the bar next to the icons drags the frame too
- A frame left unlocked locks itself when a fight starts (unlocked it shows every icon lit, without the mana check)
- **Reset position** and **Reset size** ask first
- Settings that do nothing right now are greyed out: the seconds' text size without *Seconds*, the bar colour with *Only markers*, - / + of a switched-off spell; switched-off items and spells are grey in the item list
- Bar thickness in steps of 1
- A potion above your level now shows "needs level N" instead of "none in bags"
- Texts: the warning when the mana check is unavailable said the opposite of what happens (icons stay hidden); "Other consumables" no longer names the battleground draughts (they are potions); "Settings in use" in the profiles window; *Reset position* says that texts and a separate bar go back too

**Full Mana Forever 0.9.0**

Works together with unit frame addons (asked for in the comments):
- **Only markers** (under Mana bar): hides the bar's fill, background and border. The potion markers, the five-second strip and the texts stay, so you can lay them over the mana bar of your unit frame; match length and thickness to that bar
- **Move the bar separately** (under *Move texts freely*): the bar gets its own place, apart from the icons; unlock the frame and drag it. *Reset position* puts it back next to the icons
- **Above other frames**: icons, bar and texts are drawn above other addons' frames
- Bar length goes in steps of 10 (was 20), to match a unit frame exactly
- The texts (mana numbers, seconds, regen) always lie above the bar; dragged onto the bar they no longer go under it
- **Seconds** (under Five-second rule): the countdown number can be switched off, the gold strip alone shows the rule
- The five-second strip runs down smoothly instead of in steps; the mana fill eases to its new value where the game supports it
- Item list cleaned up: Diet McWeaksauce (a test realm item that never reached the live game), Tessa's Tonic, Restored Mana Potion, Full Moonshine (unclear where they come from), Mug of Shimmer Stout and Tea with Sugar (quest rewards that share the potion or rune cooldown with better items) are no longer listed. You can still add any item yourself
- Read Leyline (Skyborne, renamed by the game from "Ley Line reading"): in combat the regen now stays green for 30 seconds after the cast, as the spell's own text says since the 17 October patch (was 15). The items and spells of the addon were checked again after the patch: all unchanged; the new fourth rank of Mana Tide Totem is found by itself

**Full Mana Forever 0.8.11**

- No more gaps in the row or column of icons: the icons now stand in the order they light up, the one with the highest mana threshold first. When your mana drops, new icons appear at the end and the lit ones stay where they are; the potion slot keeps its place when a smaller potion turns into a bigger one. The order follows your thresholds, so changing a spell's threshold, your max mana or your items can move an icon. Runes and Life Tap can still be hidden in their place while your health is too low for them
- Items and spells list: the - and + buttons of a spell's threshold take a click on their whole surface (part of each button was covered by the threshold's tooltip area)

**Full Mana Forever 0.8.10**

- Own icon in the game: the addon list and the addon menu at the minimap now show the Full Mana Forever flask instead of a plain mana potion
- Addon menu at the minimap: a tooltip with the version and what the clicks do; left-click opens the settings, right-click the list of items and spells

**Full Mana Forever 0.8.9**

- Regen colour after death: the lowered regen under Resurrection Sickness (or anything else that takes at least half of your Spirit or Intellect) is no longer taken as your normal regen, so your normal regen no longer turns green with the up arrow once the debuff ends. Gear with a few points less Spirit still counts as normal
- While such a debuff lasts, the regen is shown red with a small down arrow
- Major and Superior Mana Draught (battlegrounds) share the potion cooldown, as the game shows: in battlegrounds they now use the potion icon (the strongest that fits) instead of a second icon that always went on cooldown together with it
- More potions in the potion slot, all with the shared potion cooldown read from the game: Forever's Restored Mana Potion (20 % of your max mana, so it fits at every level), Tessa's Tonic, Diet McWeaksauce, Mug of Shimmer Stout, Full Moonshine and Forever's second item IDs of the Minor and Lesser Mana Potion (usable from level 1; one row in the list with the original, counted and switched together). Wildvine Potion is listed but off by default (it may restore nothing)
- Forever's Power Recycler (20 % of your max health into 20 % of your max mana) in "Other consumables", with the health check of the runes; also Tea with Sugar and, for mages, the Scroll of Minor Evocation
- Gear: Earthen Sigil (trinket) and, for druids, the Veildust Medicine Bag (off-hand)
- Celestial Orb, Arcane Orb and Ley Orb are mage items ("Classes: Mage"): no longer listed for other classes

**Full Mana Forever 0.8.8**

- New setting "Show icons before ready" (top of Visibility, 5 s by default, off to 60 in steps of 5): potions, runes, gems, other consumables, gear and your own spells already show in the last seconds of their cooldown, grey and without glow, with the game's own countdown on them like on the action bar ("1:55", "3m", "5"). When the cooldown is over they light up as before; at 0 they only show when ready. The mana rules stay the same, and spell cooldowns are counted from your cast in combat as before

**Full Mana Forever 0.8.7**

- The item list is now "Items and spells" (also the button in the settings): your class's own mana spells (Evocation, Innervate, Mana Tide Totem, Inner Focus, Life Tap and your race's Eureka! or Ley Line reading) are listed there with on/off, and a spell you do not have yet says why: the level it is learned at (read from the game), a talent, or the trainer
- Each spell has its own mana threshold, set with - / + in the list, with sensible defaults: Eureka! 90 %, Inner Focus 75 %, Ley Line reading 70 %, Mana Tide Totem 60 %, Innervate 40 %, Evocation 35 %. Life Tap still lights up when its mana fits. The common setting "Light up at mana <=" is gone; if you had changed it, every spell keeps your value
- Several spells ready at once each get their own icon (up to 3), highest threshold first, so lit icons never leave a gap
- The automatic bar length has room for every spell icon. A bar you set shorter than the icon column keeps your length; the mana numbers and the regen then sit beside the bar, on the side away from the icons, instead of over the last icons
- Esc after a language change works as before: first the item list, then the settings, the third press opens the game menu (the rebuilt windows did not take over their names, so Esc looked at the old ones)
- Settings: "Move texts freely" always sits under "Unlock frame", indented, in every language (it jumped when the language changed)
- In the list, notes after a name ("own", "sleep 12 s!", "BG only") are never cut off; a long name ends in "..." instead (the full name is in its tooltip). The window is a little wider
- Each ready spell has its own mark on the mana bar; a spell on cooldown has none (before, the first spell's mark stayed while it was on cooldown)
- New items, checked against the game's own texts: Combat Mana Potion, Greater Dreamless Sleep Potion (off by default, like Dreamless Sleep), Energy Cloak (its use effect is new in Forever), Celestial Orb, Arcane Orb and Ley Orb

**Full Mana Forever 0.8.6**

Stability and speed, found in a full review of the code; what the addon does stays the same.

- Profiles know Forever's surnames: two characters with the same first name no longer share one profile; your own settings move over by themselves. `/fmf profile copy` takes the full name (`/fmf profile copy Anna Stone`), or only the first name when it is unique
- Inner Focus: if your spell book changed while its buff was up (new rank, talent), the icon no longer stays away until you leave combat
- Learning your first mana spell (or losing the last one) updates the auto bar length at once, not only after the icons change
- Undo in the profiles window takes back only that one change (a deleted profile comes back), not settings you changed afterwards
- Switching profiles with the settings closed no longer builds the settings window again each time (less memory) and no longer moves an open item list
- After a language change the profiles window and the "HOLD" word on the potion use the new language
- A damaged saved position (for example an edited settings file) no longer stops the addon at login; the frame goes back to its default place
- A mana band whose lower and upper edge are the same is never shown
- Less work per update: spell cooldowns and the battleground check are read once per update, a missing Life Tap text is asked for once a second

**Full Mana Forever 0.8.5**

- Regen above your normal rate also shows a small green up arrow after the number, not only the green colour
- A little bigger for new players: icon size 48 (was 44) and bar thickness 16 (was 14); your own sizes stay as they are ("Reset size" goes to the new sizes)

**Full Mana Forever 0.8.4**

- New option under Mana potions: "Sound when ready again" plays a short sound when your mana potion cooldown is over, also in combat (off by default; you hear it once when you switch it on). Three sounds of the addon's own to choose from: Drop and bell, Crystal rise, Glass notes
- The five-second rule counts down in whole seconds (5, 4, 3, 2, 1); new option "Whole seconds" under Five-second rule, switch it off for tenths
- On the unlocked frame only icons you carry glow; grey placeholders do not

**Full Mana Forever 0.8.3**

- Profiles: all characters share one set of settings ("Shared"), or a character uses its own ("This character", switch at the top of the settings). Its own settings start as a copy of the shared ones and are kept when it switches back. "Profiles..." copies another character's settings (with class colour, level and last login), resets the profile in use or deletes the settings of characters you no longer play; each asks first, and the last change can be undone until you log out. Also `/fmf profile`. Your settings so far become "Shared", so nothing changes until you choose. Language and own items stay the same for every character; switched-off items belong to the profile
- `/fmf hold` now holds mana potions only until the end of the next fight (or the one you are in) and then releases them by itself, with a chat line. While held, the potion icon is grey and says "HOLD" (shrunk to fit the icon) instead of disappearing; the settings show "on hold" for the potion group. The unlocked frame shows the potion without it. Tip: put `/fmf hold` in a macro. The old `/fmf hold` switched the "Mana potions" group off; if it is still off, switch it on in the settings
- `/fmf test` does the same as `/fmf unlock` (before, it switched a separate test view on and off)
- Switched-off settings show a grey tick instead of a gold one
- Settings: "Drinking" is now "When to light up" (it is about every item, not only potions); the rune's health setting ("Keep health above") sits under Runes and the spells' mana setting ("Light up at mana <=") under Own mana spells, greyed out while their group is off
- Every control in the settings and the item list has a tooltip (each icon group, dropdowns, -/+ buttons, close buttons), also while it is greyed out
- The item list and the profiles window open over the settings, framed in gold; the settings are dimmed until you close them, so no window can hide behind another. Esc closes one window per press, the settings last. On its own (`/fmf items`) the item list is a normal window
- The description in the game's addon list says what the addon does, in your game language
- The tip at login appears only on a new install; after an update one line names the new version, otherwise the addon stays silent

**Full Mana Forever 0.8.2**

- Mana regen turns green when it is above your normal rate: out of combat it is compared with your lowest normal regen since the last level-up or gear change (drinking, Spirit Tap, buffs, ...); in combat only your own Evocation (8 s) and Ley Line reading (15 s) count
- The mana numbers, the five-second seconds and the regen also show with the mana bar switched off
- New setting "Move texts freely" (next to "Unlock frame", usable while the frame is unlocked): drag the mana numbers, the five-second seconds and the regen anywhere, each on its own; `/fmf reset` puts them back at the bar
- The mana numbers have their own switch and text size, like the five-second rule and the regen; "None" left the list (an old "None" becomes the switched-off mana numbers)
- Settings: "Reset size" sits next to "Reset position"; settings of a part that is switched off (mana bar, mana numbers, five-second rule, regen) stay in place, greyed out

**Full Mana Forever 0.8.1**

- While you shoot a wand the game blocks items for a moment after each shot: the potion icon now stays lit and shows that short wait as a sweep, like the action bar (the potion fits, stop shooting and drink). The spell icon shows the same wait (the game locks spells too) and no longer hides for it out of combat. Only wands do this; bows and melee swings put no wait on items
- Auto bar length: room only for the icon groups you switched on (at least 3 icons); switching a group on or off in the settings resizes the bar at once
- Nothing is shown while your character is dead or a ghost (the unlocked frame still shows, to place it)
- Removed the one-time clean-up of the old FMF_* macros from 0.6.6 (it ran at every login); a macro left over from then can be deleted by hand
- Own spells, never shown as ready too early: every spell's cooldown is read before a fight (before, only the first ready one's, and none with "Show only in combat"); a spell whose cooldown was never read waits until after the fight; a cast of a lower rank counts too; Inner Focus's cooldown starts when its buff is used
- Life Tap is only shown once its mana is known, so it always has the health check; its mana is read again after fights and gear changes
- A potion's own cooldown is remembered, so a wand shot reported on top of it cannot make it look ready
- The marker of the spell slot follows the spell the icon shows; the settings name the spell that comes back first
- Settings: "Spells at mana <=" without an extra colon; Portuguese: Life Tap is "Tributo de Vida"
- Icons: the light on top now fades out downwards; the hard line in the middle made icons look half full
- Log (`/fmf log on`): every spell your group casts with the caster's name (spells that help with mana every time, others once per class), who is in the group, and `/fmf log chat` also tests an invisible addon message to the group
- Less work per update (no new table for the mana percentage, spell icons cached, no cooldown reads in combat)

**Full Mana Forever 0.8.0**

- New: your own mana spells get an icon slot, like the consumables: Evocation (mage), Innervate (druid, on yourself), Mana Tide Totem (shaman), Inner Focus (priest), Life Tap (warlock) and the racials Eureka! (gnome) and Ley Line reading (Skyborne). A spell lights up when it is ready and your mana is at or below "Spells at mana" (50 % by default), shown by a turquoise marker on the mana bar. Life Tap lights up like a potion when its mana fits and keeps the same minimum health as runes
- Fixed: potions and other items no longer disappear while you shoot a wand or cast; the short global cooldown the game puts on items too was taken for the item's own cooldown
- A spell's cooldown is shown right in and out of combat; a spell is never shown as ready too early
- The log also records group members' Innervate and Mana Tide; `/fmf log chat` tests whether the addon may send chat and addon messages

**Full Mana Forever 0.7.1**

- Icons in a row: the mana numbers sit outside the bar, on the side away from the icons (below the bar when the icons are above it, and the other way round), so markers and the five-second strip no longer cover them
- Icons in a row: the five-second seconds sit left of the bar, so they no longer cover the mana numbers at large text sizes
- Icons in a column: with the frame unlocked, the "Full Mana Forever" label moves above the five-second seconds
- Settings: "Lock frame" and "Test mode" are one switch now, "Unlock frame (test mode)": it makes the frame movable and shows everything that is switched on. `/fmf test` does the same as `/fmf unlock`
- For bug reports the log also records spell cooldowns, current mana costs, maximum health and the cooldowns of your mana potions
- Safety: a rune is hidden when the game does not report your maximum health (no health check means no risk)
- Safety: an item whose cooldown has not started yet is never shown as ready (in Forever potion cooldowns start at once, so a potion comes back after 2 minutes, also in the same fight)
- The regen text turns gold during the five-second rule even when the gold strip is switched off
- Settings: "+" on a bar length shorter than one icon makes the bar longer instead of switching to auto
- Settings: dropdowns near the bottom of the screen open upwards instead of off screen
- Item list: equipped gear is recognised the same way as by the icons
- Less work in raids: only your own casts are watched
- `/fmf log on` with a full log says so instead of claiming to record
- In-game help lists `probe 5sr` and `log on|off|clear`; Russian texts use one form of address

**Full Mana Forever 0.7.0**

- New: five-second rule on the mana bar. After a spell that costs mana, a thin gold strip and the seconds at the end of the bar count down the 5 seconds of reduced regen. Wands, potions and food do not start it.
- New: the mana regen running right now, per second, under the mana numbers ("14.8/s"). During the five-second rule it turns gold and shows what still runs while you cast: 0 without talents, more with talents, Innervate or gear. It also works in combat.
- New: mana text like the game's "Status Text": numeric value, percentage, both or none.
- New: `/fmf log on` / `off` records what the game reports (casts, mana costs, regen) for bug reports.
- The five-second rule and the regen can be switched off under "Mana bar with markers", and both have their own text size (60–200 %). "Reset size" resets these text sizes too.
- Test mode and an unlocked frame show the five-second rule too (it runs in a loop), so it can be seen and placed.
- Mana bar markers stay inside the bar: the one where the icon lights up is thick and bright, the others thin (before, it stuck out at the sides).

**Full Mana Forever 0.6.10**

- Fixed: items above your level (for example Mana Potion before level 22) are no longer suggested; the strongest potion you can actually drink is shown instead
- Item list: items above your level say which level they need

**Full Mana Forever 0.6.9**

- New: "Reset size" button (under the size settings) and `/fmf reset size`: icon size, icon spacing, bar thickness and bar length go back to the defaults (position, colors and layout stay)
- Settings window reworked:
  - all -/+ buttons in one column, values in one column, all dropdowns the same width
  - -/+ are greyed out when they would not change anything
  - bar length: + from "auto" starts at the auto length instead of 20; going below the icon size returns to "auto"
  - new section "Visibility" on the right: "Show only in combat" and solo / party / raid
  - consumables with nothing in the bags (or switched off) take one line instead of two
  - tooltips on the settings; clicking a checkbox label toggles it
  - the "Drinking" explanation is easier to read
  - the settings window and the item list are no longer see-through
- Item list: keeps its place and scroll position when you change the language; wider, so "up to N" and "not in bags" no longer overlap in long languages, and nothing is cut off at the right edge at any UI scale
- Trinkets & gear: says "nothing equipped" instead of "none in bags"

**Full Mana Forever 0.6.8**

- Faster: about 27 times less memory churn and half the work per update
- Safer: if the game's mana check stops working, icons stay hidden instead of lighting up at full mana
- One broken item or group no longer hides all the other icons
- Own items: the amount must be a whole number from 1 to 99999; an own entry for a known item replaces it in that category instead of showing twice, keeps the rune health check and the sleep warning, and without a category it stays in its own one
- Equal restore: Dreamless Sleep is never suggested over a normal potion
- Item list: updates after /fmf item and /fmf item clear, the scrollbar can be dragged, no hidden frames pile up anymore
- Mana bar: shows empty instead of full if mana cannot be read; the mana numbers come back after a loading screen
- Old FMF_* macros: removal is retried when macro data loads later than login
- Settings: only one dropdown open at a time, the window comes to the front when clicked, long status lines no longer overlap, picking the current layout or language no longer rebuilds the window
- Texts: unused strings removed, the "Add own item" hint and /fmf help updated (category argument)
- Automated tests (tests/run.lua), not part of the release zip

**Full Mana Forever 0.6.7**

- Fixed: after locking, the icons no longer jump away from where you placed them (row and column layout); the frame is now pinned by its top-left corner
- Removed: FMF_* macros. A macro cannot see your mana, so it could not match the icon; put your potions on the action bar directly
- Old FMF_* macros are deleted once (out of combat) for everyone who had the option switched on
- Settings: the "Drinking" explanations no longer mention macros
- New option "Show": solo / in a party / in a raid, any combination (works together with "Only in combat")

**Full Mana Forever 0.6.6**

- New layout: icons in a column with a vertical mana bar on the left or right (the bar empties from the top down)
- New look: icons with a thin dark frame, soft shadow and light from the top; outlined count
- Mana bar redrawn: gradient fill, glass highlight, shadow, outlined numbers and markers
- Mana bar options: color (4 colors), thickness, length (auto or fixed); auto length no longer changes with the number of icons
- Icon spacing option
- Mana bar markers for every potion step: long marker = the icon lights up, short ones = a stronger potion becomes the best fit
- "Potion choice" and "Threshold" merged into one setting "Drinking": No waste / More per fight / Strongest only, with a short explanation
- FMF_Potion macro in "No waste" and "More per fight" drinks the weakest potion first (macros cannot see mana; the weakest never overflows); "Strongest only" keeps the strongest first
- Fixed: the status line named the strongest potion with the threshold of the weakest
- Settings window in two columns: display and look on the left, consumables on the right

**Full Mana Forever 0.6.5**

- New option: mana bar under or above the icons (shown only while the mana bar is on)
- Empty-group placeholders in test/unlock mode now show the group's own item icon (greyed) instead of a question mark

**Full Mana Forever 0.6.4**

- Item list: visible scrollbar with a draggable thumb (mouse wheel works on the list and on the bar)
- CurseForge project ID added to the TOC

**Full Mana Forever 0.6.3**

- Icons for mana potions, runes, mage gems, other mana consumables and equipped gear, shown only when ready and your mana deficit is large enough
- Potion choice by deficit (strongest potion that will not overflow) or always the strongest
- Threshold modes: no waste (maximum) / most per fight (average)
- Rune health safety margin
- Mana bar with markers and current value
- Optional auto macros; the potion macro chains potions strongest to weakest
- Item list with per-item on/off and custom items per category
- /fmf hold, 10 languages
