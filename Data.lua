local _, ns = ...

-- Each group is one icon slot. Groups with a shared cooldown (potions, runes, gems) can
-- stack several items in the slot: the strongest one that fits the missing mana is shown.
-- Other groups show the first item in this order that you carry (or have equipped and ready).
-- min/max = mana restored (threshold: deficit >= max, or >= average in "More per fight")
-- pct    = share of the maximum mana instead of min/max (Forever items)
-- hpCost = maximum health the item costs (runes); icon also needs enough HP
-- hpCrit = health a critical hit of the item costs (runes); enough HP must stay after it too
-- hpCostPct = health cost as a share of the maximum health
-- defaultOff = not suggested until the player ticks it in the item list
-- pvp    = only usable in battlegrounds
-- class  = only this class can use it (group or item); hidden for everyone else
-- same   = a second item ID of the same item (same name and effect): one row in the item list,
--          switched on/off with it, counted with it
-- Every value below was checked against the Wowhead Forever database (build 1.60.1) and the
-- game's own item texts (12 Oct 2026).
ns.GROUPS = {
  {
    key = "potion", -- shared potion cooldown (2 min; every item below, the draughts too, read
                    -- from the game's item cooldowns on 14 Oct 2026)
    items = {
      { id = 13444, min = 1350, max = 2250 },  -- Major Mana Potion (1350-2250)
      { id = 18253, min = 1440, max = 1760 },  -- Major Rejuvenation Potion (1440-1760 mana + health)
      { id = 17351, min = 980, max = 1260, pvp = true }, -- Major Mana Draught (980-1260, battlegrounds)
      { id = 13443, min = 900, max = 1500 },  -- Superior Mana Potion (900-1500)
      { id = 18841, min = 900, max = 1500 },  -- Combat Mana Potion (900-1500, same spell as Superior)
      { id = 9144, min = 1, max = 1875, defaultOff = true }, -- Wildvine Potion (1-1875 mana + health: may give almost nothing)
      { id = 20002, min = 2100, max = 2100, defaultOff = true, sleep = true }, -- Greater Dreamless Sleep Potion (2100 over 12 s asleep)
      { id = 12190, min = 1200, max = 1200, defaultOff = true, sleep = true }, -- Dreamless Sleep Potion (1200 over 12 s asleep)
      { id = 6149, min = 700, max = 900 },   -- Greater Mana Potion (700-900)
      { id = 17352, min = 560, max = 720,  pvp = true }, -- Superior Mana Draught (560-720, battlegrounds)
      { id = 3827, min = 455, max = 585 },   -- Mana Potion (455-585)
      { id = 3385, min = 280, max = 360 },   -- Lesser Mana Potion (280-360)
      { id = 287969, min = 280, max = 360, same = 3385 }, -- Lesser Mana Potion (Forever copy, level 1)
      { id = 2455, min = 140, max = 180 },   -- Minor Mana Potion (140-180)
      { id = 287968, min = 140, max = 180, same = 2455 }, -- Minor Mana Potion (Forever copy, level 1)
      { id = 2456, min = 90, max = 150 },   -- Minor Rejuvenation Potion (90-150 mana + health)
    },
  },
  {
    key = "rune", -- own cooldown (2 min)
    items = {
      -- self damage: up to about 1200 HP, a rare critical hit twice that
      { id = 12662, min = 900, max = 1500, hpCost = 1250, hpCrit = 2500 },  -- Demonic Rune
      { id = 20520, min = 900, max = 1500, hpCost = 1250, hpCrit = 2500 },  -- Dark Rune
    },
  },
  {
    key = "gem", -- conjured mage gems (2 min), soulbound to the mage
    class = "MAGE",
    items = {
      { id = 8008, min = 1000, max = 1200 },   -- Mana Ruby (1000-1200)
      { id = 8007, min = 775, max = 925 },    -- Mana Citrine (775-925)
      { id = 5513, min = 550, max = 650 },    -- Mana Jade (550-650)
      { id = 5514, min = 375, max = 425 },    -- Mana Agate (375-425)
    },
  },
  {
    key = "herb", -- other consumables with mana; items have different cooldowns
    preferReady = true,
    items = {
      { id = 11952, min = 394, max = 456 },   -- Night Dragon's Breath (394-456 mana + health)
      { id = 213564, min = 300, max = 300, class = "MAGE" }, -- Scroll of Minor Evocation (300 over 4 s, 8 min)
      { id = 275688, pct = 0.20, hpCostPct = 0.20 }, -- Power Recycler (20 % max health into 20 % max mana, 2 min, Forever)
    },
  },
  {
    key = "gear", -- use effects of equipped items, each with its own cooldown
    equipped = true,
    items = {
      { id = 18371, min = 1250, max = 1250 }, -- Mindtap Talisman (trinket, 1250 over 10 s, costs 60 Intellect for 2 min; scan 11 Nov)
      { id = 11819, min = 630, max = 630 },   -- Second Wind (trinket, 63 mana a second for 10 s; scan 11 Nov)
      { id = 14152, min = 375, max = 625, class = "MAGE" }, -- Robe of the Archmage (mage chest, 375-625, 5 min)
      { id = 23027, min = 500, max = 500 },   -- Warmth of Forgiveness (trinket, 500, 3 min)
      { id = 7515, min = 400, max = 1200, class = "MAGE" }, -- Celestial Orb (off-hand, 400-1200, "Classes: Mage")
      { id = 20512, min = 319, max = 361, class = "PALADIN" }, -- Sanctified Orb (paladin trinket, 319-361, 5 min; quest reward)
      { id = 9397, min = 300, max = 340 },    -- Energy Cloak (back, 300-340, 10 min; use effect new in Forever)
      { id = 18637, min = 228, max = 380 },   -- Major Recombobulator (trinket, 228-380 mana + health, 5 min)
      { id = 7507, min = 80, max = 240, class = "MAGE" }, -- Arcane Orb (off-hand, 80-240, "Classes: Mage")
      { id = 7508, min = 80, max = 240, class = "MAGE" }, -- Ley Orb (off-hand, 80-240, "Classes: Mage")
      { id = 20525, min = 400, max = 400 },   -- Earthen Sigil (trinket, 400 over 10 s, 3 min)
      { id = 15866, min = 250, max = 250, class = "DRUID" }, -- Veildust Medicine Bag (off-hand, 250 over 15 s)
      { id = 4381, min = 96, max = 160 },   -- Minor Recombobulator (trinket, 96-160 mana + health, 5 min)
      -- Burst of Knowledge (trinket, spells cost 150 less for 10 s, 6 min): saves about three
      -- spells' worth, like Eureka!; "save": the list says it saves, not restores (1.0 review)
      { id = 11832, min = 450, max = 450, save = true },
      -- Robes of Insight (chest, spells cost 200 less for 12 s, 10 min): the same count, three spells
      { id = 940, min = 600, max = 600, save = true },
    },
  },
  {
    -- must stay the last group: its extra icons (one per ready spell) follow it in the row
    key = "spell", -- own spells that give or save mana (ns.SPELLS), each with its own cooldown
    spells = true,
    items = {},
  },
}

-- Own spells that give or save mana. Every ready one gets its own icon (up to SPELL_ICONS),
-- in this order; texts and cooldowns read in Forever.
-- id: any rank; the player's own rank is found by name in the spell book.
-- cd: seconds, used in combat where the game's cooldown is secret (the game's base cooldown
-- is preferred when it can be read). thr: default mana% at or below which it lights up (each
-- spell has its own, set in the item list): late for big refills, early for small savings.
-- "fit": the mana it gives (from its description) must fit into the missing mana and it costs
-- that much health (Life Tap). afterUse: the cooldown starts only when the buff is used up by
-- the next spell. talent: learned through a talent. racial: shown only to that race (known).
ns.SPELL_ICONS = 3
ns.SPELLS = {
  { key = "evocation",  id = 12051,   class = "MAGE",    cd = 480, thr = 0.35 }, -- +1500 % regen for 8 s
  { key = "innervate",  id = 29166,   class = "DRUID",   cd = 360, thr = 0.40 }, -- +400 % regen for 20 s
  { key = "manatide",   id = 16190,   class = "SHAMAN",  cd = 300, thr = 0.60, talent = true }, -- group mana
  { key = "leyline",    id = 1259705, cd = 120, thr = 0.70, racial = true }, -- Skyborne: +100 % regen
  { key = "innerfocus", id = 14751,   class = "PRIEST",  cd = 180, thr = 0.75, talent = true, afterUse = true },
                                                  -- next spell free; its cooldown starts when the buff is used
  { key = "eureka",     id = 1259823, cd = 120, thr = 0.90, racial = true }, -- Gnome: 3 spells 10 % cheaper
  { key = "lifetap",    id = 1454,    class = "WARLOCK", fit = true }, -- health to mana
  -- Undead priest (Forever): health into mana over 15 s, 10 min; like Life Tap, with the health check.
  -- A number under minFit in its text is not its mana (text unknown here): then no icon.
  { key = "darksacrifice", id = 1277324, class = "PRIEST", cd = 600, fit = true, racial = true, minFit = 100 },
}

-- Spells of many mana costs (25 to about 2000), read from the game at login: marks for the mana
-- warnings in the chat. An ID the game does not know is skipped.
ns.MANA_RULER = {
  133, 143, 145, 3140, 8400, 8401, 8402, 10148, 10149, 10150, 10151, 25306,   -- 30-410
  116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304,          -- 25-290
  1449, 8437, 8438, 8439, 10201, 10202,                                       -- 75-390
  2120, 2121, 8422, 8423, 10215, 10216,                                       -- 195-990
  10, 6141, 8427, 10185, 10186, 10187,                                        -- 320-1400
  11366, 12505, 12522, 12523, 12524, 12525, 12526, 18809,                     -- 125-440
  1459, 1460, 1461, 10156, 10157,                                             -- up to about 1500
  2054, 2055, 6063, 6064, 2060, 10963, 10964, 10965, 25314,                   -- 155-710
  596, 996, 10960, 10961, 25316,                                              -- 410-1070
  1243, 1244, 1245, 2791, 10937, 10938,                                       -- up to about 1700
  740, 8918, 9862, 9863, 16914, 17401, 17402,                                 -- 375-1500
  1126, 5232, 6756, 5234, 8907, 9884, 9885,
  5740, 6219, 11677, 11678, 1949, 11683, 11684,                               -- 295-1300
  706, 1086, 11733, 11734, 11735,                                             -- up to about 1600
  331, 332, 547, 913, 939, 959, 8005, 10395, 10396, 25357,                    -- 25-620
  635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292,                       -- 35-710
}

-- Almanac Forever (optional addon, a data library): items it knows and this file does not are
-- added to their group, switched off until the player ticks them and marked in the item list.
-- Values of this file are never replaced. Nothing here is needed: without the library, with an
-- unknown format or with broken data everything stays as it is. Formats 1 and 2 are read.
-- never taken from the library (reviewed and dropped):
ns.ALMANAC_SKIP = {
  [23578] = true, -- Diet McWeaksauce: an item of a test realm, never in the live game
  [288897] = true, -- Superior Mana Potion, a second item: not available to players
  [255663] = true, -- Windstone: one zone, very little mana
  -- consumables from a quest, gone after one or two uses
  [3087] = true,   -- Mug of Shimmer Stout
  [15723] = true,  -- Tea with Sugar
  [274935] = true, -- Tessa's Tonic
  [14894] = true,  -- Lily Root: needs Lei of Lilies equipped, and gear is not changed in a fight
}
local ALMANAC_GROUP = { potion = "potion", rune = "rune", gear = "gear", save = "gear", other = "herb" }
local CLASSES = { MAGE = true, PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true, WARLOCK = true,
  HUNTER = true, WARRIOR = true, ROGUE = true }
local function Num(v, lo, hi) return type(v) == "number" and v >= lo and v <= hi and v or nil end
local function AlmanacEntry(id, a)
  if type(id) ~= "number" or type(a) ~= "table" or ns.ALMANAC_SKIP[id] then return end
  local key = ALMANAC_GROUP[a.kind]
  if not key then return end
  local it = { id = id, defaultOff = true, almanac = true }
  it.pct = Num(a.pct, 0.001, 1)
  if not it.pct then
    it.min, it.max = Num(a.min, 0, 100000), Num(a.max, 1, 100000)
    if not (it.min and it.max) or it.min > it.max then return end
  end
  it.hpCost, it.hpCostPct = Num(a.hpCost, 1, 100000), Num(a.hpCostPct, 0.001, 1)
  if key == "rune" and not (it.hpCost or it.hpCostPct) then return end -- no health check: not taken
  if key == "rune" and it.hpCost then it.hpCrit = it.hpCost * 2 end -- a rune's hit can be critical
  if a.class ~= nil then
    if not CLASSES[a.class] then return end
    it.class = a.class
  end
  it.pvp = a.pvp == true or nil
  it.save = a.save == true or nil
  return key, it
end
-- Format 2 holds facts about every item with mana in its texts; taken is only what this addon
-- can show: a use effect with a cooldown that restores the player's own mana (an amount or a
-- share), or makes all spells cheaper by an amount. Effects bound to a place or to other gear,
-- regen boosts and anything else stay out.
local function AlmanacEntry2(id, a)
  if type(id) ~= "number" or type(a) ~= "table" or ns.ALMANAC_SKIP[id] then return end
  if a.when ~= "use" or (a.target ~= "self" and a.target ~= "friendly") then return end
  if not Num(a.cd, 1, 864000) or a.requires ~= nil or (a.zone ~= nil and a.pvp ~= true) then return end
  local it = { id = id, defaultOff = true, almanac = true }
  local cut = Num(a.costCut, 1, 100000)
  if cut then
    if a.costCutFor ~= "all" or a.min ~= nil or a.pct ~= nil then return end
    local casts = Num(a.costCutCasts, 1, 3) or 3 -- saves about three spells' worth, or fewer
    it.min, it.max, it.save = cut * casts, cut * casts, true
  else
    it.pct = Num(a.pct, 0.001, 1)
    if not it.pct then
      it.min, it.max = Num(a.min, 1, 100000), Num(a.max, 1, 100000)
      if not (it.min and it.max) or it.min > it.max then return end
    end
  end
  it.hpCost, it.hpCostPct = Num(a.hpCost, 1, 100000), Num(a.hpCostPct, 0.001, 1)
  if a.kind == "rune" and not (it.hpCost or it.hpCostPct) then return end -- no health check: not taken
  if a.kind == "rune" and it.hpCost then it.hpCrit = it.hpCost * 2 end -- a rune's hit can be critical
  local key = (a.slot ~= nil and "gear") or (a.kind == "potion" and "potion") or (a.kind == "rune" and "rune") or "herb"
  if a.class ~= nil then
    if not CLASSES[a.class] then return end
    it.class = a.class
  end
  it.pvp = a.pvp == true or nil
  return key, it
end
-- once per login; returns how many items were added and the date of the data
function ns.MergeAlmanac()
  if ns.almanac then return ns.almanac.added, ns.almanac.built end
  ns.almanac = { added = 0 }
  local lib = _G.AlmanacForever
  if type(lib) ~= "table" or type(lib.GetManaItems) ~= "function" then return 0 end
  local ok, items, built, format = pcall(lib.GetManaItems, lib)
  if not ok or (format ~= 1 and format ~= 2) or type(items) ~= "table" then return 0 end
  local entry = format == 2 and AlmanacEntry2 or AlmanacEntry
  local groups, known = {}, {}
  for _, g in ipairs(ns.GROUPS) do
    groups[g.key] = g
    for _, it in ipairs(g.items) do known[it.id] = true end
  end
  local ids = {}
  for id in pairs(items) do if type(id) == "number" and not known[id] then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local okE, key, it = pcall(entry, id, items[id])
    if okE and key and groups[key] then
      table.insert(groups[key].items, it)
      ns.almanac.added = ns.almanac.added + 1
    end
  end
  if type(built) == "string" and #built <= 20 then ns.almanac.built = built end
  return ns.almanac.added, ns.almanac.built
end
