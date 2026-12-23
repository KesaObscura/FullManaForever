-- Full Mana Forever
-- Shows a mana consumable only when it is off cooldown AND your mana deficit is at
-- least what it restores (maximum by default, average in "More per fight"). Current mana is a secret value in Forever, so the addon
-- never reads it: a step curve is handed to UnitPowerPercent and the engine returns a
-- secret alpha that is applied straight to a frame. Nested frames multiply their alpha,
-- which gives "ready AND deficit big enough (AND enough HP for runes)".
-- Verified in the Forever beta: item cooldowns and max mana are readable in combat,
-- UnitPowerPercent works with a ColorCurve on a 0..1 scale.

local ADDON, ns = ...
local L = ns.L
ns.VERSION = "1.1.4"
-- the commit a zip was built from: git fills it in when it packs the zip (export-subst)
local build = "$Format:%h$"
ns.BUILD = build:find("^%$") == nil and build ~= "" and build or nil
-- "0.9.15 (e2035ae)"; the bare version when run from the repository
function ns.VersionText() return ns.BUILD and (ns.VERSION .. " (" .. ns.BUILD .. ")") or ns.VERSION end
local PREFIX = "|cff4fa3ffFMF|r: "
local MANA = 0 -- Enum.PowerType.Mana
local MAX_LAYERS = 6 -- items stacked in one slot (one per distinct restore value)
local MAX_RESTORE = 99999 -- sanity limit for own items

local DEFAULTS = {
  point      = { "CENTER", "UIParent", "CENTER", 0, -120 }, -- turned into TOPLEFT on first load
  locked     = true,
  onlyCombat = false,
  showIcons  = true,    -- false: no icons and no markers at all, only the bar and its texts (0.9.5)
  iconsCombat = false,  -- icons (and the potion sound) only in combat; bar and texts stay (0.9.5)
  fadeAlpha  = 1,       -- bar and its texts out of combat (1: no fading; 0.9.4, asked for in a comment)
  fadeFull   = true,    -- fade only while the mana is full: back as soon as mana is spent (like the retail display)
  fadeCombat = false,   -- with fadeFull: also in combat (0.9.5; full decided by the curve there too)
  cdShow = 5,           -- seconds before its cooldown ends an icon already shows (grey, counting down); 0: off
  showSolo   = true,    -- where to show: alone / in a party / in a raid (any combination)
  showParty  = true,
  showRaid   = true,
  pickMode   = "fit",   -- "fit": strongest item that does not overflow / "strongest": always the best
  thresholdMode = "max", -- "max": no waste / "avg": more drinks per fight
  showBar    = true,
  fsr        = true,    -- five-second rule countdown on the mana bar
  regenText  = true,
  oomChat    = "off",   -- mana warnings to the group chat: off / party / raid / auto (0.9.10)
  oomLow     = true,    -- "Low mana!" below oomLowAt of the mana
  oomLowAt   = 0.30,
  oomOut     = true,    -- "Out of mana!" below oomOutAt, or when a cast fails for lack of mana
  oomOutAt   = 0.05,
  oomLowText = "",      -- the player's own words for the warnings; empty: the addon's (1.0.2)
  oomOutText = "",
  fullTimer  = true,    -- "~27 s" to full mana next to the regen, out of combat (0.9.7)
  fullTimerCombat = false, -- the same in a fight, as an estimate (0.9.15, asked for by a player)
  barMarks   = "all",   -- marks on the bar: all / main (one per icon) / potions / none (0.9.18)
  drinkHint  = false,   -- "Drink" under the regen out of combat while the mana is low (0.9.17)
  drinkAt    = 0.5,     -- ... at or below this share of the mana
  showNews   = true,    -- a short "what's new" window after an update (0.9.17)
  regenPlus  = true,    -- in a fight the blessing's and totem's "+" next to the regen (0.9.15)
  potionSound = false,  -- a short sound when the mana potion cooldown is over
  potionSoundKind = "drop", -- which one: "drop" / "crystal" / "glass" (Sounds/, tools/sound.py)
  fsrNum     = true,    -- the rule's seconds next to the strip (off: only the strip, 0.9.0)
  fsrWhole   = true,    -- the rule's seconds as 5, 4, 3 ... (false: tenths, 4.3)    -- current mana regen next to the mana bar (also without the bar)
  textFree   = false,   -- mana numbers, rule seconds and regen can be dragged (frame unlocked)
  textPoints = {},      -- [mana|fsr|regen] = { x, y }: dragged text centers, UIParent units
  manaTextOn = true,    -- mana numbers at the bar (also without the bar)
  manaText   = "number", -- how: "number" / "percent" / "both"
  manaScale  = 1,       -- text size of the mana numbers
  fsrScale   = 1.3,     -- text size of the rule's seconds (the smallest text before 0.9.1)
  regenScale = 1,       -- text size of the regen number
  barPosition = "below", -- horizontal layout: "below" / "above" the icons
  vertical   = false,   -- icons in a column, mana bar standing next to them
  barSide    = "left",  -- vertical layout: bar "left" / "right" of the icons
  iconGrow   = "normal", -- "normal": icons grow right (down); "reverse": left (up) from the far end (0.9.6)
  barThickness = 16,
  barLength  = 0,       -- 0 = auto: room for every group switched on (at least 3)
  barColor   = "blue",
  barBorder  = true,    -- the dark outline and shadow around the bar (0.9.13, asked for in a comment)
  barStyle   = "full",  -- "full" / "markers": no fill and no background, only the markers, the
                        -- five-second strip and the texts (to lay over another mana bar, 0.9.0)
  barFree    = false,   -- the bar has its own place, apart from the icons (0.9.0)
  barPoint   = nil,     -- { left, top } of the free bar, UIParent units
  onTop      = false,   -- frame drawn in the HIGH strata, above unit frames (0.9.0)
  iconGap    = 6,
  iconSize   = 48,
  runeMargin = 0.30, -- health% that must remain AFTER the rune hit (also Life Tap)
  spellThr = {},        -- [spell key] = mana% at or below which it lights up (else the spell's default)
  spellOff = {},        -- [spell key] = true: switched off in the item list
  enabled    = { potion = true, rune = true, gem = true, herb = true, gear = true, spell = true },
  disabled   = {},    -- [itemID] = true: never suggest this item
}

-- account-wide, the same for every character and profile
local ACCOUNT_DEFAULTS = {
  language   = "auto",
  debug      = false,
  custom     = {},    -- { {id=, max=, group=}, ... } own items, highest priority in their group
}

local db, acct, anchor -- db: the profile in use (see Profiles.lua); acct: FullManaForeverDB
local buttons = {}
local lists = {}
local warned = {}

------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------
local function Print(msg, ...)
  if select("#", ...) > 0 then msg = msg:format(...) end
  print(PREFIX .. msg)
end
ns.Print = Print

local loggedOnce = {}
local function Debug(key, msg)
  -- into a running /fmf log once per key and session (0.9.20: what happens in raids)
  if not loggedOnce[key] and ns.DiagLog then loggedOnce[key] = true; ns.DiagLog("debug " .. key .. ": " .. msg) end
  if acct and acct.debug and not warned["d:" .. key] then
    warned["d:" .. key] = true
    Print("|cffff9900debug|r " .. msg)
  end
end

-- where bugs go: named in help, after /fmf probe and with the first warning (0.9.3)
local BUG_URL = "https://github.com/KesaObscura/FullManaForever/issues"
ns.BUG_URL = BUG_URL
local bugLinkShown = false
local function BugLink()
  Print(L.bugReport:format(BUG_URL))
end

local function WarnOnce(key, msg)
  -- /fmf selftest while it runs: its errors are collected instead of printed
  if ns.selfTestNote then ns.selfTestNote(msg) return end
  if not warned[key] then
    warned[key] = true
    Print("|cffff4444" .. msg .. "|r")
    if not bugLinkShown then bugLinkShown = true; BugLink() end
  end
end

local function IsSecret(v)
  return issecretvalue ~= nil and issecretvalue(v) or false
end
-- a size or place read back from the game; nil for a secret one (seen in game, 16 Dec: the frame
-- on the screen and its texts can answer with secret numbers)
function ns.Plain(v)
  if IsSecret(v) or type(v) ~= "number" then return nil end
  return v
end

local function CopyDefaults(src, dst)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then
        dst[k] = {}
        CopyDefaults(v, dst[k])
      elseif k ~= "custom" and k ~= "point" and k ~= "disabled" then
        CopyDefaults(v, dst[k])
      end
    elseif dst[k] == nil or type(dst[k]) ~= type(v) then
      -- missing, or a value of the wrong type (a file edited by hand): the default (0.9.2)
      dst[k] = v
    end
  end
end

-- own items as saved: anything that is not { id = number, max = number } is dropped, so a
-- damaged file never stops the addon at login (0.9.2)
local function CleanCustom(list)
  for k = #list, 1, -1 do
    local c = list[k]
    if type(c) ~= "table" or type(c.id) ~= "number" or type(c.max) ~= "number"
      or (c.group ~= nil and type(c.group) ~= "string") then
      table.remove(list, k)
    end
  end
end

local fullLists = {}

local playerClass
function ns.PlayerClass()
  if not playerClass then
    local ok, _, file = pcall(UnitClass, "player")
    if ok and file and not (issecretvalue and issecretvalue(file)) then playerClass = file end
  end
  return playerClass
end

-- group/item restricted to another class? (unknown class -> allow)
function ns.ForMyClass(x)
  if not x or not x.class then return true end
  local c = ns.PlayerClass()
  return not c or c == x.class
end

-- lists[i]: what the icons may use (enabled only); fullLists[i]: everything, for the item list window
local candStamp = {} -- per group: tick in which BandCandidates was computed

-- flags of a known item that an own entry for the same id keeps (warnings, safety)
local INHERIT = { "sleep", "pvp", "class", "hpCost", "hpCostPct", "hpCrit" } -- not pct: an own amount replaces it

function ns.RebuildLists()
  pcall(ns.MergeAlmanac) -- items of the optional data library, once
  local own, known = {}, {} -- own: [group key][id] = true
  for _, g in ipairs(ns.GROUPS) do
    own[g.key] = {}
    for _, it in ipairs(g.items) do known[it.id] = it end
  end
  for _, c in ipairs(acct.custom) do
    local mine = own[c.group or "potion"]
    if mine then mine[c.id] = true end
    local base = known[c.id]
    if base then
      for _, k in ipairs(INHERIT) do c[k] = base[k] end
    end
  end
  for i, group in ipairs(ns.GROUPS) do
    local full, active = {}, {}
    for _, c in ipairs(acct.custom) do
      if (c.group or "potion") == group.key then
        c.custom = true
        full[#full + 1] = c
      end
    end
    -- an own entry for a known item replaces it in the same group (no double row/layer)
    for _, it in ipairs(group.items) do
      if ns.ForMyClass(it) and not own[group.key][it.id] then full[#full + 1] = it end
    end
    for _, it in ipairs(full) do
      if ns.IsItemEnabled(it) then active[#active + 1] = it end
    end
    fullLists[i], lists[i] = full, active
  end
  wipe(candStamp)
end

function ns.FullList(i) return fullLists[i] or {} end

-- how many of an item's other IDs (Data.lua "same") are in the bags
function ns.CopyCount(it)
  local n = 0
  for _, g in ipairs(ns.GROUPS) do
    for _, c in ipairs(g.items) do
      if c.same == it.id then
        local k = C_Item.GetItemCount(c.id)
        if not IsSecret(k) and k then n = n + k end
      end
    end
  end
  return n
end

-- db.disabled[id]: true = off, false = on (overrides defaultOff), nil = item default
function ns.IsItemEnabled(it)
  local state = db.disabled[it.same or it.id]
  if state == nil then return not it.defaultOff end
  return not state
end

function ns.SetItemEnabled(id, on)
  db.disabled[id] = not on
  ns.RebuildLists()
end

-- solo / party / raid filter; unknown or unreadable group state -> show
local function GroupAllowed()
  local okR, raid = pcall(IsInRaid)
  local okG, group = pcall(IsInGroup)
  if not okR or not okG or IsSecret(raid) or IsSecret(group) then return true end
  if raid then return db.showRaid end
  if group then return db.showParty end
  return db.showSolo
end

local bgTick, bgKind -- asked once per update tick
local candTick = 0
local function InBattleground()
  if bgTick == candTick then return bgKind == "pvp" end
  bgKind = nil
  if IsInInstance then bgKind = select(2, IsInInstance()) end
  bgTick = candTick
  return bgKind == "pvp"
end
-- inside any instance (the answer of this tick's battleground check)
function ns.InInstance()
  InBattleground()
  return bgKind ~= nil and bgKind ~= "none"
end

------------------------------------------------------------------------
-- level requirement: an item you cannot use yet is never suggested.
-- The required level comes from the game's item data (the "Requires Level" line);
-- while the game has not loaded an item yet, it is not hidden.
------------------------------------------------------------------------
local reqLevel, reqAsked = {}, {} -- [itemID] = required level (0 = none) / load requested
local playerLevel                 -- read once per tick; nil = unknown -> no level filter

function ns.RequiredLevel(id)
  local v = reqLevel[id]
  if v ~= nil then return v end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not info then reqLevel[id] = 0 return 0 end
  local ok, name, _, _, _, minLevel = pcall(info, id)
  if ok and name and type(minLevel) == "number" and not IsSecret(minLevel) then
    reqLevel[id] = minLevel
    return minLevel
  end
  if not reqAsked[id] and C_Item and C_Item.RequestLoadItemDataByID then
    reqAsked[id] = true
    pcall(C_Item.RequestLoadItemDataByID, id)
  end
end

local function ReadPlayerLevel()
  local ok, lvl = pcall(UnitLevel, "player")
  if ok and type(lvl) == "number" and not IsSecret(lvl) and lvl > 0 then return lvl end
end

-- the level this item still needs, or nil when you can use it (or nothing is known)
function ns.LevelTooLow(it)
  local lvl = playerLevel or ReadPlayerLevel()
  if not lvl then return nil end
  local need = ns.RequiredLevel(it.id)
  if need and need > lvl then return need end
end

-- skipped everywhere: battleground-only items outside battlegrounds, items above your level
local function Usable(it, bg)
  return (bg or not it.pvp) and not ns.LevelTooLow(it)
end

------------------------------------------------------------------------
-- item state (readable in combat, verified in the beta)
------------------------------------------------------------------------
local CooldownState

local function IsEquipped(id)
  if C_Item.IsEquippedItem then return C_Item.IsEquippedItem(id) end
  return IsEquippedItem and IsEquippedItem(id)
end
ns.IsEquipped = IsEquipped

local OwnedItem -- the group's one item (below: it needs the amounts)

-- returns ready, secondsLeft
-- seconds; anything this short is the cooldown a wand shot puts on every item (and spell), not
-- the item's own (mana items have minutes). Bows and melee swings put none;
-- 5 s leaves room for slow wands.
local SHORT_CD = 5
local longUntil = {} -- [item] = GetTime() when its own (long) cooldown ends
local longStart = {} -- [item] = start of that cooldown (for the countdown on the icon)
-- the last short cooldown seen on any item: the game puts it on spells too, where it cannot be
-- read in combat, so the spell icon borrows it for its sweep
local lockStart, lockDur
local ReadCooldown
ReadCooldown = function(id)
  local s, d, enable = C_Container.GetItemCooldown(id)
  if IsSecret(s) or IsSecret(d) or IsSecret(enable) then
    -- 1.0 review: a cooldown seen running before still counts (a potion drunk before the
    -- cooldown turned secret must not light up again); unknown: ready, as before
    local own = longUntil[id]
    local left = own and own - GetTime() or 0
    Debug("cdsecret", "item cooldown is secret - last known end used")
    if left > 0.05 then return false, left end
    return true, 0
  end
  if s and d and d > 0 and d <= SHORT_CD and s + d > GetTime() then lockStart, lockDur = s, d end
  if s and d and d > SHORT_CD then longUntil[id], longStart[id] = s + d, s end
  -- the game may report a wand shot's short cooldown while the item's own still runs
  local own = longUntil[id]
  if own and d and d <= SHORT_CD then
    local left = own - GetTime()
    if left > 0.05 then return false, left end
    longUntil[id] = nil
  end
  -- a few seconds: a wand shot, not the item's own cooldown; counting it hid every potion
  -- while wanding (the icon shows the short wait as a sweep instead, see ApplySweep)
  if d and d > 0 and d <= SHORT_CD then return true, 0 end
  -- enable 0: the cooldown waits for something (e.g. the end of combat) before it runs
  if enable == 0 or enable == false then return false, (d and d > 0) and d or 0, true end
  if not s or not d or d == 0 then return true, 0 end
  local left = s + d - GetTime()
  return left <= 0.05, math.max(left, 0)
end

-- the same item is asked 2-3 times per tick (icons, bar markers, sound): read it once per tick
-- (0.9.2). The cache is one reused table per item, nothing is allocated in steady state.
local cdCache = {}
CooldownState = function(id)
  local c = cdCache[id]
  if not c then c = {}; cdCache[id] = c end
  if c.tick ~= candTick or c.at ~= GetTime() then
    c.tick, c.at = candTick, GetTime()
    c.ready, c.left, c.waits = ReadCooldown(id)
  end
  return c.ready, c.left, c.waits
end
ns.CooldownState = function(id) return CooldownState(id) end

-- a cooldown starts: read the items in the bags at once. Between two ticks a wand shot can
-- replace the potion's 2 min cooldown by its own short one, and a long cooldown never seen
-- would leave the potion lit while it waits (0.9.2)
local cdFrame = CreateFrame("Frame")
cdFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")
cdFrame:SetScript("OnEvent", function()
  if not db then return end
  for i = 1, #ns.GROUPS do
    for _, it in ipairs(lists[i] or {}) do
      local n = C_Item.GetItemCount(it.id)
      if not IsSecret(n) and n and n > 0 then ReadCooldown(it.id) end
    end
  end
end)

-- shown on the icons: ready, or its own cooldown ends within db.cdShow seconds (then the icon
-- is grey and counts down). Returns show, secondsLeft (0 when ready)
local function Soon(id)
  local ready, left, waits = CooldownState(id)
  if ready then return true, 0 end
  local x = db.cdShow or 0
  if not waits and x > 0 and left and left > 0 and left <= x then return true, left end
  return false, left
end

-- start and duration of an item's own cooldown (for the countdown), nil when unknown
local function OwnCooldown(id)
  local fin, st = longUntil[id], longStart[id]
  if fin and st and fin > GetTime() then return st, fin - st end
end

-- start, duration of a short item cooldown (wand shot) that is still running, else nil
local function ShortCooldown(id)
  local s, d = C_Container.GetItemCooldown(id)
  if IsSecret(s) or IsSecret(d) or not s or not d or d <= 0 or d > SHORT_CD then return nil end
  if s + d <= GetTime() then return nil end
  return s, d
end

-- restore used for thresholds: max ("No waste") or average ("More per fight")
-- pct: a share of the maximum mana (Restored Mana Potion); max mana is readable in combat
local function Restore(it)
  if it.pct then
    local m = UnitPowerMax("player", MANA)
    if IsSecret(m) or not m or m <= 0 then return 0 end
    return it.pct * m
  end
  if db.thresholdMode == "avg" and it.min then return (it.min + it.max) / 2 end
  return it.max
end

-- health% (0..1) an item needs before use: its cost plus runeMargin, and for runes also a
-- critical hit plus ns.CRIT_RESERVE. nil: no health cost; false: maximum health unknown
ns.CRIT_RESERVE = 0.05 -- share of the maximum health that must stay after a rune's rare critical hit
local function HpThreshold(it, maxHP)
  if it.hpCostPct then return it.hpCostPct + db.runeMargin end
  if not it.hpCost then return nil end
  if IsSecret(maxHP) or not maxHP or maxHP <= 0 then return false end
  local t = it.hpCost / maxHP + db.runeMargin
  if it.hpCrit then t = math.max(t, it.hpCrit / maxHP + ns.CRIT_RESERVE) end
  return t
end
ns.HpThreshold = HpThreshold

-- mana% (0..1) at or below which the whole item fits into the missing mana
local function Threshold(item, maxMana)
  local t = 1 - Restore(item) / maxMana
  if t < 0 then return 0 end
  if t > 1 then return 1 end
  return t
end

-- the items of a group stack in its slot by the mana they restore ("bands")
local function CanBand(group)
  return not group.spells
end

-- how much health an item asks for, to compare two of the same amount: none first, unknown last
function ns.HpNeed(it)
  local t = HpThreshold(it, UnitHealthMax("player"))
  return t or (t == false and math.huge or 0)
end

-- strongest first; equal restore: never the sleep potion, then the one that asks for less health,
-- then list order (own items first)
local function ByRestore(a, b)
  if a.r ~= b.r then return a.r > b.r end
  if (a.it.sleep and true) ~= (b.it.sleep and true) then return not a.it.sleep end
  local ha, hb = ns.HpNeed(a.it), ns.HpNeed(b.it)
  if ha ~= hb then return ha < hb end
  return a.idx < b.idx
end

-- carried (or worn) and usable: how many, else nil
function ns.Carried(it, equipped, bg)
  if equipped then return IsEquipped(it.id) and 1 or nil end
  -- the count first: the level check asks the game about the item, which is wasted (and may
  -- go to the server) for the many items not in the bags (0.9.2)
  local n = C_Item.GetItemCount(it.id)
  if IsSecret(n) then
    -- never seen in Forever; assume the item is there rather than hide the group
    if not Usable(it, bg) then return nil end
    Debug("countsecret", "item count is secret")
    return 1
  end
  return n and n > 0 and Usable(it, bg) and n or nil
end

-- costs more health than the character can ever have to spare: it never lights up
function ns.NeverLights(it)
  if not it.hpCost and not it.hpCostPct then return false end
  local t = HpThreshold(it, UnitHealthMax("player"))
  return t and t >= 1 or false
end

-- the item of a group when only one counts ("Strongest only", preview, status): ready before
-- nearly ready before cooling, never the sleep potion while there is another, one that can light up at all, then
-- the most mana; equal: the one that asks for less health, then list order (own items first)
OwnedItem = function(i)
  local group, bg = ns.GROUPS[i], InBattleground()
  local best, bestN, bestRank, bestR
  for _, it in ipairs(lists[i]) do
    local n = ns.Carried(it, group.equipped, bg)
    if n then
      local soon, left = Soon(it.id)
      local rank = (ns.NeverLights(it) and 0 or 8) + (soon and (left <= 0 and 4 or 2) or 0) + (it.sleep and 0 or 1)
      local r = Restore(it)
      if not best or rank > bestRank or (rank == bestRank and (r > bestR
        or (r == bestR and ns.HpNeed(it) < ns.HpNeed(best)))) then
        best, bestN, bestRank, bestR = it, n, rank, r
      end
    end
  end
  return best, bestN
end

-- the items a slot can show, strongest first, one per distinct restore: the ready ones; while
-- none is ready those that are nearly so.
-- Called several times per tick (icons, bar, options), so the result is computed once
-- per tick and all tables are reused: nothing is allocated in steady state.
local candRes, candAll, candPool, seen = {}, {}, {}, {}

local function BandCandidates(i)
  local res = candRes[i]
  if res and candStamp[i] == candTick then return res end
  res = res or {}
  candRes[i] = res
  local all = candAll[i] or {}
  candAll[i] = all
  local pool = candPool[i] or {}
  candPool[i] = pool
  wipe(res); wipe(all); wipe(seen)
  local bg, equipped, ready = InBattleground(), ns.GROUPS[i].equipped, false
  for idx, it in ipairs(lists[i]) do
    local n = ns.Carried(it, equipped, bg)
    if n and not ns.NeverLights(it) then
      local show, left = Soon(it.id)
      if show and left <= 0 then ready = true end
      if show then
        local e = pool[#all + 1] or {}
        pool[#all + 1] = e
        e.it, e.n, e.r, e.idx, e.left = it, n, Restore(it), idx, left
        all[#all + 1] = e
      end
    end
  end
  table.sort(all, ByRestore)
  for _, c in ipairs(all) do
    if not (ready and c.left > 0) and not seen[c.r] and #res < MAX_LAYERS then seen[c.r] = true; res[#res + 1] = c end
  end
  candStamp[i] = candTick
  return res
end

-- the mana% at which the group's first icon appears (for status + bar ticks)
local tickSpells = {} -- reused list of the spells that get a mark on the bar
local function FirstThreshold(i, maxMana)
  local group = ns.GROUPS[i]
  if db.pickMode == "fit" and CanBand(group) then
    local c = BandCandidates(i)
    if #c > 0 then return Threshold(c[#c].it, maxMana) end
    return nil
  end
  local item = OwnedItem(i)
  return item and not ns.NeverLights(item) and Threshold(item, maxMana) or nil
end

-- the lowest level that unlocks an item of this group you carry (nil: none waits for a level)
function ns.BlockedLevel(i)
  local need
  for _, it in ipairs(lists[i]) do
    local n = C_Item.GetItemCount(it.id)
    if not IsSecret(n) and n and n > 0 then
      local lv = ns.LevelTooLow(it)
      if lv and (not need or lv < need) then need = lv end
    end
  end
  return need
end

-- why nothing of a group counts although something is carried: "off" (switched off in the item
-- list), "pvp" (only in battlegrounds), nil: nothing carried
function ns.CarriedAside(i)
  local equipped, why = ns.GROUPS[i].equipped, nil
  for _, it in ipairs(ns.FullList(i)) do
    if ns.IsItemEnabled(it) then
      if ns.Carried(it, equipped, true) then return "pvp" end
    else
      local n = equipped and (IsEquipped(it.id) and 1 or 0) or C_Item.GetItemCount(it.id)
      if not IsSecret(n) and n and n > 0 then why = "off" end
    end
  end
  return why
end

-- status for the options window
function ns.GetStatus(i)
  local item, n = OwnedItem(i)
  if not item then return nil end
  if db.pickMode == "fit" and CanBand(ns.GROUPS[i]) then
    local c = BandCandidates(i)
    if #c > 0 then item, n = c[#c].it, c[#c].n end
  end
  local ready, left = CooldownState(item.id)
  local maxMana = UnitPowerMax("player", MANA)
  local thr, hpThr
  if not IsSecret(maxMana) and maxMana and maxMana > 0 then
    thr = Threshold(item, maxMana)
  end
  hpThr = HpThreshold(item, UnitHealthMax("player")) or nil
  return item, n, ready, left, thr, hpThr
end

------------------------------------------------------------------------
-- curves (the engine compares, we never see the value)
------------------------------------------------------------------------
local function Scale() return ns.scale100 and 100 or 1 end -- /fmf scale: until the next loading only
local EPS = 0.0001

-- alpha 1 while lo < mana% <= hi (lo = nil: from 0), 0 elsewhere
local function BandCurve(lo, hi)
  local c = C_CurveUtil.CreateColorCurve()
  c:SetType(Enum.LuaCurveType.Step)
  if lo and lo >= 0 and lo >= hi then
    c:AddPoint(0, CreateColor(1, 1, 1, 0)) -- an empty band: never shown
    return c
  end
  if lo and lo >= 0 then
    c:AddPoint(0, CreateColor(1, 1, 1, 0))
    c:AddPoint((lo + EPS) * Scale(), CreateColor(1, 1, 1, 1))
  else
    c:AddPoint(0, CreateColor(1, 1, 1, 1))
  end
  if hi < 1 then
    c:AddPoint((math.max(hi, 0) + EPS) * Scale(), CreateColor(1, 1, 1, 0))
  end
  return c
end

local function ManaCurve(threshold) return BandCurve(nil, threshold) end

-- alpha 0 while health% < threshold, 1 at or above it
local function HealthCurve(threshold)
  local c = C_CurveUtil.CreateColorCurve()
  c:SetType(Enum.LuaCurveType.Step)
  c:AddPoint(0, CreateColor(1, 1, 1, 0))
  if threshold < 1 then
    c:AddPoint(math.max(threshold, 0) * Scale(), CreateColor(1, 1, 1, 1))
  end
  return c
end

local powerVariant, healthVariant

-- two argument orders were seen during the beta; the working one is remembered and
-- probed again whenever it stops working (e.g. after a client patch)
local function TryPower(v, curve)
  if v == 1 then return pcall(UnitPowerPercent, "player", MANA, false, curve) end
  return pcall(UnitPowerPercent, "player", MANA, curve)
end

local function TryHealth(v, curve)
  if v == 1 then return pcall(UnitHealthPercent, "player", false, curve) end
  return pcall(UnitHealthPercent, "player", curve)
end

local function EngineColor(try, variant, curve)
  if variant then
    local ok, r = try(variant, curve)
    if ok and type(r) == "table" then return r, variant end
  end
  for v = 1, 2 do
    if v ~= variant then
      local ok, r = try(v, curve)
      if ok and type(r) == "table" then return r, v end
    end
  end
end

local function PowerColor(curve)
  local r, v = EngineColor(TryPower, powerVariant, curve)
  if r then
    if v ~= powerVariant then Debug("pv" .. v, "UnitPowerPercent variant " .. v) end
    powerVariant = v
    return r
  end
  powerVariant = nil
  WarnOnce("power", L.warnPower)
end

local function HealthColor(curve)
  local r, v = EngineColor(TryHealth, healthVariant, curve)
  if r then healthVariant = v return r end
  healthVariant = nil
  WarnOnce("health", L.warnHealth)
end

-- Numeric step curves for the mana: the engine answers with a (secret) number that goes straight
-- into SetAlpha (seen in game, 17 Nov: steps right, in the first call form). A colour curve
-- answers with a new colour object on every call (about 1.3 KB each, many per second), so the
-- numeric form is used while it works; the colour form stays as the fallback.
local numericAt = 0 -- not used before this time: a few seconds after a failed reading
local function NumCurve(...)
  local c = C_CurveUtil.CreateCurve()
  c:SetType(Enum.LuaCurveType.Step)
  local pts = select("#", ...)
  for i = 1, pts, 2 do c:AddPoint((select(i, ...)), (select(i + 1, ...))) end
  return c
end
-- alpha of frame from a numeric curve over the mana; false when that form does not work here
local function NumAlpha(frame, ncurve)
  if not ncurve or GetTime() < numericAt then return false end
  local ok, a = TryPower(1, ncurve)
  if ok and (type(a) == "number" or IsSecret(a)) and pcall(frame.SetAlpha, frame, a) then return true end
  numericAt = GetTime() + 5
  Debug("numeric", "numeric curves do not work: colour curves are used, next try in 5 s")
  return false
end
-- the numeric twin of BandCurve (alpha 1 while lo < mana% <= hi)
local function BandNum(lo, hi)
  if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType) then return nil end
  local ok, c = pcall(function()
    if lo and lo >= 0 and lo >= hi then return NumCurve(0, 0) end
    local s = Scale()
    if lo and lo >= 0 then
      if hi < 1 then return NumCurve(0, 0, (lo + EPS) * s, 1, (math.max(hi, 0) + EPS) * s, 0) end
      return NumCurve(0, 0, (lo + EPS) * s, 1)
    end
    if hi < 1 then return NumCurve(0, 1, (math.max(hi, 0) + EPS) * s, 0) end
    return NumCurve(0, 1)
  end)
  return ok and c or nil
end

-- applies the engine's (secret) alpha; without a usable answer the frame gets failAlpha.
-- Mana and HP gates fail closed (0): a hidden icon costs nothing, a wrong one wastes a potion.
local function ApplyAlpha(frame, color, failAlpha)
  if color then
    local ok, _, _, _, a = pcall(color.GetRGBA, color)
    if ok and pcall(frame.SetAlpha, frame, a) then return end
    WarnOnce("setalpha", L.warnAlpha)
  end
  frame:SetAlpha(failAlpha)
end

------------------------------------------------------------------------
-- frames
------------------------------------------------------------------------
local PLACEHOLDER = {
  potion = "Interface\\Icons\\INV_Potion_76",
  rune   = "Interface\\Icons\\INV_Misc_Rune_04",
  gem    = "Interface\\Icons\\INV_Misc_Gem_Ruby_01",
  herb   = "Interface\\Icons\\INV_Misc_QuestionMark",
  gear   = "Interface\\Icons\\INV_Jewelry_Talisman_07",
}
-- one near-white colour for every marker (0.9.1): six group colours were never explained,
-- and gold / green / red already mean the five-second rule and the regen; blue and teal
-- vanished on a blue bar. The shape tells the rest: thick where an icon lights up, thin
-- where a stronger item becomes the best fit
local TICK_WHITE = { 0.95, 0.95, 0.88 }
local TICK_COLOR = setmetatable({}, { __index = function() return TICK_WHITE end })
ns.BAR_COLORS = {
  { key = "blue",   top = { 0.30, 0.62, 1.00 }, bottom = { 0.06, 0.28, 0.78 } },
  { key = "light",  top = { 0.55, 0.85, 1.00 }, bottom = { 0.15, 0.50, 0.85 } },
  { key = "purple", top = { 0.72, 0.52, 1.00 }, bottom = { 0.38, 0.18, 0.78 } },
  { key = "teal",   top = { 0.35, 0.95, 0.85 }, bottom = { 0.05, 0.55, 0.55 } },
}

local function BarColor()
  for _, c in ipairs(ns.BAR_COLORS) do
    if c.key == db.barColor then return c end
  end
  return ns.BAR_COLORS[1]
end

-- 1 px frame around a region, drawn just outside it
local function Border(owner, region, layer, r, g, b, a, out)
  out = out or 1
  local t = {}
  local function edge(p1, p2, x1, y1, x2, y2, w, h)
    local e = owner:CreateTexture(nil, layer, nil, 7)
    e:SetColorTexture(r, g, b, a)
    e:SetPoint(p1, region, p1, x1, y1)
    e:SetPoint(p2, region, p2, x2, y2)
    if w then e:SetWidth(w) else e:SetHeight(h) end
    t[#t + 1] = e
  end
  edge("TOPLEFT", "TOPRIGHT", -out, out, out, out, nil, 1)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", -out, -out, out, -out, nil, 1)
  edge("TOPLEFT", "BOTTOMLEFT", -out, out, -out, -out, 1, nil)
  edge("TOPRIGHT", "BOTTOMRIGHT", out, out, out, -out, 1, nil)
  return t
end

-- outlined text. The game's own outlined font objects keep the whole font family (Latin,
-- Cyrillic, Korean, Chinese). Setting a font file by hand keeps only that one file: fine for
-- digits, but letters of other alphabets turn into boxes, so text with letters (lettersToo) is
-- never switched to a single file. "GameFontHighlightSmallOutline" has no outline in this client,
-- so the small texts take the game's small outlined family (same size, with a shadow).
local OUTLINED = {
  GameFontHighlightSmall = "SystemFont_Shadow_Small_Outline",
  GameFontNormalSmall = "SystemFont_Shadow_Small_Outline",
}
local function OutlineFont(fs, template, lettersToo)
  local obj = template and (_G[OUTLINED[template] or ""] or _G[template .. "Outline"])
  if obj then fs:SetFontObject(obj) return end
  if lettersToo then return end
  pcall(function()
    local file, cur = fs:GetFont()
    if file then fs:SetFont(file, cur, "OUTLINE") end
  end)
end

-- one layer = one item icon inside a slot; its alpha is the item's mana band.
-- Everything that belongs to the icon (frame, shine, count) lives inside the layer,
-- so an icon that is "off" leaves nothing behind on the screen.
local function CreateLayer(parent)
  local l = CreateFrame("Frame", nil, parent)
  l:SetAllPoints()
  l.shadow = l:CreateTexture(nil, "BACKGROUND")
  l.shadow:SetPoint("TOPLEFT", -3, 3)
  l.shadow:SetPoint("BOTTOMRIGHT", 3, -3)
  l.shadow:SetColorTexture(0, 0, 0, 0.45)
  l.icon = l:CreateTexture(nil, "ARTWORK")
  l.icon:SetAllPoints()
  l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- the game blocks items for a moment after each wand shot: the icon stays (the potion
  -- fits, stop shooting and drink) and a sweep shows the wait, like on the action bar
  local okCd, sweep = pcall(CreateFrame, "Cooldown", nil, l, "CooldownFrameTemplate")
  if okCd and sweep then
    sweep:SetAllPoints(l.icon)
    if sweep.SetHideCountdownNumbers then sweep:SetHideCountdownNumbers(true) end
    if sweep.SetDrawEdge then sweep:SetDrawEdge(false) end
    if sweep.SetDrawBling then sweep:SetDrawBling(false) end -- no flash after every shot
    l.sweep = sweep
  end
  -- "/fmf hold": the word on a held potion. Inside the layer, so the mana band hides it
  -- together with the icon; its own frame, so the sweep cannot cover it
  local holdTop = CreateFrame("Frame", nil, l)
  holdTop:SetAllPoints()
  holdTop:SetFrameLevel((l:GetFrameLevel() or 1) + 2)
  l.holdText = holdTop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  OutlineFont(l.holdText, "GameFontNormal", true)
  l.holdText:SetTextColor(1, 1, 1) -- white: gold already means the five-second rule (0.9.1)
  l.holdText:SetPoint("CENTER")
  l.holdText:Hide()
  -- soft light from the top that fades out downwards: a slightly "glassy" icon. A flat
  -- strip left a hard line in the middle that looked like a half-full icon
  l.shine = l:CreateTexture(nil, "ARTWORK", nil, 2)
  l.shine:SetPoint("TOPLEFT")
  l.shine:SetPoint("TOPRIGHT")
  l.shine:SetColorTexture(1, 1, 1, 1)
  if not pcall(l.shine.SetGradient, l.shine, "VERTICAL", CreateColor(1, 1, 1, 0),
      CreateColor(1, 1, 1, 0.14)) then
    l.shine:Hide() -- no hard line without a gradient
  end
  -- the frame of the game's action buttons (0.9.11); a thin dark frame without it
  local frameTex = l:CreateTexture(nil, "OVERLAY", nil, 1)
  if ns.Skin and ns.Skin.Atlas(frameTex, "UI-HUD-ActionBar-IconFrame") then
    frameTex:SetPoint("TOPLEFT", l, "TOPLEFT", -1, 1)
    frameTex:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", 2, -2)
    l.frameTex = frameTex
  else
    frameTex:Hide()
    Border(l, l, "OVERLAY", 0, 0, 0, 1, 1)
    l.inner = Border(l, l, "OVERLAY", 1, 1, 1, 0.12, 0)
  end
  l.count = l:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  l.count:SetPoint("BOTTOMRIGHT", -2, 2)
  OutlineFont(l.count, "NumberFontNormal")
  l.glow = l:CreateTexture(nil, "OVERLAY")
  l.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  l.glow:SetBlendMode("ADD")
  l.glow:SetVertexColor(0.3, 0.7, 1)
  l.glow:SetPoint("CENTER")
  local ag = l.glow:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  -- a calm pulse (0.9.1): a deep fast one was soon not seen any more
  a:SetFromAlpha(1)
  a:SetToAlpha(0.6)
  a:SetDuration(0.9)
  ag:Play()
  -- one short flash when the item's own cooldown is over and it lights up (0.9.1)
  l.flash = l:CreateTexture(nil, "OVERLAY", nil, 6)
  l.flash:SetAllPoints(l.icon)
  l.flash:SetColorTexture(1, 1, 1, 1)
  l.flash:SetBlendMode("ADD")
  l.flash:SetAlpha(0)
  local fg = l.flash:CreateAnimationGroup()
  local f = fg:CreateAnimation("Alpha")
  f:SetFromAlpha(0.7)
  f:SetToAlpha(0)
  f:SetDuration(0.6)
  fg:SetScript("OnFinished", function() l.flash:SetAlpha(0) end)
  l.flashAG = fg
  l:Hide()
  return l
end

-- [item or spell] = true: was shown counting down (MarkSoon); it may change its layer or button
ns.soonShown = {}
local function CreateButton(layers)
  local b = {}
  b.outer = CreateFrame("Frame", nil, anchor)   -- gate 1: ready (Show/Hide)
  b.layers = {}
  for k = 1, layers do
    -- gate 2: enough health for this item. The stronger item (first) lies on top: it covers a weaker
    -- one that stays lit under it in case the health does not allow the stronger one
    local gate = CreateFrame("Frame", nil, b.outer)
    gate:SetAllPoints()
    gate:SetFrameLevel((b.outer:GetFrameLevel() or 1) + 1 + 2 * (layers - k)) -- 2: the sweep of an icon
    b.layers[k] = CreateLayer(gate) -- gate 3: mana band per item
    b.layers[k].gate = gate
    b.layers[k].soon = ns.soonShown
  end
  b.outer:Hide()
  return b
end

-- "/fmf hold": mana potions are not suggested until the end of the next fight (a fight that
-- is already running counts). Not saved: a reload ends it too. The "Mana potions" switch
-- is left alone.
local held, heldFightSeen = false, false
function ns.IsHeld() return held end
function ns.SetHold(on)
  held = on and true or false
  heldFightSeen = held and InCombatLockdown() and true or false
end

do -- mana warnings to chat: own scope (a Lua chunk holds 200 locals at most)
-- "Low mana!" and "Out of mana!" to the party or raid chat (0.9.10, asked for in a comment),
-- at most every OOM_GAP seconds each. While the game
-- locks addon chat nothing is sent: the player is told once to use the game's /oom emote.
local OOM_GAP = 30
local oomLast, oomToldBlocked
local function ChatLocked()
  local CI = C_ChatInfo
  if CI and CI.InChatMessagingLockdown then
    local ok, v = pcall(CI.InChatMessagingLockdown)
    if ok and not IsSecret(v) and v then return true end
  end
  local RA = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState
  if RA then
    local T = Enum and Enum.AddOnRestrictionType
    local ok, st = pcall(RA, T and T.Chat or 5)
    if not ok or IsSecret(st) then return true end -- the game's answer unreadable: silent
    if type(st) == "number" and st > 0 then return true end
  end
  return false
end
-- party: the party chat (in a raid: the own subgroup); raid: only in a raid; auto: raid chat in a
-- raid, else party chat
local function OomChannel(mode)
  local okR, raid = pcall(IsInRaid)
  local okG, group = pcall(IsInGroup)
  if not okR or not okG or IsSecret(raid) or IsSecret(group) then return nil end
  if InBattleground() then return nil end -- battlegrounds: not tested, nothing is sent
  if mode == "raid" then return raid and "RAID" or nil end
  if mode == "party" then return (raid or group) and "PARTY" or nil end
  if raid then return "RAID" end
  return group and "PARTY" or nil
end
-- Which mana warning is due: two spells of the player's spell book (all ranks) are the
-- measures, one for "out" (cost nearest to OUT_AT of the maximum mana, within half to one and a
-- half of it) and one for "low" (below). No fitting spell: that warning is not available.
-- The measures come from the spell book and from ns.MANA_RULER (Data.lua).
-- The marks are the player's (oomLowAt, oomOutAt); each warning has its own switch.
local function LowAt() local v = db.oomLowAt; return type(v) == "number" and v > 0 and v or 0.30 end
local function OutAt() local v = db.oomOutAt; return type(v) == "number" and v > 0 and v or 0.05 end
local oomBook, oomBookDirty = {}, true -- { { id = spellID, cost = mana }, ... }
local oomLow, oomOut, oomMax -- the two measures { id, cost } and the max mana they were picked for
local oomKey -- the settings they were picked for
local oomSeen, oomRead = 0, 0 -- spell book entries seen at the last read, and when (for the probe)
local function ReadBook()
  local list = {}
  oomSeen = 0
  local book = C_SpellBook
  if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo
    and book.GetSpellBookItemInfo and C_Spell and C_Spell.GetSpellPowerCost) then
    return list
  end
  local seen = {}
  local function Add(id)
    if seen[id] then return end
    seen[id] = true
    local ok, costs = pcall(C_Spell.GetSpellPowerCost, id)
    if not ok or type(costs) ~= "table" then return end
    for _, c in ipairs(costs) do
      if type(c) == "table" and not IsSecret(c.type) and c.type == MANA and not IsSecret(c.cost)
        and type(c.cost) == "number" and c.cost > 0 then
        list[#list + 1] = { id = id, cost = c.cost }
        return
      end
    end
  end
  for _, id in ipairs(ns.MANA_RULER or {}) do Add(id) end
  local future = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  for i = 1, book.GetNumSpellBookSkillLines() do
    local line = book.GetSpellBookSkillLineInfo(i)
    if line and type(line.itemIndexOffset) == "number" and type(line.numSpellBookItems) == "number" then
      for k = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
        local it = book.GetSpellBookItemInfo(k, bank)
        if it and type(it.spellID) == "number" and not it.isPassive and not (future and it.itemType == future) then
          oomSeen = oomSeen + 1
          Add(it.spellID)
        end
      end
    end
  end
  return list
end
-- usable, or unusable only for lack of mana: a spell blocked by something else (a form, a
-- reagent) would never report the mana
local function Measures(id)
  if not (C_Spell and C_Spell.IsSpellUsable) then return false end
  local ok, usable, noMana = pcall(C_Spell.IsSpellUsable, id)
  if not ok or IsSecret(usable) or IsSecret(noMana) then return false end
  return usable == true or noMana == true
end
local oomBad = {} -- spells that turned out to be blocked in a fight: no measures
-- the measure whose cost is nearest to share of the maximum mana, within lo..hi of the maximum
local function Nearest(max, share, lo, hi, above)
  local target, best = max * share, nil
  for _, e in ipairs(oomBook) do
    if not oomBad[e.id] and e.cost >= max * lo and e.cost <= max * hi and (not above or e.cost > above)
      and (not best or math.abs(e.cost - target) < math.abs(best.cost - target)) and Measures(e.id) then
      best = e
    end
  end
  return best
end
local function PickMeasures()
  local max = UnitPowerMax("player", MANA)
  if IsSecret(max) or type(max) ~= "number" or max <= 0 then oomLow, oomOut, oomMax = nil, nil, nil return end
  -- an empty book is read again (every 2 s at most): at login the costs may not be there yet
  local now = GetTime()
  if #oomBook == 0 and now - oomRead >= 2 then oomBookDirty = true end
  local lowAt, outAt = LowAt(), OutAt()
  local key = ("%s:%.3f:%s:%.3f"):format(tostring(db.oomLow ~= false), lowAt, tostring(db.oomOut ~= false), outAt)
  -- a changed book (forms, new ranks) is read again only out of combat, or in a fight while the
  -- list is still empty: each read makes a few hundred tables, and the event can come often
  local read = oomBookDirty and (#oomBook == 0 or not InCombatLockdown())
  if not read and max == oomMax and key == oomKey then return end
  oomKey = key
  if read then
    local ok, list = pcall(ReadBook)
    oomBook = ok and list or {}
    oomBookDirty = false
    oomRead = now
  end
  oomMax = max
  -- "out": within half to one and a half of its mark; "low": down to a third of its mark (a
  -- big mana pool has no spell dear enough), and above the out measure
  oomOut = db.oomOut ~= false and Nearest(max, outAt, outAt * 0.5, outAt * 1.5) or nil
  oomLow = db.oomLow ~= false and Nearest(max, lowAt, lowAt / 3, lowAt * 1.2, oomOut and oomOut.cost) or nil
end
local function NoMana(spellID)
  if not (C_Spell and C_Spell.IsSpellUsable) then return false end
  local ok, _, noMana = pcall(C_Spell.IsSpellUsable, spellID)
  return ok and not IsSecret(noMana) and noMana == true
end
-- a measure picked out of combat may be a spell the game blocks in a fight (it then reports
-- nothing about the mana): it is dropped and the next nearest spell takes its place. One per
-- check, and only for this fight: in a druid's cat or bear form every spell is blocked, and
-- dropping them for the session left the druid without warnings for good (review, 11 Nov).
local function DropBlocked()
  if not InCombatLockdown() then return end
  local bad
  if oomOut and not Measures(oomOut.id) then bad = oomOut
  elseif oomLow and not Measures(oomLow.id) then bad = oomLow end
  if not bad then return end
  oomBad[bad.id] = true
  oomMax = nil -- pick again
  PickMeasures()
end
function ns.ManaWarning()
  PickMeasures()
  DropBlocked()
  if oomOut and NoMana(oomOut.id) then return "out" end
  if oomLow and NoMana(oomLow.id) then return "low" end
  return nil
end
-- for /fmf probe: numbers only
function ns.OomProbe()
  pcall(PickMeasures)
  local usable = 0
  for _, e in ipairs(oomBook) do if Measures(e.id) then usable = usable + 1 end end
  return ("warnings: book=%d withCost=%d usable=%d max=%s low=%s out=%s API=%s"):format(oomSeen, #oomBook, usable,
    tostring(oomMax), oomLow and (oomLow.cost .. "/" .. oomLow.id) or "-", oomOut and (oomOut.cost .. "/" .. oomOut.id) or "-",
    tostring(C_Spell and C_Spell.IsSpellUsable ~= nil))
end
-- for the settings: the shares of the maximum mana the two warnings come at (nil = not available)
function ns.OomInfo()
  local ok = pcall(PickMeasures)
  if not ok or not oomMax then return nil, nil end
  return oomLow and oomLow.cost / oomMax or nil, oomOut and oomOut.cost / oomMax or nil
end

-- the player's own warning text, as the chat takes it: no "|", one line, at most 255 bytes,
-- cut between characters; "" when nothing is left
function ns.CleanOomText(t)
  if type(t) ~= "string" then return "" end
  t = t:gsub("|", ""):gsub("[\r\n\t]", " "):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s%s+", " ")
  if #t > 255 then
    local i = 256
    while i > 1 and t:byte(i) >= 0x80 and t:byte(i) < 0xC0 do i = i - 1 end
    t = t:sub(1, i - 1):gsub("%s+$", "")
  end
  return t
end

-- kind: "out" (default) or "low".
local lowLast
local function OomSend(text, channel)
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send then return false end
  local ok, err = pcall(send, text, channel)
  if ns.DiagLog then ns.DiagLog(("warn sent to %s: %s%s"):format(channel, ok and "ok" or "error ", ok and "" or tostring(err))) end
  if not ok and not oomToldBlocked then Print(L.oomBlocked); oomToldBlocked = true end
  return ok
end
function ns.AnnounceOom(kind)
  kind = kind == "low" and "low" or "out"
  if db[kind == "low" and "oomLow" or "oomOut"] == false then return false end
  local mode = db.oomChat
  if mode ~= "party" and mode ~= "raid" and mode ~= "auto" then return false end
  local now = GetTime()
  if oomLast and now - oomLast < OOM_GAP then return false end -- nothing right after "out"
  if kind == "low" and lowLast and now - lowLast < OOM_GAP then return false end
  local channel = OomChannel(mode)
  if not channel then return false end
  if ChatLocked() then
    if ns.DiagLog then ns.DiagLog("warn " .. kind .. " not sent: chat restricted " .. (ns.DiagChatState and ns.DiagChatState() or "")) end
    if not oomToldBlocked then Print(L.oomBlocked) end
    oomToldBlocked = true
    return false
  end
  if kind == "low" then lowLast = now else oomLast = now end
  -- party and raid chat take addon messages without a key press (quest addons write there;
  -- only SAY, EMOTE and the like need one)
  local own = ns.CleanOomText(db[kind == "low" and "oomLowText" or "oomOutText"])
  return OomSend(own ~= "" and own or (kind == "low" and L.lowMsg or L.oomMsg), channel)
end
local oomFrame = CreateFrame("Frame")
pcall(oomFrame.RegisterEvent, oomFrame, "UI_ERROR_MESSAGE")
pcall(oomFrame.RegisterEvent, oomFrame, "SPELLS_CHANGED")
oomFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
oomFrame:SetScript("OnEvent", function(_, event, a1, a2, a3)
  if event == "SPELLS_CHANGED" then oomBookDirty = true return end
  -- a new fight is a new situation for the group: its first warning is said at once
  if event == "PLAYER_REGEN_ENABLED" then
    oomLast, lowLast = nil, nil
    if next(oomBad) then wipe(oomBad); oomMax = nil end -- blocked spells count again
    -- a book that changed during the fight is read now (once), ready for the next one
    if oomBookDirty and db and db.oomChat ~= nil and db.oomChat ~= "off" then pcall(PickMeasures) end
    return
  end
  if not db or db.oomChat == nil or db.oomChat == "off" then return end
  if not InCombatLockdown() then return end
  local errType, msg = a1, a2
  local hit = false
  if not IsSecret(msg) and type(msg) == "string" and ERR_OUT_OF_MANA and msg == ERR_OUT_OF_MANA then hit = true end
  if not hit and LE_GAME_ERR_OUT_OF_MANA and not IsSecret(errType) and errType == LE_GAME_ERR_OUT_OF_MANA then
    hit = true
  end
  -- a cast failed for lack of mana: "out" when the measure says so (or there is none), else
  -- "low": mana is left, but not for what the player needs
  if hit then
    PickMeasures()
    local out = db.oomOut ~= false and (not oomOut or NoMana(oomOut.id))
    pcall(ns.AnnounceOom, out and "out" or "low")
  end
end)
-- in a fight the state is looked at twice a second: a warning when it turns to "low" or "out"
local oomAcc, oomState = 0, nil
function ns.OomTick(dt)
  oomAcc = oomAcc + (dt or 0)
  if oomAcc < 0.5 then return end
  oomAcc = 0
  if not db or db.oomChat == nil or db.oomChat == "off" or not InCombatLockdown() then oomState = nil return end
  local ok, st = pcall(ns.ManaWarning)
  if not ok then return end
  if st and st ~= oomState then pcall(ns.AnnounceOom, st) end
  oomState = st
end
oomFrame:SetScript("OnUpdate", function(_, dt) ns.OomTick(dt) end)
end

local holdFrame = CreateFrame("Frame")
holdFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
holdFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
holdFrame:SetScript("OnEvent", function(_, event)
  -- the mana buffs' "+" labels next to the regen: shown in a fight; made after a fight when the
  -- game was entered in one
  if ns.BuffPlusShow then ns.BuffPlusShow(event == "PLAYER_REGEN_DISABLED" and db and db.regenPlus ~= false) end
  ns.regenDirty = true
  if event == "PLAYER_REGEN_ENABLED" and ns.MakePlus then pcall(ns.MakePlus) end
  if not held then return end
  if event == "PLAYER_REGEN_DISABLED" then
    heldFightSeen = true
  elseif heldFightSeen then
    ns.SetHold(false)
    Print(L.holdOff)
    if ns.RefreshOptions then ns.RefreshOptions() end
  end
end)

-- mana bar next to the icons, drawn by the engine from the secret value, with ticks.
-- Vertical: the fill stands on the bottom, so spending mana lowers it from the top.
local bar
-- a frame for one text around the bar; dragged centers are saved in screen (UIParent) units,
-- because the frame's own units change with the text size
local TEXT_KEYS = { mana = "manaBox", fsr = "fsrBox", regen = "regenBox" }
local function TextScale(key)
  if key == "fsr" then return db.fsrScale or 1 end
  if key == "regen" then return db.regenScale or 1 end
  return db.manaScale or 1
end

local function CreateTextBox(key, width)
  local box = CreateFrame("Frame", nil, UIParent)
  box:SetSize(width, 16)
  box:SetMovable(true)
  box:SetClampedToScreen(true)
  box:RegisterForDrag("LeftButton")
  box:SetScript("OnDragStart", function(self) ns.dragged = self; self:StartMoving() end)
  box:SetScript("OnDragStop", function(self)
    ns.dragged = nil
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    x, y = ns.Plain(x), ns.Plain(y)
    local scale = ns.Plain(self:GetScale()) or 1
    if x and y then db.textPoints[key] = { x * scale, y * scale } end
    ns.PositionBar()
  end)
  box.bg = box:CreateTexture(nil, "BACKGROUND")
  box.bg:SetAllPoints()
  box.bg:SetColorTexture(0, 0.4, 1, 0.35)
  box.bg:Hide()
  box:Hide()
  return box
end

-- a dragged text's place; a damaged saved value counts as "at the bar"
local function TextPoint(key)
  local p = type(db.textPoints) == "table" and db.textPoints[key]
  if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then return p end
end
local function TextFree(key) return db.textFree and TextPoint(key) ~= nil end

local function CreateBar()
  bar = CreateFrame("StatusBar", nil, anchor)
  bar:SetHeight(14)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  -- the empty part is clearly lighter than the world behind it, so the end is always visible
  bar.bg = bar:CreateTexture(nil, "BACKGROUND")
  bar.bg:SetAllPoints()
  bar.bg:SetColorTexture(0.26, 0.28, 0.34, 0.92)
  bar.shadow = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
  bar.shadow:SetPoint("TOPLEFT", -3, 3)
  bar.shadow:SetPoint("BOTTOMRIGHT", 3, -3)
  bar.shadow:SetColorTexture(0, 0, 0, 0.45)
  local top = CreateFrame("Frame", nil, bar)
  top:SetAllPoints()
  top:SetFrameLevel((bar:GetFrameLevel() or 1) + 3)
  bar.top = top
  -- glass highlight over half of the bar (top half, or left half when vertical)
  bar.gloss = top:CreateTexture(nil, "ARTWORK")
  bar.gloss:SetColorTexture(1, 1, 1, 0.10)
  bar.border = Border(top, bar, "OVERLAY", 0, 0, 0, 1, 1)
  -- the free bar (0.9.0) is dragged by itself while the frame is unlocked
  bar:SetMovable(true)
  bar:SetClampedToScreen(true)
  bar:RegisterForDrag("LeftButton")
  -- a bar next to the icons drags the whole frame, like the icons do (0.9.1)
  bar:SetScript("OnDragStart", function(self)
    if db.locked then return end
    if db.barFree then ns.dragged = self; self:StartMoving() else anchor:GetScript("OnDragStart")(anchor) end
  end)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing() -- also when the bar went back to the icons in mid-drag
    if ns.dragged == anchor or not db.barFree then anchor:GetScript("OnDragStop")(anchor) return end
    ns.dragged = nil
    local l, t = ns.Plain(self:GetLeft()), ns.Plain(self:GetTop())
    if l and t then db.barPoint = { l, t } end
    ns.PositionBar()
  end)
  bar.dragBg = top:CreateTexture(nil, "OVERLAY", nil, 3)
  bar.dragBg:SetPoint("TOPLEFT", -4, 4)
  bar.dragBg:SetPoint("BOTTOMRIGHT", 4, -4)
  bar.dragBg:SetColorTexture(0, 0.4, 1, 0.35)
  bar.dragBg:Hide()
  bar.ticks = {}
  for i = 1, #ns.GROUPS do
    bar.ticks[i] = {}
    local c = TICK_COLOR[ns.GROUPS[i].key] or { 1, 1, 1 }
    for k = 1, MAX_LAYERS do
      local t = { back = top:CreateTexture(nil, "OVERLAY", nil, 1), front = top:CreateTexture(nil, "OVERLAY", nil, 2) }
      t.front:SetColorTexture(c[1], c[2], c[3], 1)
      t.back:SetColorTexture(0, 0, 0, 0.85)
      t.back:SetPoint("TOPLEFT", t.front, "TOPLEFT", -1, 1)
      t.back:SetPoint("BOTTOMRIGHT", t.front, "BOTTOMRIGHT", 1, -1)
      t.back:Hide(); t.front:Hide()
      bar.ticks[i][k] = t
    end
  end
  -- five-second rule: a thin gold strip along the bar that runs out in 5 s
  bar.fsr = CreateFrame("StatusBar", nil, top)
  bar.fsr:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  bar.fsr:SetStatusBarColor(1, 0.82, 0.2)
  bar.fsr:SetMinMaxValues(0, ns.FSR_SECONDS or 5)
  bar.fsr:Hide()
  -- cost of the spell being cast (0.9.15): a darker part at the end of the fill. The dark bar
  -- shows the mana now; the bar over it counts from the cost up, so it ends where the mana will
  -- be after the cast
  bar.costDark = CreateFrame("StatusBar", nil, bar)
  bar.costAfter = CreateFrame("StatusBar", nil, bar)
  for k, b in ipairs({ bar.costDark, bar.costAfter }) do
    b:SetAllPoints()
    b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    b:SetFrameLevel((bar:GetFrameLevel() or 1) + k)
    b:EnableMouse(false)
    b:Hide()
  end
  -- the three texts (mana numbers, the rule's seconds, the regen) live on their own frames:
  -- they show without the bar and can be dragged ("Move texts freely"). Scaling a frame
  -- changes the text size and keeps the game's font family (a font file set by hand would
  -- lose other alphabets)
  bar.manaBox = CreateTextBox("mana", 120)
  bar.fsrBox = CreateTextBox("fsr", 30)
  bar.regenBox = CreateTextBox("regen", 60)
  bar.text = bar.manaBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  OutlineFont(bar.text, "GameFontHighlightSmall")
  -- the first-day note: two gold lines under the mana numbers, on the bar (its alpha)
  bar.tag = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  bar.tag:SetPoint("TOP", bar.text, "BOTTOM", 0, -3)
  bar.tag:SetJustifyH("CENTER")
  bar.tag:Hide()
  -- seconds left of the rule, small and gold at the end of the bar
  bar.fsrText = bar.fsrBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  OutlineFont(bar.fsrText, "GameFontHighlightSmall")
  bar.fsrText:SetTextColor(1, 0.82, 0.2)
  bar.fsrText:Hide()
  -- current regen ("14.8/s"), under the mana numbers or right of the bar
  bar.regen = bar.regenBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  OutlineFont(bar.regen, "GameFontHighlightSmall", true) -- has letters ("/с", "/秒")
  -- regen above normal: a small up arrow after the number, so it is not told by colour alone
  -- time to full mana, after the regen and its arrow (0.9.7)
  bar.fullIn = bar.regenBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  OutlineFont(bar.fullIn, "GameFontHighlightSmall", true)
  bar.fullIn:SetPoint("LEFT", bar.regen, "RIGHT", 18, 0)
  bar.fullIn:SetTextColor(0.8, 0.82, 0.86)
  bar.fullIn:Hide()
  -- "Drink" under the regen between fights while the mana is low (0.9.17)
  bar.drink = bar.regenBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  OutlineFont(bar.drink, "GameFontHighlightSmall", true)
  bar.drink:SetPoint("TOPLEFT", bar.regen, "BOTTOMLEFT", 0, -1)
  bar.drink:SetTextColor(0.45, 0.8, 1)
  bar.drink:Hide()
  bar.regenUp = bar.regenBox:CreateTexture(nil, "OVERLAY")
  bar.regenUp:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
  bar.regenUp:SetSize(16, 16)
  bar.regenUp:SetVertexColor(0.45, 1, 0.45)
  bar.regenUp:SetPoint("LEFT", bar.regen, "RIGHT", 0, 1)
  bar.regenUp:Hide()
  bar.regenDown = bar.regenBox:CreateTexture(nil, "OVERLAY")
  bar.regenDown:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  bar.regenDown:SetSize(16, 16)
  bar.regenDown:SetVertexColor(1, 0.35, 0.3)
  bar.regenDown:SetPoint("LEFT", bar.regen, "RIGHT", 0, -3)
  bar.regenDown:Hide()
  bar:Hide()
  ns.MakePlus()
end

-- the "+" labels of Blessing of Wisdom and Mana Spring Totem (Regen.lua): after the regen text,
-- behind its arrow; under the text when it is right-aligned (nothing may grow into the bar)
function ns.PlacePlus()
  if not (bar and ns.BuffPlusPlace) then return end
  -- with the time to full mana in a fight the labels would run into it: they go under the regen
  local timerInFight = db.regenText and db.fullTimer ~= false and db.fullTimerCombat
  if bar.plusBelow or timerInFight then
    ns.BuffPlusPlace("TOPLEFT", bar.regen, "BOTTOMLEFT", 0, -1)
  else
    ns.BuffPlusPlace("LEFT", bar.regen, "RIGHT", bar.plusDx or 3, 0)
  end
end
function ns.MakePlus()
  if not (bar and ns.BuffPlusCreate) then return end
  local ok, font = pcall(bar.regen.GetFontObject, bar.regen)
  if ns.BuffPlusCreate(bar.regenBox, ok and font or nil) then ns.PlacePlus() end
end

-- colors are re-applied on every layout change (option window, color pick)
local function PaintBar()
  local c = BarColor()
  local tex = bar:GetStatusBarTexture()
  local vertical = db.vertical
  -- "only markers": the fill's colours are fully transparent as well, not only the texture (a
  -- user saw the fill in a druid form; 0.9.6)
  local fa = db.barStyle == "markers" and 0 or 1
  local ok = tex and pcall(function()
    -- horizontal bar: light on top; vertical bar: light on the left
    if vertical then
      tex:SetGradient("HORIZONTAL", CreateColor(c.top[1], c.top[2], c.top[3], fa),
        CreateColor(c.bottom[1], c.bottom[2], c.bottom[3], fa))
    else
      tex:SetGradient("VERTICAL", CreateColor(c.bottom[1], c.bottom[2], c.bottom[3], fa),
        CreateColor(c.top[1], c.top[2], c.top[3], fa))
    end
  end)
  if not ok then bar:SetStatusBarColor(c.top[1], c.top[2], c.top[3], fa) end
  -- the cost part: the bar's own colour, darker; the bar over it like the fill
  bar.costDark:SetStatusBarColor(c.bottom[1] * 0.42, c.bottom[2] * 0.42, c.bottom[3] * 0.5, 1)
  local after = bar.costAfter:GetStatusBarTexture()
  if not (after and pcall(function()
    if vertical then
      after:SetGradient("HORIZONTAL", CreateColor(c.top[1], c.top[2], c.top[3], 1), CreateColor(c.bottom[1], c.bottom[2], c.bottom[3], 1))
    else
      after:SetGradient("VERTICAL", CreateColor(c.bottom[1], c.bottom[2], c.bottom[3], 1), CreateColor(c.top[1], c.top[2], c.top[3], 1))
    end
  end)) then bar.costAfter:SetStatusBarColor(c.top[1], c.top[2], c.top[3], 1) end
  -- "only markers": the fill, background, shadow, gloss and border vanish; the markers, the
  -- five-second strip and the texts stay (laid over another addon's mana bar)
  local full = db.barStyle ~= "markers"
  if tex then tex:SetAlpha(full and 1 or 0) end
  bar.bg:SetShown(full)
  local edged = full and db.barBorder ~= false
  bar.shadow:SetShown(edged)
  bar.gloss:SetShown(full)
  for _, e in ipairs(bar.border) do e:SetShown(edged) end
end

-- the free bar's saved place; a damaged value counts as "next to the icons"
local function BarPoint()
  local p = db.barFree and db.barPoint
  if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then return p end
end

-- strata of the whole display: above unit frames on request. The texts live on their own
-- frames (they show without the bar): they always lie above the bar, not under it (0.9.0)
local function ApplyStrata()
  local strata = db.onTop and "HIGH" or "MEDIUM"
  anchor:SetFrameStrata(strata)
  if not bar then return end
  bar:SetFrameStrata(strata)
  local level = (bar.top:GetFrameLevel() or 1) + 14
  for _, field in pairs(TEXT_KEYS) do
    bar[field]:SetFrameStrata(strata)
    bar[field]:SetFrameLevel(level)
  end
end

-- "412 / 664" (vertical: two lines): the secret current value goes straight into the text
-- mana in percent, 0..100. The value is secret, and x100 is not allowed on it; the game's
-- own curve CurveConstants.ScaleTo100 does the scaling inside the engine. Without it the
-- percentage cannot be shown (nil).
local function ManaPercent()
  local curve = CurveConstants and CurveConstants.ScaleTo100
  if not curve then return nil end
  -- the known argument order first, then the other one (no table: this runs every tick)
  local first = powerVariant or 1
  local ok, r = TryPower(first, curve)
  if ok and r ~= nil and (IsSecret(r) or type(r) == "number") then return r end
  ok, r = TryPower(first == 2 and 1 or 2, curve)
  if ok and r ~= nil and (IsSecret(r) or type(r) == "number") then return r end
end
ns.ManaPercent = ManaPercent

-- mana numbers like the game's "Status Text": number / percentage / both / none.
-- Secret values only go into string.format, never into arithmetic or comparisons.
local textFails, textRetryAt = 0, 0
local function SetBarText(maxMana)
  local mode = db.manaText or "number"
  -- after many failures in a row: try again every 5 s instead of giving up for the session
  if textFails > 20 then
    if GetTime() < (textRetryAt or 0) then return end
    textRetryAt = GetTime() + 5
  end
  local pct = (mode == "percent" or mode == "both") and ManaPercent() or nil
  local ok, text
  if mode == "percent" and pct ~= nil then
    ok, text = pcall(string.format, "%.0f%%", pct)
  elseif mode == "both" and pct ~= nil then
    -- the column has little room beside the bar: two lines there
    ok, text = pcall(string.format, db.vertical and "%.0f%%\n%d / %d" or "%.0f%%   %d / %d",
      pct, UnitPower("player", MANA), maxMana)
  else
    ok, text = pcall(string.format, "%d / %d", UnitPower("player", MANA), maxMana)
  end
  if ok then
    textFails = 0
    bar.text:SetText(text)
  else
    textFails = textFails + 1
    bar.text:SetText("")
    Debug("bartext", "mana text could not be formatted")
  end
end

-- Buttons that are shown (item present and ready) are packed in a row (or a column),
-- so no empty gaps appear for groups you have nothing for. The mana check itself is
-- secret, so a ready item below its threshold still keeps its (invisible) slot.
-- Settings changes call Layout(true); every tick only the set of shown icons is compared
-- auto bar length: room for every group that is switched on and this class can show, and for
-- every own spell that can get an icon (at least 3 icons). It does not follow lit icons, so the
-- bar stays still.
-- icons that can appear: one per group switched on, one per own spell that can get an icon
local function IconSlots()
  local slots = 0
  for _, g in ipairs(ns.GROUPS) do
    -- only groups that are switched on; lit icons never change it (the bar stays still)
    if db.enabled[g.key] and ns.ForMyClass(g) then
      slots = slots + (g.spells and ns.Spells.ActiveCount() or 1)
    end
  end
  return slots
end

local function Span(slots)
  local size, gap = db.iconSize, db.iconGap or 6
  return slots > 0 and size * slots + gap * (slots - 1) or 0
end

function ns.AutoBarLength()
  return Span(math.max(IconSlots(), 3))
end

-- icons stand in the order they light up: the highest threshold first. Mana
-- is secret in combat, so only the game knows which icons are lit; the thresholds come from
-- max mana, which is readable. Every icon is lit from its threshold down to 0 %, so the lit
-- icons always form an unbroken row from the first one: no gaps. The one exception is the
-- health check of runes and Life Tap (health is secret too): too little health hides such an
-- icon in its place. Placing them last would be worse (a lit rune behind an unlit icon with a
-- lower threshold), so they only go last among equal thresholds; then the group order.
local function ByLight(a, b)
  local ta, tb = a.sortThr or -1, b.sortThr or -1
  if ta ~= tb then return ta > tb end
  if (a.hpGated and true) ~= (b.hpGated and true) then return not a.hpGated end
  return a.idx < b.idx
end

local order, lastOrder = {}, {}
function ns.Layout(force)
  if not anchor then return end
  local size, gap, vertical = db.iconSize, db.iconGap or 6, db.vertical
  wipe(order)
  for _, b in ipairs(buttons) do
    if b.outer:IsShown() then order[#order + 1] = b end
  end
  table.sort(order, ByLight)
  local same = #order == #lastOrder
  for k = 1, #order do
    if order[k] ~= lastOrder[k] then same = false end
    lastOrder[k] = order[k]
  end
  for k = #lastOrder, #order + 1, -1 do lastOrder[k] = nil end
  if same and not force then return end
  -- "grow left / up" (0.9.6, asked for in a comment): the icons start at the far end and grow
  -- back; the frame keeps one fixed length (the bar's length while the bar sits at the icons,
  -- else room for every icon that can appear), so the first icon stays at the bar's end
  local reverse = db.iconGrow == "reverse"
  local fixed
  if reverse then
    fixed = math.max(Span(IconSlots()), size)
    if bar and db.showBar and not BarPoint() then
      fixed = math.max(fixed, db.barLength and db.barLength > 0 and db.barLength or ns.AutoBarLength())
    end
  end
  local pos, count = 0, 0
  for _, b in ipairs(buttons) do
    b.outer:SetSize(size, size)
    for _, l in ipairs(b.layers) do
      l.glow:SetSize(size * 1.9, size * 1.9)
      l.shine:SetHeight(size * 0.6)
    end
  end
  for _, b in ipairs(order) do
    b.outer:ClearAllPoints()
    if vertical then
      if reverse then b.outer:SetPoint("BOTTOM", anchor, "BOTTOM", 0, pos)
      else b.outer:SetPoint("TOP", anchor, "TOP", 0, -pos) end
    else
      if reverse then b.outer:SetPoint("RIGHT", anchor, "RIGHT", -pos, 0)
      else b.outer:SetPoint("LEFT", anchor, "LEFT", pos, 0) end
    end
    pos = pos + size + gap
    count = count + 1
  end
  local span = fixed or math.max(pos - gap, size, count == 0 and size * 2 or 0)
  if vertical then anchor:SetSize(size, span) else anchor:SetSize(span, size) end
  if bar then
    local len = db.barLength and db.barLength > 0 and db.barLength or ns.AutoBarLength()
    local thick = db.barThickness or 14
    if vertical then bar:SetSize(thick, len) else bar:SetSize(len, thick) end
    ns.PositionBar()
    ns.PlaceTag()
  end
end

-- bar under/over the icons, or left/right of the column; the label always sits on top
function ns.PositionBar()
  if not bar or not anchor then return end
  local vertical = db.vertical
  local manaFree = TextFree("mana")
  bar:ClearAllPoints()
  anchor.label:ClearAllPoints()
  bar.manaBox:ClearAllPoints()
  bar.text:ClearAllPoints()
  bar.gloss:ClearAllPoints()
  bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
  bar.costDark:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
  bar.costAfter:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
  if vertical then
    if db.barSide == "right" then
      bar:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
    else
      bar:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -6, 0)
    end
    -- the rule's seconds sit above the bar: the frame label (unlocked) goes above them
    local fsrRoom = db.fsr and db.fsrNum ~= false and (math.ceil(14 * (db.fsrScale or 1)) + 4) or 0
    anchor.label:SetPoint("BOTTOM", anchor, "TOP", 0, 8 + fsrRoom)
    -- under the bar the texts are wider than the bar and reach next to the icons. A bar set
    -- shorter than the column of icons that can appear would put them over the last icons:
    -- then they go beside the bar, on the side away from the icons, at its lower end (a fixed
    -- place, counted from every icon that can appear, so they never jump when icons light up)
    bar.regenBox:ClearAllPoints()
    bar.regen:ClearAllPoints()
    bar.plusBelow = false
  local short = not BarPoint() and Span(IconSlots()) > (ns.Plain(bar:GetHeight()) or 0) + 0.5
    if short then
      local right = db.barSide == "right" -- bar right of the icons: texts right of the bar
      local side, edge, dx = right and "LEFT" or "RIGHT", right and "BOTTOMRIGHT" or "BOTTOMLEFT", right and 4 or -4
      local up = math.ceil(14 * (db.regenScale or 1)) + 4 -- the regen line fits under the numbers
      bar.manaBox:SetPoint("BOTTOM" .. side, bar, edge, dx, up)
      bar.text:SetPoint(side, bar.manaBox, side, 0, 0)
      if manaFree then
        bar.regenBox:SetPoint("BOTTOM" .. side, bar, edge, dx, 0)
      else
        bar.regenBox:SetPoint("TOP" .. side, bar.text, "BOTTOM" .. side, 0, -2)
      end
      bar.regen:SetPoint(side, bar.regenBox, side, 0, 0)
      bar.plusBelow = side == "RIGHT" -- right-aligned text: the "+" labels go under it
    else
      bar.manaBox:SetPoint("TOP", bar, "BOTTOM", 0, -4)
      bar.text:SetPoint("TOP", bar.manaBox, "TOP", 0, 0)
      -- the regen sits under the mana numbers, or under the bar when they were dragged away
      if manaFree then
        bar.regenBox:SetPoint("TOP", bar, "BOTTOM", 0, -4)
      else
        bar.regenBox:SetPoint("TOP", bar.text, "BOTTOM", 0, -2)
      end
      bar.regen:SetPoint("TOP", bar.regenBox, "TOP", 0, 0)
    end
    bar.fsr:ClearAllPoints()
    bar.fsr:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    bar.fsr:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bar.fsr:SetWidth(3)
    bar.fsr:SetOrientation("VERTICAL")
    bar.fsrBox:ClearAllPoints()
    bar.fsrBox:SetPoint("BOTTOM", bar, "TOP", 0, 6)
    bar.fsrText:ClearAllPoints()
    bar.fsrText:SetPoint("BOTTOM", bar.fsrBox, "BOTTOM", 0, 0)
    bar.gloss:SetPoint("TOPLEFT")
    bar.gloss:SetPoint("BOTTOMLEFT")
    bar.gloss:SetWidth(math.max(1, (db.barThickness or 14) * 0.45))
  else
    -- the mana numbers sit outside the bar, on the side away from the icons: inside, the
    -- markers and the five-second strip made them hard to read
    if db.barPosition == "above" then
      bar:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 6)
      bar.manaBox:SetPoint("BOTTOM", bar, "TOP", 0, 3)
      bar.text:SetPoint("BOTTOM", bar.manaBox, "BOTTOM", 0, 0)
      anchor.label:SetPoint("BOTTOM", manaFree and bar or bar.text, "TOP", 0, 6)
    else
      bar:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
      bar.manaBox:SetPoint("TOP", bar, "BOTTOM", 0, -3)
      bar.text:SetPoint("TOP", bar.manaBox, "TOP", 0, 0)
      anchor.label:SetPoint("BOTTOM", anchor, "TOP", 0, 8)
    end
    bar.regenBox:ClearAllPoints()
    bar.regenBox:SetPoint("LEFT", bar, "RIGHT", 6, 0)
    bar.regen:ClearAllPoints()
    bar.regen:SetPoint("LEFT", bar.regenBox, "LEFT", 0, 0)
    bar.plusBelow = false
    bar.fsr:ClearAllPoints()
    bar.fsr:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bar.fsr:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    bar.fsr:SetHeight(3)
    bar.fsr:SetOrientation("HORIZONTAL")
    -- left of the bar, outside: inside it would cover the mana numbers at large sizes
    bar.fsrBox:ClearAllPoints()
    bar.fsrBox:SetPoint("RIGHT", bar, "LEFT", -4, 0)
    bar.fsrText:ClearAllPoints()
    bar.fsrText:SetPoint("RIGHT", bar.fsrBox, "RIGHT", 0, 0)
    bar.gloss:SetPoint("TOPLEFT")
    bar.gloss:SetPoint("TOPRIGHT")
    bar.gloss:SetHeight(math.max(1, (db.barThickness or 14) * 0.45))
  end
  -- the free bar has its own place; the texts at the bar follow it
  local free = BarPoint()
  if free then
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", free[1], free[2])
  end
  -- a dragged text keeps its own place (its center stays put when the text size changes)
  local texts = { mana = bar.text, fsr = bar.fsrText, regen = bar.regen }
  for key, field in pairs(TEXT_KEYS) do
    local box, scale = bar[field], TextScale(key)
    box:SetScale(scale)
    if TextFree(key) then
      local p = TextPoint(key)
      box:ClearAllPoints()
      box:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[1] / scale, p[2] / scale)
      texts[key]:ClearAllPoints()
      texts[key]:SetPoint("CENTER", box, "CENTER", 0, 0)
      if key == "regen" then bar.plusBelow = false end
    end
  end
  ns.PlacePlus()
  PaintBar()
  ApplyStrata()
end

-- "Move the bar separately" switched on: the bar keeps the place it has now
function ns.FreeBar(on)
  db.barFree = on
  if on and not BarPoint() and bar then
    local l, t = ns.Plain(bar:GetLeft()), ns.Plain(bar:GetTop())
    if l and t then db.barPoint = { l, t } end
  end
  ns.PositionBar()
  ns.ApplyLock()
end

-- lets go of what is being dragged right now, where it is: a frame that loses the mouse in
-- mid-drag would stick to the cursor
function ns.Drop()
  local d = ns.dragged
  if not d then return end
  d:StopMovingOrSizing()
  d:GetScript("OnDragStop")(d)
end

function ns.ApplyLock()
  local unlocked = not db.locked
  ns.Drop()
  anchor:EnableMouse(unlocked)
  anchor.bg:SetShown(unlocked)
  for _, e in ipairs(anchor.edge or {}) do e:SetShown(unlocked) end
  anchor.label:SetShown(unlocked)
  anchor.lockBtn:SetShown(unlocked)
  anchor.cfgBtn:SetShown(unlocked)
  if bar then
    local drag = unlocked and db.textFree and true or false
    for _, field in pairs(TEXT_KEYS) do
      bar[field]:EnableMouse(drag)
      bar[field].bg:SetShown(drag)
    end
    bar:EnableMouse(unlocked)
    bar.dragBg:SetShown(unlocked and db.barFree and true or false)
  end
  if ns.OptionsLockChanged then ns.OptionsLockChanged() end
end

------------------------------------------------------------------------
-- first acquaintance (fresh install only): a chat line after the login and a note under the
-- bar. acct.intro = { line, noMana, tagSecs, tagFights, page }; each field is cleared once done
------------------------------------------------------------------------
do
local INTRO_PREFIX = "|cff4fa3ffFull Mana Forever|r: "
local TAG_SECS, TAG_FIGHTS = 600, 3
local tagRun, tagLast, tagInFight = 0, nil, false -- unsaved seconds, last tick, shown at fight start
local tagTextAt = 0 -- when the text was last chosen (at most once a second)

function ns.IntroFresh()
  return { line = true, noMana = true, tagSecs = 0, tagFights = 0, page = true }
end

local function Intro() return acct and type(acct.intro) == "table" and acct.intro or nil end

-- the tag shows only in the default kind of layout, locked, out of combat and outside instances
local function TagFits()
  if not (db and bar and db.locked and bar:IsShown()) or InCombatLockdown() then return false end
  local okI, inInst = pcall(ns.InInstance)
  if not okI or inInst then return false end
  local max = ns.Plain(UnitPowerMax("player", MANA))
  if not max or max <= 0 then return false end
  if not db.showBar or db.barStyle ~= "full" then return false end
  if db.barPosition ~= "below" or db.vertical or db.barFree then return false end
  if not db.manaTextOn or TextFree("mana") then return false end
  if (tonumber(db.fadeAlpha) or 1) < 1 then return false end -- a fading bar would take it along
  return db.showIcons ~= false and not db.iconsCombat and not db.onlyCombat
end
ns.TagFits = TagFits

-- nothing carried (also nothing waiting for a level or switched off) and no own spell: the "carry one" text
local function TagText()
  local carried = ns.Spells.FirstKnown() ~= nil
  for i, g in ipairs(ns.GROUPS) do
    if not carried and not g.spells and db.enabled[g.key] and ns.ForMyClass(g) then
      carried = OwnedItem(i) ~= nil or ns.BlockedLevel(i) ~= nil or ns.CarriedAside(i) ~= nil
    end
  end
  -- line 1 gold (the font's colour), line 2 white
  return L.anchor .. "  ·  /fmf\n|cffebebeb" .. (carried and L.introTag or L.introTagNone) .. "|r"
end

function ns.PlaceTag()
  if not bar then return end
  local w = ns.Plain(bar:GetWidth())
  bar.tag:SetWidth(w and math.max(w + 40, 340) or 340)
end

local function EndTag()
  local intro = Intro()
  if intro then intro.tagSecs, intro.tagFights = nil, nil end
  tagRun, tagLast, tagInFight = 0, nil, false
  if bar then bar.tag:Hide() end
end
-- the player opened the settings or typed /fmf unlock or test; a character without mana leaves the note to the others
function ns.EndTag()
  if ns.Plain(UnitPowerMax("player", MANA)) ~= 0 then EndTag() end
end

function ns.UpdateTag()
  local intro = Intro()
  local show = intro and intro.tagSecs and TagFits() or false
  local now = GetTime()
  if show and tagLast then
    local dt = now - tagLast
    if dt > 0 and dt < 1 then tagRun = tagRun + dt end
    if intro.tagSecs + tagRun >= TAG_SECS then EndTag() return end
    if tagRun >= 10 then intro.tagSecs, tagRun = intro.tagSecs + tagRun, 0 end -- saved every 10 s
  end
  local appearing = show and not tagLast
  tagLast = show and now or nil
  if show and (appearing or now - tagTextAt >= 1) then
    tagTextAt = now
    local text = TagText()
    if bar.tag:GetText() ~= text then bar.tag:SetText(text) end
  end
  bar.tag:SetShown(show)
end

-- the chat line: once per account, the no-mana one once on its own
local function IntroLine()
  local intro = Intro()
  if not intro or not (intro.line or intro.noMana) then return end
  local max = ns.Plain(UnitPowerMax("player", MANA))
  if max == 0 then
    if intro.noMana then intro.noMana = nil; print(INTRO_PREFIX .. L.introNoMana) end
  elseif intro.line then
    intro.line, intro.noMana = nil, nil -- a later character without mana gets nothing
    print(INTRO_PREFIX .. L.firstRun)
  end
end

local introStarted, introWaiting = false, false
local function IntroTimerDone()
  if InCombatLockdown() then introWaiting = true return end
  IntroLine()
end
local introFrame = CreateFrame("Frame")
introFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
introFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
introFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
introFrame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    -- 10 s after the first loading screen, after the other addons' lines
    if introStarted or not Intro() then return end
    introStarted = true
    C_Timer.After(10, IntroTimerDone)
  elseif event == "PLAYER_REGEN_DISABLED" then
    tagInFight = bar and bar.tag:IsShown() or false
    if bar then bar.tag:Hide() end
  else
    if introWaiting then introWaiting = false; IntroLine() end
    local intro = Intro()
    if tagInFight and intro and intro.tagFights then
      intro.tagFights = intro.tagFights + 1
      if intro.tagFights >= TAG_FIGHTS then EndTag() end
    end
    tagInFight = false
  end
end)
end

function ns.OnLanguageChanged()
  if not anchor then return end
  anchor.label:SetText(L.anchor)
  anchor.lockBtn:SetLabel(L.btnLock)
  anchor.cfgBtn:SetLabel(L.btnSettings)
end

-- small buttons on the unlocked frame (0.9.1): lock it, or open the settings, without
-- searching for the settings window (it may cover the frame)
local function FrameButton(onClick, title, tip)
  local b = CreateFrame("Button", nil, anchor)
  b:SetHeight(22)
  ns.Skin.RedButton(b) -- the red button of the game's dialogs (0.9.11)
  -- gold text, white under the mouse: like the buttons of the settings and the game's dialogs
  b:SetNormalFontObject("GameFontNormalSmall")
  b:SetHighlightFontObject("GameFontHighlightSmall")
  function b:SetLabel(text)
    self:SetText(text)
    local fs = self:GetFontString()
    -- a secret width: about 7 px a letter
    local w = fs and ns.Plain(fs:GetStringWidth()) or 7 * #tostring(text or ""):gsub("[\128-\191]", "")
    self:SetWidth(math.max(60, math.ceil(w + 16)))
  end
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(title(), 1, 1, 1)
    GameTooltip:AddLine(tip(), 0.82, 0.82, 0.82, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  return b
end

-- The frame changes size whenever icons appear or disappear (and when the frame is
-- unlocked every icon is shown). It is therefore always pinned by its TOPLEFT corner:
-- the first icon stays exactly where you dropped it, whatever the frame size.
local function PinTopLeft()
  local l, t = ns.Plain(anchor:GetLeft()), ns.Plain(anchor:GetTop())
  if not l or not t then
    -- secret sizes: keep the place the game gave the dropped frame; pinned again once readable
    local p, rel, rp, x, y = anchor:GetPoint()
    x, y = ns.Plain(x), ns.Plain(y)
    if x and y and type(p) == "string" and type(rp) == "string" and (rel == nil or rel == UIParent) then
      db.point = { p, "UIParent", rp, x, y }
    end
    return
  end
  anchor:ClearAllPoints()
  anchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
  db.point = { "TOPLEFT", "UIParent", "BOTTOMLEFT", l, t }
end

local function IsPinned(p)
  return p and p[1] == "TOPLEFT" and p[3] == "BOTTOMLEFT"
end

-- the saved frame position; a damaged one (edited file, old bug) goes back to the default
local POINTS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
  RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
local function PlaceAnchor()
  local p = db.point
  if not (type(p) == "table" and POINTS[p[1]] and POINTS[p[3]]
    and type(p[4]) == "number" and type(p[5]) == "number") then
    p = { unpack(DEFAULTS.point) }
    db.point = p
  end
  anchor:ClearAllPoints()
  anchor:SetPoint(p[1], UIParent, p[3], p[4], p[5])
end

function ns.ResetPosition()
  db.point = { unpack(DEFAULTS.point) }
  db.textPoints = {} -- the texts go back to the bar
  db.barPoint = nil  -- a free bar goes back next to the icons (it stays free: drag it again)
  anchor:ClearAllPoints()
  anchor:SetPoint(db.point[1], UIParent, db.point[3], db.point[4], db.point[5])
  PinTopLeft()
  ns.PositionBar()
end

-- icon size, spacing, bar thickness/length and bar text sizes back to the defaults (position stays)
local SIZE_KEYS = { "iconSize", "iconGap", "barThickness", "barLength", "manaScale", "fsrScale", "regenScale" }
function ns.ResetSize()
  for _, k in ipairs(SIZE_KEYS) do db[k] = DEFAULTS[k] end
  ns.Layout(true)
end

local function CreateAnchor()
  anchor = CreateFrame("Frame", "FullManaForeverAnchor", UIParent)
  -- the position is ours (db.point, per profile), not the game's layout cache
  if anchor.SetDontSavePosition then anchor:SetDontSavePosition(true) end
  PlaceAnchor()
  anchor:SetMovable(true)
  anchor:SetClampedToScreen(true)
  anchor:RegisterForDrag("LeftButton")
  anchor:SetScript("OnDragStart", function(self) ns.dragged = self; self:StartMoving() end)
  anchor:SetScript("OnDragStop", function(self)
    ns.dragged = nil
    self:StopMovingOrSizing()
    PinTopLeft()
  end)
  anchor.bg = anchor:CreateTexture(nil, "BACKGROUND")
  anchor.bg:SetPoint("TOPLEFT", -4, 4)
  anchor.bg:SetPoint("BOTTOMRIGHT", 4, -4)
  -- unlocked: a thin blue outline and a faint fill, so the icons and the bar stay easy to see
  -- while placing them (0.9.11; a solid blue box before)
  anchor.bg:SetColorTexture(0.35, 0.65, 1, 0.12)
  anchor.edge = Border(anchor, anchor.bg, "BACKGROUND", 0.35, 0.65, 1, 0.9, 0)
  anchor.label = anchor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  anchor.label:SetPoint("BOTTOM", anchor, "TOP", 0, 6)
  anchor.label:SetText(L.anchor)
  anchor.lockBtn = FrameButton(function()
    db.locked = true
    ns.ApplyLock()
    if ns.RefreshOptions then ns.RefreshOptions() end
  end, function() return L.btnLock end, function() return L.tipBtnLock end)
  anchor.lockBtn:SetPoint("BOTTOMRIGHT", anchor.label, "TOP", -2, 4)
  anchor.cfgBtn = FrameButton(function()
    if ns.ToggleOptions then ns.ToggleOptions(true) end
  end, function() return L.btnSettings end, function() return L.tipBtnSettings end)
  anchor.cfgBtn:SetPoint("BOTTOMLEFT", anchor.label, "TOP", 2, 4)
  anchor.lockBtn:SetLabel(L.btnLock)
  anchor.cfgBtn:SetLabel(L.btnSettings)

  -- one button per group, then the spell group's extra icons (it is the last group, so they
  -- follow it in the row)
  for i = 1, #ns.GROUPS + ns.SPELL_ICONS - 1 do
    local g = ns.GROUPS[i]
    buttons[i] = CreateButton(g and not g.spells and MAX_LAYERS or 1) -- a spell has its icon alone
    buttons[i].idx = i
  end
  CreateBar()
  ns.PositionBar()
  ns.Layout(true)
  ns.ApplyLock()
  -- positions saved before 0.6.7 were CENTER-based: convert once, keeping the spot
  if not IsPinned(db.point) then PinTopLeft() end
end

-- another profile is in use (switch, copy, reset, undo): every part reads it again
local RefreshLibrary -- set with the slash commands below
function ns.ApplyProfile()
  ns.Drop() -- its place belongs to the profile in use until now
  -- a running self-test puts its settings back into the profile it started in first
  if ns.SelfTest then ns.SelfTest("stop") end
  ns.profileGen = (ns.profileGen or 0) + 1 -- open text fields drop what was typed before
  db = ns.Profiles.ActiveTable()
  CopyDefaults(DEFAULTS, db)
  ns.db = db
  ns.RebuildLists()
  ns.InvalidateCurves()
  if anchor then
    PlaceAnchor()
    if not IsPinned(db.point) then PinTopLeft() end
    ns.PositionBar()
    ns.Layout(true)
    ns.ApplyLock()
  end
  if ns.OnProfileChanged then ns.OnProfileChanged() end
  if RefreshLibrary then RefreshLibrary() end
end

------------------------------------------------------------------------
-- update loop
------------------------------------------------------------------------
local function ClearSweep(l)
  if l.sweep and l.sweepStart then
    if l.sweep.Clear then l.sweep:Clear() else l.sweep:SetCooldown(0, 0) end
    l.sweepStart, l.sweepMode = nil, nil
  end
end

-- the sweep is set only when a new cooldown starts, not every tick. mode "lock": a wand shot's
-- short wait, no numbers; "own": the item's or spell's own cooldown shown early (db.cdShow),
-- with the game's countdown numbers like on the action bar
local function SetSweep(l, s, d, mode)
  if not l.sweep then return end
  if not s then ClearSweep(l) return end
  if l.sweepStart ~= s or l.sweepMode ~= mode then
    if l.sweep.SetHideCountdownNumbers then l.sweep:SetHideCountdownNumbers(mode ~= "own") end
    l.sweep:SetCooldown(s, d)
    l.sweepStart, l.sweepMode = s, mode
  end
end

local function SweepAt(l, s, d) SetSweep(l, s, d, "lock") end
local function CountdownAt(l, s, d) SetSweep(l, s, d, "own") end

local function ApplySweep(l, id) SweepAt(l, ShortCooldown(id)) end

-- the short lock of a wand shot on spells, taken from the items (see CooldownState)
local function SpellLock()
  if lockStart and lockStart + lockDur > GetTime() then return lockStart, lockDur end
end

-- a frame left unlocked shows every icon lit, without the mana check: a fight locks it, so
-- the icons never say "drink" when they should not (0.9.1)
-- also right after loading when the fight is already on (a reload in combat), and a frame
-- being dragged right now keeps the place it was dropped at (0.9.2)
function ns.AutoLock()
  if not db or db.locked or not anchor or not InCombatLockdown() then return end
  ns.SelfTest("stop") -- first its test values out: the places below are kept
  anchor:StopMovingOrSizing()
  PinTopLeft()
  if bar and db.barFree then
    bar:StopMovingOrSizing()
    local l, t = ns.Plain(bar:GetLeft()), ns.Plain(bar:GetTop())
    if l and t then db.barPoint = { l, t } end
  end
  db.locked = true
  ns.ApplyLock()
  ns.PositionBar()
  Print(L.autoLocked)
  if ns.RefreshOptions then ns.RefreshOptions() end
end
local lockFrame = CreateFrame("Frame")
lockFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
lockFrame:SetScript("OnEvent", function() ns.AutoLock() end)

local function SetLayer(l, id, n, texture)
  if l.itemID ~= id or not id then
    ClearSweep(l)
    l.icon:SetTexture(texture or C_Item.GetItemIconByID(id))
    l.itemID = id
  end
  l.icon:SetDesaturated(id == nil)
  l.icon:SetAlpha(1)
  l.count:SetText(n and n > 1 and n or "")
end

-- "soon": grey and dimmer than a lit icon, so the one to press stands out (0.9.1); the
-- countdown numbers stay bright. A plain factor, multiplied by the game with its own alpha.
-- When the wait is over the icon flashes once.
local SOON_ALPHA = 0.6
local function MarkSoon(l, soon, hold)
  l.icon:SetAlpha(soon and SOON_ALPHA or 1)
  -- a held potion is not "ready to drink": no flash (0.9.2)
  if l.soon[l.itemID] and not soon and not hold and l.flashAG then l.flashAG:Play() end
  l.soon[l.itemID] = soon or nil
end

local function HideLayers(b, from)
  for k = from, #b.layers do
    local l = b.layers[k]
    l:Hide()
    l.hi = nil
  end
end

-- the ready glow: only on an icon that means "use it now" (not held, not a placeholder)
local function SetGlow(l, on)
  if l.glowOn ~= on then l.glowOn = on; l.glow:SetShown(on) end
end

-- "/fmf hold" on one layer: the word on it (the grey and the glow come from the caller)
local function ShowHeld(b, l, hold)
  if l.held ~= hold or (hold and l.holdLang ~= ns.lang) then
    l.held, l.holdLang = hold, ns.lang
    l.holdText:SetText(L.holdLabel)
    l.holdText:SetShown(hold)
    l.holdFitW = nil
  end
  if hold then
    -- the word shrinks to fit the icon (RESERVA, small icons); measured at scale 1
    local w = ns.Plain(b.outer:GetWidth()) or 0
    if w > 0 and l.holdFitW ~= w and l.holdText.SetTextScale then
      l.holdFitW = w
      l.holdText:SetTextScale(1)
      local tw = ns.Plain(l.holdText:GetStringWidth()) or 0
      l.holdText:SetTextScale(tw > w * 0.9 and w * 0.9 / tw or 1)
    end
  end
end

local function ShowPreview(i, b, item, n)
  local l = b.layers[1]
  local ph
  if not item then
    local first
    for _, it in ipairs(ns.GROUPS[i].items) do
      if not first and ns.ForMyClass(it) then first = it end
    end
    ph = first and C_Item.GetItemIconByID(first.id) or PLACEHOLDER[ns.GROUPS[i].key]
  end
  SetLayer(l, item and item.id, n, ph)
  ShowHeld(b, l, false) -- the preview shows the icon as it looks when lit
  SetGlow(l, item ~= nil) -- a grey placeholder (nothing in the bags) does not glow
  l:SetAlpha(1)
  l.hi = nil
  l:Show()
  HideLayers(b, 2)
  l.gate:SetAlpha(1)
  b.outer:Show()
end

-- t: health% needed (HpThreshold); nil: no health cost; false: unknown
local function ApplyHpGate(gate, t)
  if t == nil then gate:SetAlpha(1) return end
  -- max HP unknown: no HP check is possible -> never risk it
  if not t then
    Debug("hpmax", "max health unreadable - rune hidden")
    gate:SetAlpha(0)
    return
  end
  if gate.hpT ~= t then gate.hpCurve, gate.hpT = HealthCurve(t), t end
  ApplyAlpha(gate, HealthColor(gate.hpCurve), 0) -- no HP check -> never risk it
end

-- curves are rebuilt only when a threshold changes (lo = nil: band starts at 0%)
local function ApplyBand(l, lo, hi)
  lo = lo or -1
  if l.lo ~= lo or l.hi ~= hi then
    l.ncurve, l.curve, l.lo, l.hi = BandNum(lo >= 0 and lo or nil, hi), nil, lo, hi
  end
  if NumAlpha(l, l.ncurve) then return end
  l.curve = l.curve or BandCurve(lo >= 0 and lo or nil, hi)
  ApplyAlpha(l, PowerColor(l.curve), 0)
end

local groupOK = true -- solo/party/raid filter, evaluated once per tick
local NONE = {}

-- own spells: every ready spell gets an icon (the group's button, then its extra buttons
-- after the last group), each with its own threshold and the same health gate as runes.
-- Layer IDs of spells are negative so they never match an item ID.
-- out of combat the icons are hidden with "Show only in combat" and with "Icons only in combat"
-- (0.9.5: bar and texts stay; asked for in three player reviews, lit icons between pulls tempt
-- to waste a cooldown)
local function IconsHidden()
  return (db.onlyCombat or db.iconsCombat) and not InCombatLockdown() and true or false
end

local spellList, spellPreview = {}, {}
local function UpdateSpellButtons(b, maxMana, maxHP, on)
  local S = ns.Spells
  local list = NONE
  if on and S.AnyActive() then
    if not db.locked then
      list = S.ActiveList(spellPreview) -- positioning preview: every icon that can appear
    elseif not IconsHidden() and groupOK then
      list = S.Candidates(spellList, maxMana)
    end
  end
  for k = 1, ns.SPELL_ICONS do
    local bk = k == 1 and b or buttons[#ns.GROUPS + k - 1]
    local sp = list[k]
    if not sp then
      bk.outer:Hide()
    else
      local id = S.ID(sp)
      local l = bk.layers[1]
      bk.sortThr, bk.hpGated = S.Threshold(sp, maxMana), S.HpCost(sp) ~= nil
      SetLayer(l, -id, nil, S.Texture(id))
      if db.locked then
        local cs, cd = S.Countdown(sp) -- nearly ready (db.cdShow): grey, counting down, no glow
        l.icon:SetDesaturated(cs ~= nil)
        MarkSoon(l, cs ~= nil)
        SetGlow(l, cs == nil)
        if cs then CountdownAt(l, cs, cd) else SweepAt(l, SpellLock()) end
        ApplyBand(l, nil, S.Threshold(sp, maxMana))
        local hc = S.HpCost(sp)
        ApplyHpGate(l.gate, hc and HpThreshold({ hpCost = hc }, maxHP))
      else
        l:SetAlpha(1); l.hi = nil
        l.gate:SetAlpha(1)
      end
      l:Show()
      HideLayers(bk, 2)
      bk.outer:Show()
    end
  end
end

local function UpdateButton(i, b, maxMana, maxHP)
  local group = ns.GROUPS[i]
  if group.spells then
    return UpdateSpellButtons(b, maxMana, maxHP,
      db.showIcons ~= false and db.enabled[group.key] and ns.ForMyClass(group))
  end
  if db.showIcons == false or not db.enabled[group.key] or not ns.ForMyClass(group) then
    b.outer:Hide()
    return
  end
  if not db.locked then -- positioning preview, in the order the icons light up
    local item = OwnedItem(i)
    b.sortThr = FirstThreshold(i, maxMana)
    b.hpGated = item and (item.hpCost or item.hpCostPct) and true
    ShowPreview(i, b, item)
    return
  end

  if IconsHidden() then b.outer:Hide() return end
  if not groupOK then b.outer:Hide() return end

  -- which items go into the slot, and their mana bands
  local cands
  if db.pickMode == "fit" and CanBand(group) then
    cands = BandCandidates(i)
  else
    local item, n = OwnedItem(i)
    local show, left = false, 0
    if item and not ns.NeverLights(item) then show, left = Soon(item.id) end
    if show then
      local single = b.single or { {} }
      b.single = single
      single[1].it, single[1].n, single[1].left = item, n, left
      cands = single
    else
      cands = NONE
    end
  end
  if #cands == 0 then b.outer:Hide() return end

  -- on hold: the potion is shown grey with "HOLD" exactly where it would light up
  -- (not on the unlocked frame: that one shows every icon as it looks when lit)
  local hold = held and group.key == "potion" and db.locked
  for k, c in ipairs(cands) do
    local l = b.layers[k]
    SetLayer(l, c.it.id, c.n)
    local cooling = (c.left or 0) > 0 -- shown early: grey, no glow, the game's countdown on it
    if hold or cooling then l.icon:SetDesaturated(true) end
    MarkSoon(l, cooling, hold)
    ShowHeld(b, l, hold)
    SetGlow(l, not hold and not cooling)
    if cooling then CountdownAt(l, OwnCooldown(c.it.id)) else ApplySweep(l, c.it.id) end
    -- strongest first: band (threshold of the stronger item, own threshold]. A stronger item that
    -- costs health does not end the band of one that needs less: too little health hides it. Grey
    -- ones (nearly ready) never lie over each other
    local t, lo = HpThreshold(c.it, maxHP), nil
    for j = k - 1, 1, -1 do
      local tj = HpThreshold(cands[j].it, maxHP)
      if tj == nil or tj == t or cooling then lo = Threshold(cands[j].it, maxMana) break end
    end
    ApplyBand(l, lo, Threshold(c.it, maxMana))
    l:Show()
    ApplyHpGate(l.gate, t)
  end
  HideLayers(b, #cands + 1)
  -- the weakest item (last) lights up first: its threshold places the slot (ns.Layout)
  local first = cands[#cands].it
  b.sortThr, b.hpGated = Threshold(first, maxMana), HpThreshold(first, maxHP) ~= nil
  b.outer:Show()
end

local function BarVisible()
  if not db.showBar then return false end
  if not db.locked then return true end
  if not groupOK then return false end
  return not db.onlyCombat or InCombatLockdown()
end

-- one tick mark; it is only moved when its position really changes
local function PlaceTick(t, thr, len, thick, long, vertical)
  if t.thr ~= thr or t.len ~= len or t.long ~= long or t.vertical ~= vertical or t.thick ~= thick then
    t.thr, t.len, t.long, t.vertical, t.thick = thr, len, long, vertical, thick
    -- every mark stays inside the bar (nothing sticks out past the five-second strip);
    -- the mark where the icon lights up is thicker and fully bright, the others thin and dimmer
    local line = long and 3 or 2
    t.front:ClearAllPoints()
    if vertical then
      t.front:SetSize(thick, line)
      t.front:SetPoint("CENTER", bar, "BOTTOM", 0, len * thr)
    else
      t.front:SetSize(line, thick)
      t.front:SetPoint("CENTER", bar, "LEFT", len * thr, 0)
    end
    t.front:SetAlpha(long and 1 or 0.65)
  end
  if not t.front:IsShown() then t.front:Show(); t.back:Show() end
end

local function HideTick(t)
  if t.front:IsShown() then t.front:Hide(); t.back:Hide() end
end

-- seconds left of the five-second rule to show (0: none). Test mode and the unlocked frame
-- preview everything that is switched on: the rule runs in a loop so its strip and
-- seconds can be seen and placed
local function FsrShown()
  local real = db.fsr and ns.FsrLeft and ns.FsrLeft() or 0
  if db.fsr and real == 0 and not db.locked then
    local cycle = ns.FSR_SECONDS or 5
    return cycle - (GetTime() % cycle)
  end
  return real
end

-- the strip runs along the bar: every frame while it is shown, so it shrinks smoothly (the
-- tick runs 10 times a second, which moved it in steps of several pixels; 0.9.0). Its time is
-- our own count, never a secret value.
local function SmoothFsr(self)
  local left = FsrShown()
  if left > 0 then self:SetValue(left) end
end

local function UpdateFsrStrip()
  local left = FsrShown()
  if left > 0 then
    bar.fsr:SetValue(left)
    if not bar.fsr.smooth then bar.fsr.smooth = true; bar.fsr:SetScript("OnUpdate", SmoothFsr) end
    if not bar.fsr:IsShown() then bar.fsr:Show() end
  elseif bar.fsr:IsShown() then
    bar.fsr:Hide()
  end
end

-- the texts have their own visibility: they also show without the mana bar
local function TextsVisible()
  if not db.locked then return true end
  if not groupOK then return false end
  return not db.onlyCombat or InCombatLockdown()
end

local function ShowBox(box, on)
  if on then
    if not box:IsShown() then box:Show() end
  elseif box:IsShown() then
    box:Hide()
  end
end

-- regen text twice a second (it builds a new string each time) and at once when the rule
-- starts or ends
local regenNext, regenInRule = 0, nil
local function UpdateRegenText(visible)
  local box = bar.regenBox
  if not visible or not db.regenText or not ns.RegenText then
    -- hidden out of combat: the rates are still read twice a second, for the estimate in a fight
    if db.regenText and db.fullTimerCombat and ns.RegenSample and not InCombatLockdown() and GetTime() >= regenNext then
      regenNext = GetTime() + 0.5
      ns.RegenSample()
    end
    ShowBox(box, false)
    return
  end
  -- the text shows the casting rate during the rule even when the strip is switched off
  local now, inRule = GetTime(), (ns.FsrLeft and ns.FsrLeft() or 0) > 0
  if ns.regenDirty then ns.regenDirty, regenNext = nil, 0 end -- a fight began or ended
  if box:IsShown() and now < regenNext and inRule == regenInRule then return end
  regenNext, regenInRule = now + 0.5, inRule
  local text, boosted, lowered
  text, inRule, boosted, lowered = ns.RegenText()
  if text then
    bar.regen:SetText(text)
    -- reduced regen during the rule: gold like the strip; above normal (Spirit Tap,
    -- Evocation, ...): green; below normal for a while (Resurrection Sickness): red;
    -- normal regen: light blue
    if inRule then
      bar.regen:SetTextColor(1, 0.82, 0.2)
    elseif boosted then
      bar.regen:SetTextColor(0.45, 1, 0.45)
    elseif lowered then
      bar.regen:SetTextColor(1, 0.35, 0.3)
    else
      bar.regen:SetTextColor(0.6, 0.85, 1)
    end
    bar.regenUp:SetShown(boosted and not inRule and true or false)
    bar.regenDown:SetShown(lowered and true or false)
    local dx = ((boosted and not inRule) or lowered) and 17 or 3 -- room for the arrow
    if dx ~= bar.plusDx then bar.plusDx = dx; ns.PlacePlus() end
    bar.regen:Show()
    box:Show()
  elseif box:IsShown() then
    box:Hide()
  end
end

-- time to full mana, out of combat (0.9.7, asked for by players). The mana is secret also out
-- of combat, so no arithmetic on it: a NUMERIC curve maps the mana share x (0..1) to the seconds left, and the
-- engine returns that number (secret) through UnitPowerPercent; it is only formatted into the
-- text. Regen and max mana are readable out of combat. The curve is piecewise linear: during
-- the five-second rule the casting rate runs first (0 without talents), then the normal rate. A
-- drink, Spirit Tap, Evocation, Innervate or Read Leyline: the higher rate until it ends, then the normal one.
-- At full mana the text is hidden by a step curve (alpha), like the fading.
local timerCurve, timerKey, timerFull, timerFullNum, timerFullMax, timerFullScale
local function UpdateFullTimer(visible)
  local fs = bar.fullIn
  local fight = InCombatLockdown()
  if not visible or not db.regenText or db.fullTimer == false or (fight and not db.fullTimerCombat)
    or not ns.RegenRates or not (C_CurveUtil and C_CurveUtil.CreateCurve) then
    if fs:IsShown() then fs:Hide() end
    return
  end
  local base, casting
  if fight then
    if ns.CombatRates then base, casting = ns.CombatRates() end
  else
    base, casting = ns.RegenRates()
  end
  local max = UnitPowerMax("player", MANA)
  if type(base) ~= "number" or base <= 0 or IsSecret(max) or type(max) ~= "number" or max <= 0 then
    if fs:IsShown() then fs:Hide() end
    return
  end
  -- the curve's points (x = share of max mana, y = seconds), from full mana (x = 1) down: each part
  -- of the regen (Regen.lua) adds one. Built again only when a part changed: rates count to
  -- 0.01, seconds in half-second steps (the text shows whole seconds), while a raise runs in
  -- tenths: its high rate makes half a second worth several
  local parts, n = ns.RegenParts(base, casting)
  local scale = Scale()
  local tk = timerKey or {}
  timerKey = tk
  local same = tk.n == n and tk.max == max and tk.scale == scale
  local steps = parts[2 * n - 1] < base and 10 or 2
  for i = 1, 2 * n do
    local v = parts[i]
    v = v and math.floor(v * (i % 2 == 1 and 100 or steps) + 0.5) or false
    if tk[i] ~= v then tk[i], same = v, false end
  end
  tk.n, tk.max, tk.scale = n, max, scale
  -- the rate of the part that ends at full mana, for hiding "~0 s" (1.0.1)
  local rLast = parts[1] > 0 and parts[1] or parts[3] or base
  if not same then
    local pts, k = {}, 1
    local x, secs, got = 1, 0, 0 -- the point reached, the seconds and the mana gained until there
    for i = 1, n do
      local rate, len = parts[2 * i - 1], parts[2 * i]
      if rate <= 0 then
        secs = secs + (len or 0) -- nothing comes in: a step up at the same mana
        if got > 0 then
          pts[k] = { x, secs - (len or 0) }
          k, x = k + 1, x - 0.00001
        end
      elseif not len or got + rate * len >= max then
        pts[k], pts[k + 1] = { x, secs }, { 0, secs + (max - got) / rate }
        break
      else
        pts[k] = { x, secs }
        k = k + 1
        got, secs = got + rate * len, secs + len
        x = 1 - got / max
      end
    end
    local cv = C_CurveUtil.CreateCurve()
    if Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear then cv:SetType(Enum.LuaCurveType.Linear) end
    for i = #pts, 1, -1 do cv:AddPoint(math.max(pts[i][1], 0) * scale, pts[i][2]) end
    timerCurve = cv
  end
  local ok, secs = TryPower(powerVariant or 1, timerCurve)
  local okF, text = false, nil
  if ok and type(secs) ~= "nil" then okF, text = pcall(string.format, L.fullIn, secs) end
  if not okF then
    if fs:IsShown() then fs:Hide() end
    return
  end
  fs:SetText(text)
  -- hidden at full mana, and while less than half a second is left, where the text would read
  -- "~0 s" (1.0.1): the missing mana is then below half a second of the last part's rate
  local hideMissing = math.max(0.5, math.floor(rLast * 0.5 * 10 + 0.5) / 10)
  if max ~= timerFullMax or scale ~= timerFullScale or hideMissing ~= fs.hideMissing then  -- on the frame: the chunk is at its limit of 200 locals
    local at = math.max(0, 1 - hideMissing / max)
    timerFullNum = NumCurve(0, 1, at * scale, 0)
    timerFull, timerFullMax, timerFullScale, fs.hideMissing = nil, max, scale, hideMissing
  end
  if not NumAlpha(fs, timerFullNum) then
    if not timerFull then
      local fc = C_CurveUtil.CreateColorCurve()
      fc:SetType(Enum.LuaCurveType.Step)
      fc:AddPoint(0, CreateColor(1, 1, 1, 1))
      fc:AddPoint(math.max(0, 1 - hideMissing / max) * scale, CreateColor(1, 1, 1, 0))
      timerFull = fc
    end
    ApplyAlpha(fs, PowerColor(timerFull), 0)
  end
  if not fs:IsShown() then fs:Show() end
end

-- mana numbers, the rule's seconds and the regen, with or without the bar
-- "Drink" out of combat while the mana is at or below db.drinkAt and no drink is on (0.9.17).
-- The mana is secret: a numeric step curve gives the text alpha 1 at or below the mark, 0 above;
-- without numeric curves the hint stays hidden (fail closed).
local drinkNum, drinkKey
local function UpdateDrinkHint(visible)
  local fs = bar.drink
  -- cheap checks first: the drink search walks the buffs (1.0 review)
  local hide = not visible or not db.drinkHint or not db.regenText or InCombatLockdown()
  if not hide then
    local okD, dead = pcall(UnitIsDeadOrGhost, "player")
    hide = not okD or IsSecret(dead) or dead or (ns.DrinkLeft and ns.DrinkLeft())
  end
  if hide then
    if fs:IsShown() then fs:Hide() end
    return
  end
  local at = type(db.drinkAt) == "number" and math.max(0.1, math.min(0.9, db.drinkAt)) or 0.5
  local key = at * 1000 + Scale()
  if key ~= drinkKey then
    drinkNum = C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType
      and NumCurve(0, 1, (at + EPS) * Scale(), 0) or nil
    drinkKey = key
  end
  if bar.drinkText ~= L.drinkHint then bar.drinkText = L.drinkHint; fs:SetText(L.drinkHint) end
  if not NumAlpha(fs, drinkNum) then
    if fs:IsShown() then fs:Hide() end
    return
  end
  if not fs:IsShown() then fs:Show() end
end

local function UpdateTexts(maxMana)
  local visible = TextsVisible()
  local manaOn = visible and db.manaTextOn
  if manaOn then SetBarText(maxMana) end
  ShowBox(bar.manaBox, manaOn)
  local left = visible and db.fsrNum ~= false and FsrShown() or 0
  if left > 0 then
    -- whole seconds count down 5, 4, 3, 2, 1 like the action bar; tenths if the player wants them
    local sec = db.fsrWhole and tostring(math.ceil(left - 0.001)) or ("%.1f"):format(left)
    if bar.fsrSec ~= sec then bar.fsrSec = sec; bar.fsrText:SetText(sec) end
    if not bar.fsrText:IsShown() then bar.fsrText:Show() end
  elseif bar.fsrText:IsShown() then
    bar.fsrText:Hide()
    bar.fsrSec = nil
  end
  ShowBox(bar.fsrBox, left > 0)
  UpdateRegenText(visible)
  UpdateFullTimer(visible)
  UpdateDrinkHint(visible)
end

-- out of combat the bar and its texts can fade (0.9.4): to db.fadeAlpha, and with db.fadeFull
-- only while the mana is full, so they come back as soon as mana is spent. The current mana is
-- secret in Forever also out of combat, so "full" is decided by the game: a step
-- curve through UnitPowerPercent gives alpha 1 below full and the faded alpha at full, like the
-- icons. In combat and while the frame is unlocked (the way to set up the bar at 0 %) everything
-- is fully shown; with the settings open the fading shows as it is (a change of
-- the setting must be visible at once). Coming back is at once; fading out is smooth, frame by
-- frame over FADE_TIME after the last reason to show: a fight, the unlocked frame, and with
-- "only at full mana" a change of the mana. The game sends UNIT_POWER_FREQUENT while the mana
-- changes and stops once it is full, so the fade starts when the mana has filled up; the event
-- is only counted, its value never read. The first value after a login is taken at once.
local FADE_TIME = 1.5
-- the fade starts this long after the last reason to show: the game sends one more mana update
-- a moment after the mana is full, which made the bar come back and fade a second time
local FADE_WAIT = 2.5
local fadeA, holdAt, quietFrom = 1, -math.huge, nil
local fadeCurves, fadeNum, fadeCurveKey = {}, {}, nil

local fadeFrame = CreateFrame("Frame")
-- protected: a client that refuses the event (UNIT_HEALTH_FREQUENT cannot be registered in
-- Forever) only loses the smooth fade when the mana fills up, never the addon
if fadeFrame.RegisterUnitEvent then
  pcall(fadeFrame.RegisterUnitEvent, fadeFrame, "UNIT_POWER_FREQUENT", "player")
else
  pcall(fadeFrame.RegisterEvent, fadeFrame, "UNIT_POWER_FREQUENT")
end
fadeFrame:SetScript("OnEvent", function(_, _, unit, powerType)
  -- a secret must not even be compared with nil: IsSecret first
  if not IsSecret(unit) and type(unit) == "string" and unit ~= "player" then return end
  -- energy or rage in a druid form does not keep the mana bar shown
  if not IsSecret(powerType) and type(powerType) == "string" and powerType ~= "MANA" then return end
  -- the events of the loading screen do not count: no fade-out after every login
  if quietFrom and GetTime() >= quietFrom and db and db.fadeFull ~= false then holdAt = GetTime() end
end)

local function SetFadeAlpha(a)
  if bar.fadeA == a then return end
  bar.fadeA = a
  bar:SetAlpha(a)
  for _, field in pairs(TEXT_KEYS) do bar[field]:SetAlpha(a) end
end

-- mana cost of the spell being cast, 0 when none (channels pay when they start)
local castCost = 0

-- returns true while a fade-out is running (then it is updated on every frame)
local function UpdateFade()
  local now = GetTime()
  if not quietFrom then quietFrom = now + 2 end
  local a = tonumber(db.fadeAlpha) or 1
  if a < 0 then a = 0 end
  -- in combat only with "Also in combat" (and "Only at full mana": a fight never hides a bar
  -- with mana missing)
  local combatOff = InCombatLockdown() and not (db.fadeCombat and db.fadeFull ~= false)
  -- a cast that costs mana shows the bar at once, also at full mana (its cost part with it)
  local off = a >= 1 or not db.locked or combatOff or castCost > 0 or false
  if off then holdAt = now end
  local p = (now - holdAt - FADE_WAIT) / FADE_TIME
  if p > 1 then p = 1 elseif p < 0 then p = 0 end
  -- eased, in steps of 2 % (each step of the curve below is built once)
  local v = math.floor((1 - (1 - a) * (1 - (1 - p) * (1 - p))) * 50 + 0.5) / 50
  if v < a then v = a end
  fadeA = v
  if off or db.fadeFull == false or v >= 1 then
    SetFadeAlpha(v)
    return p < 1 and not off
  end
  -- only at full mana: the engine compares the secret mana with "full" (half a point of mana
  -- below the maximum, so one missing point still counts as not full)
  local max = UnitPowerMax("player", MANA)
  if IsSecret(max) or type(max) ~= "number" or max <= 0 then
    SetFadeAlpha(1)
    return false
  end
  local key = max .. ":" .. Scale()
  if key ~= fadeCurveKey then wipe(fadeCurves); wipe(fadeNum); fadeCurveKey = key end
  bar.fadeA = nil -- the alpha comes from the engine (secret): set on every update
  local numeric = GetTime() >= numericAt and C_CurveUtil.CreateCurve ~= nil
  local n = numeric and fadeNum[v]
  if numeric and not n then
    n = NumCurve(0, 1, (1 - 0.5 / max) * Scale(), v)
    fadeNum[v] = n
  end
  if n then
    -- one reading of the engine, its number on the bar and the texts
    local ok, a = TryPower(1, n)
    if ok and (type(a) == "number" or IsSecret(a)) and pcall(bar.SetAlpha, bar, a) then
      for _, field in pairs(TEXT_KEYS) do bar[field]:SetAlpha(a) end
      return p < 1
    end
    numericAt = GetTime() + 5
  end
  local c = fadeCurves[v]
  if not c then
    c = C_CurveUtil.CreateColorCurve()
    c:SetType(Enum.LuaCurveType.Step)
    c:AddPoint(0, CreateColor(1, 1, 1, 1))
    c:AddPoint((1 - 0.5 / max) * Scale(), CreateColor(1, 1, 1, v))
    fadeCurves[v] = c
  end
  local color = PowerColor(c)
  ApplyAlpha(bar, color, 1)
  for _, field in pairs(TEXT_KEYS) do ApplyAlpha(bar[field], color, 1) end
  return p < 1
end

-- protected: when the fade cannot be worked out, the bar is fully shown, never left faded
local function FadeOnUpdate() end
local function RunFade()
  local ok, fading = pcall(UpdateFade)
  if not ok then
    fadeA, bar.fadeA = 1, nil
    bar:SetAlpha(1)
    for _, field in pairs(TEXT_KEYS) do bar[field]:SetAlpha(1) end
    WarnOnce("fade", L.warnUpdate:format(tostring(fading)))
    fading = false
  end
  if fading then
    if not fadeFrame.running then fadeFrame.running = true; fadeFrame:SetScript("OnUpdate", FadeOnUpdate) end
  elseif fadeFrame.running then
    fadeFrame.running = false; fadeFrame:SetScript("OnUpdate", nil)
  end
end
FadeOnUpdate = function() RunFade() end
-- for the tests: the faded alpha and whether it is updated on every frame right now
function ns.FadeAlpha() return fadeA, fadeFrame.running and true or false end

local function UpdateCost()
  if not bar then return end
  local max = bar.maxMana
  local show = castCost > 0 and db.barStyle ~= "markers" and bar:IsShown() and type(max) == "number" and max > 0
  if show then
    bar.costDark:SetMinMaxValues(0, max)
    bar.costAfter:SetMinMaxValues(castCost, max + castCost)
    local mana = UnitPower("player", MANA)
    show = pcall(bar.costDark.SetValue, bar.costDark, mana) and pcall(bar.costAfter.SetValue, bar.costAfter, mana)
  end
  bar.costDark:SetShown(show and true or false)
  bar.costAfter:SetShown(show and true or false)
end
ns.UpdateCost = UpdateCost
-- for the tests
function ns.CastCost() return castCost end

local function ManaCost(spellID)
  if type(spellID) ~= "number" or IsSecret(spellID) or not (C_Spell and C_Spell.GetSpellPowerCost) then return 0 end
  local ok, t = pcall(C_Spell.GetSpellPowerCost, spellID)
  if not ok or type(t) ~= "table" or IsSecret(t) then return 0 end
  for _, ci in pairs(t) do
    if type(ci) == "table" and not IsSecret(ci.type) and ci.type == MANA and type(ci.cost) == "number" and not IsSecret(ci.cost) then
      return ci.cost > 0 and ci.cost or 0
    end
  end
  return 0
end

local castFrame = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
  "UNIT_SPELLCAST_INTERRUPTED" }) do
  if castFrame.RegisterUnitEvent then pcall(castFrame.RegisterUnitEvent, castFrame, e, "player")
  else pcall(castFrame.RegisterEvent, castFrame, e) end
end
castFrame:SetScript("OnEvent", function(_, event, unit, _, spellID)
  if unit ~= "player" then return end
  if event == "UNIT_SPELLCAST_START" then
    local okC, c = pcall(ManaCost, spellID) -- never an error on each cast, whatever the game hides
    castCost = okC and c or 0
  else
    -- a cast that ended while another one runs keeps the running one's cost
    local ok, name = pcall(UnitCastingInfo, "player")
    if not (ok and name) then castCost = 0 end
  end
  pcall(UpdateCost)
  if bar then RunFade() end
end)

local function UpdateBar(maxMana)
  if not bar then return end
  if not BarVisible() then bar:Hide() return end
  if bar.maxMana ~= maxMana then
    bar:SetMinMaxValues(0, maxMana)
    bar.maxMana = maxMana
  end
  -- the game eases the fill to the new value where it can (StatusBar interpolation); the
  -- value stays secret, the engine does the easing (0.9.0)
  local ease = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
  if not (ease and pcall(bar.SetValue, bar, UnitPower("player", MANA), ease))
    and not pcall(bar.SetValue, bar, UnitPower("player", MANA)) then
    -- unknown mana: show an empty bar rather than a full one
    bar:SetValue(0)
    WarnOnce("barvalue", L.warnPower)
  end
  -- "only markers": the game may give the fill texture back its alpha when the bar changes
  -- (form change, a new texture); kept transparent on every update. Its alpha is not read back:
  -- the game may hand it out as a secret that cannot be compared
  if db.barStyle == "markers" then
    local tex = bar:GetStatusBarTexture()
    if tex then tex:SetAlpha(0) end
  end
  UpdateFsrStrip()
  local vertical = db.vertical and true or false
  local len
  if vertical then len = ns.Plain(bar:GetHeight()) else len = ns.Plain(bar:GetWidth()) end
  len = len or 0
  local thick = db.barThickness or 14
  -- which marks (0.9.18): "main" keeps one mark per icon (no thin marks of stronger potions),
  -- "potions" only the potion group's, "none" none at all
  local marks = db.barMarks or "all"
  for i, group in ipairs(ns.GROUPS) do
    local ticks = bar.ticks[i]
    local used = 0
    if db.showIcons ~= false and db.enabled[group.key] and ns.ForMyClass(group)
      and marks ~= "none" and (marks ~= "potions" or group.key == "potion") then
      if group.spells then
        -- one mark per spell icon that can light up now (ready, switched on); a spell on
        -- cooldown has no mark. The unlocked frame marks every spell it previews.
        local list = db.locked and ns.Spells.Candidates(tickSpells, maxMana) or ns.Spells.ActiveList(tickSpells)
        for _, sp in ipairs(list) do
          local thr = ns.Spells.Threshold(sp, maxMana)
          if used < #ticks and thr > 0 and thr < 1 then
            used = used + 1
            PlaceTick(ticks[used], thr, len, thick, true, vertical)
          end
        end
      elseif db.pickMode == "fit" and CanBand(group) then
        -- weakest first: thick mark where the icon lights up, thin marks where a
        -- stronger item becomes the best fit
        local c = BandCandidates(i)
        for k = #c, 1, -1 do
          local thr = Threshold(c[k].it, maxMana)
          if thr > 0 and thr < 1 and (used == 0 or marks ~= "main") then
            used = used + 1
            PlaceTick(ticks[used], thr, len, thick, used == 1, vertical)
          end
        end
      else
        local thr = FirstThreshold(i, maxMana)
        if thr and thr > 0 and thr < 1 then
          used = 1
          PlaceTick(ticks[1], thr, len, thick, true, vertical)
        end
      end
    end
    for k = used + 1, #ticks do HideTick(ticks[k]) end
  end
  bar:Show()
  UpdateCost()
end

-- optional sound when the mana potion cooldown is over (item cooldowns are readable in combat,
-- the mana is not: the sound means "a potion is ready again", not "it fits")
local potionIndex, potionWaiting
local function PotionSound()
  if not potionIndex then
    for i, g in ipairs(ns.GROUPS) do if g.key == "potion" then potionIndex = i end end
  end
  -- the same filters as the icons: solo / party / raid and "Show only in combat" (0.9.3)
  local shown = groupOK and not IconsHidden()
  local item = potionIndex and db.potionSound and db.locked and db.enabled.potion and not held
    and db.showIcons ~= false
    and shown and OwnedItem(potionIndex)
  if not item then potionWaiting = false return end
  if not CooldownState(item.id) then
    potionWaiting = true
  elseif potionWaiting then
    potionWaiting = false
    ns.PlayPotionSound()
  end
end

-- the addon's own sounds (made by tools/sound.py), on the Master channel so they are heard even
-- with sound effects turned down
local SOUND_FILES = { drop = "drop-and-bell.ogg", crystal = "crystal-rise.ogg", glass = "glass-notes.ogg" }
function ns.PlayPotionSound()
  local file = SOUND_FILES[db.potionSoundKind] or SOUND_FILES.drop
  pcall(PlaySoundFile, "Interface\\AddOns\\FullManaForever\\Sounds\\" .. file, "Master")
end

local function Update()
  candTick = candTick + 1
  -- unlocked or switched to an unlocked profile during the fight
  if not db.locked and InCombatLockdown() then ns.AutoLock() end
  -- the frame rect may not be known yet at login: convert old positions on the first tick
  if anchor and not IsPinned(db.point) then PinTopLeft() end
  local maxMana = UnitPowerMax("player", MANA)
  -- dead or a ghost: nothing to drink (the unlocked frame still shows, to place it)
  local okD, dead = pcall(UnitIsDeadOrGhost, "player")
  local isDead = okD and not IsSecret(dead) and dead and db.locked
  if isDead or IsSecret(maxMana) or not maxMana or maxMana <= 0 then
    if not isDead then Debug("maxmana", "max mana unavailable or secret") end
    for _, b in ipairs(buttons) do b.outer:Hide() end
    if bar then
      bar:Hide()
      for _, field in pairs(TEXT_KEYS) do bar[field]:Hide() end
    end
    return
  end
  local maxHP = UnitHealthMax("player")
  -- out of combat: read every spell cooldown, also with hidden icons. Own spells and the
  -- sound have their own protection: when they fail, the potions still work (0.9.2)
  local okS, errS = pcall(ns.Spells.Refresh)
  if not okS then WarnOnce("spells", L.warnUpdate:format(tostring(errS))) end
  groupOK = GroupAllowed()
  playerLevel = ReadPlayerLevel()
  local okP, errP = pcall(PotionSound)
  if not okP then WarnOnce("sound", L.warnUpdate:format(tostring(errP))) end
  -- one broken group (odd item, API change) must not blank the others
  for i = 1, #ns.GROUPS do
    local b = buttons[i]
    local ok, err = pcall(UpdateButton, i, b, maxMana, maxHP)
    if not ok then
      b.outer:Hide()
      if ns.GROUPS[i].spells then
        for k = #ns.GROUPS + 1, #buttons do buttons[k].outer:Hide() end
      end
      WarnOnce("update" .. i, L.warnUpdate:format(tostring(err)))
    end
  end
  ns.Layout()
  -- the bar and its texts have their own protection: a broken group's markers do not hide
  -- the icons of the others
  local okB, errB = pcall(UpdateBar, maxMana)
  if not okB then
    if bar then bar:Hide() end
    WarnOnce("bar", L.warnUpdate:format(tostring(errB)))
  end
  if bar then
    local okT, errT = pcall(UpdateTexts, maxMana)
    if not okT then WarnOnce("texts", L.warnUpdate:format(tostring(errT))) end
    RunFade()
  end
end

-- an error outside the groups' own protection hides everything: a lit icon must never stay
-- lit when it cannot be checked any more (a hidden icon costs nothing, a wrong one a potion)
local function SafeUpdate()
  local ok, err = pcall(Update)
  if not ok then
    for _, b in ipairs(buttons) do b.outer:Hide() end
    if bar then bar:Hide() end
    WarnOnce("update", L.warnUpdate:format(tostring(err)))
  end
  if bar then
    local okT, errT = pcall(ns.UpdateTag)
    if not okT then
      bar.tag:Hide(); Debug("tag", tostring(errT))
      if ns.selfTestNote then ns.selfTestNote(tostring(errT)) end
    end
  end
end

function ns.InvalidateCurves()
  for _, b in ipairs(buttons) do
    for _, l in ipairs(b.layers) do l.hi, l.gate.hpT = nil, nil end
  end
end

------------------------------------------------------------------------
-- self-test (/fmf selftest): every setting in turn, each for a moment, its errors collected;
-- the settings are put back at the end, also after a /reload in between
------------------------------------------------------------------------
do
local selfTest -- running: steps, position, collected errors, the settings to put back
local SELFTEST_WAIT = 0.3 -- seconds per setting: a few updates and fade frames
-- settings the self-test leaves alone, with the reason; every other setting must be in its steps
-- (a test checks it: a new setting goes into SelfTestSteps or, with a reason, here)
ns.SELFTEST_SKIP = {
  point = "frame position", textPoints = "dragged text positions", barPoint = "free bar position",
  locked = "unlocking shows the test frame", oomChat = "writes to the group chat",
  oomLow = "group chat", oomLowAt = "group chat", oomOut = "group chat", oomOutAt = "group chat",
  oomLowText = "group chat", oomOutText = "group chat",
  potionSound = "plays a sound", potionSoundKind = "plays a sound",
  spellThr = "per-spell table", spellOff = "per-spell table", enabled = "groups table",
  disabled = "items table",
  optTab = "the settings window's tab", optScale = "size of the settings window, not of the HUD",
}
ns.DEFAULTS = DEFAULTS
-- every step starts from these: with the bar or the texts switched off, or hidden out of combat,
-- most of the others would test nothing
local SELFTEST_BASE = { showBar = true, showIcons = true, regenText = true, manaTextOn = true, fsr = true,
  fullTimer = true, onlyCombat = false, iconsCombat = false, showSolo = true, showParty = true, showRaid = true }
local function SelfTestSteps()
  local steps = {}
  local function add(key, ...)
    for _, v in ipairs({ ... }) do steps[#steps + 1] = { { key, v } } end
  end
  for _, k in ipairs({ "onlyCombat", "showIcons", "iconsCombat", "fadeFull", "fadeCombat", "showBar",
    "fsr", "regenText", "fullTimer", "fullTimerCombat", "regenPlus", "fsrNum", "fsrWhole", "textFree",
    "manaTextOn", "vertical", "barBorder", "barFree", "onTop", "showSolo", "showParty", "showRaid",
    "drinkHint", "showNews" }) do
    if SELFTEST_BASE[k] ~= nil then add(k, not SELFTEST_BASE[k]) else add(k, not db[k]) end
  end
  add("pickMode", "fit", "strongest")
  add("thresholdMode", "max", "avg")
  add("manaText", "number", "percent", "both")
  add("barPosition", "below", "above")
  add("barSide", "left", "right")
  add("iconGrow", "normal", "reverse")
  for _, c in ipairs(ns.BAR_COLORS) do add("barColor", c.key) end
  add("barStyle", "full", "markers")
  add("fadeAlpha", 1, 0.3, 0)
  add("barLength", 0, 80, 400)
  add("barThickness", 4, 40)
  add("iconSize", 24, 80)
  add("iconGap", 0, 20)
  add("manaScale", 0.5, 2)
  add("fsrScale", 0.5, 2)
  add("regenScale", 0.5, 2)
  add("cdShow", 0, 30)
  add("runeMargin", 0, 0.6)
  add("drinkAt", 0.1, 0.9)
  add("barMarks", "all", "main", "potions", "none")
  steps[#steps + 1] = { { "regenText", true }, { "drinkHint", true }, { "drinkAt", 0.9 } }
  -- a few settings that work together
  steps[#steps + 1] = { { "vertical", true }, { "barSide", "left" }, { "barStyle", "markers" } }
  steps[#steps + 1] = { { "vertical", true }, { "barSide", "right" }, { "iconGrow", "reverse" } }
  steps[#steps + 1] = { { "barStyle", "markers" }, { "barFree", true }, { "onTop", true } }
  steps[#steps + 1] = { { "regenText", true }, { "fullTimer", true }, { "fullTimerCombat", true },
    { "regenPlus", false } }
  steps[#steps + 1] = { { "fadeAlpha", 0 }, { "fadeFull", false }, { "fadeCombat", true } }
  steps[#steps + 1] = { { "onlyCombat", true }, { "fadeAlpha", 0 }, { "fadeCombat", true } }
  return steps
end
-- a living character with mana: without one nothing is shown and nothing would be tested
local function SelfTestPossible()
  local max = ns.Plain(UnitPowerMax("player", MANA))
  local okD, dead = pcall(UnitIsDeadOrGhost, "player")
  return type(max) == "number" and max > 0 and not (okD and not IsSecret(dead) and dead)
end
local function SelfTestRestore(backup, note)
  for k, v in pairs(backup) do
    if v == "__nil" then db[k] = nil else db[k] = v end
  end
  db.selftestBackup = nil
  local ok, err = pcall(ns.Layout, true)
  if not ok and note then note(tostring(err)) end
  ok, err = pcall(ns.ApplyLock) -- the backgrounds of the parts that can be dragged
  if not ok and note then note(tostring(err)) end
  if ns.RefreshOptions then
    ok, err = pcall(ns.RefreshOptions)
    if not ok and note then note(tostring(err)) end
  end
end
local function SelfTestLabel(step)
  local parts = {}
  for _, p in ipairs(step) do parts[#parts + 1] = p[1] .. "=" .. tostring(p[2]) end
  return table.concat(parts, " ")
end
local function SelfTestFinish(stopped)
  local t = selfTest
  selfTest = nil
  ns.selfTestNote = nil
  -- the old handler comes back only while ours is still in place: a handler another addon set
  -- during the run stays (1.0.0)
  if t.oldHandler then
    local okC, cur = pcall(geterrorhandler)
    if okC and cur == t.ourHandler then pcall(seterrorhandler, t.oldHandler) end
  end
  SelfTestRestore(t.backup, t.Note)
  wipe(warned)
  local n = 0
  for _ in pairs(t.seen) do n = n + 1 end
  Print((stopped and L.selfStopped or L.selfDone):format(t.i, #t.steps, math.floor(GetTime() - t.start + 0.5),
    t.fight and L.selfInCombat or L.selfOutCombat)
    .. " " .. (n == 0 and ("|cff44ff44" .. L.selfNoErrors .. "|r") or ("|cffff4444" .. L.selfErrors:format(n) .. "|r")))
  for _, e in ipairs(t.list) do Print("|cffff4444" .. e .. "|r") end
  if n > 0 then BugLink() end
end
local function SelfTestNext()
  local t = selfTest
  if not t then return end
  if t.i >= #t.steps then SelfTestFinish(false) return end
  if not SelfTestPossible() then SelfTestFinish(true) Print(L.selfNoMana) return end -- died meanwhile
  t.i = t.i + 1
  local step = t.steps[t.i]
  t.label = SelfTestLabel(step)
  for k, v in pairs(t.backup) do
    if v == "__nil" then db[k] = nil else db[k] = v end
  end
  for k, v in pairs(SELFTEST_BASE) do db[k] = v end
  for _, p in ipairs(step) do db[p[1]] = p[2] end
  local ok, err = pcall(ns.Layout, true)
  if not ok then t.Note(tostring(err)) end
  ok, err = pcall(Update)
  if not ok then t.Note(tostring(err)) end
  if t.i % 10 == 0 then Print(L.selfProgress:format(t.i, #t.steps)) end
  C_Timer.After(SELFTEST_WAIT, SelfTestNext)
end
-- for the tests: every setting the steps touch
function ns.SelfTestKeys()
  local keys = {}
  for _, step in ipairs(SelfTestSteps()) do
    for _, p in ipairs(step) do keys[p[1]] = true end
  end
  return keys
end
function ns.SelfTest(arg)
  if arg == "stop" then
    if selfTest then SelfTestFinish(true) end
    return
  end
  if selfTest or not bar then return end
  if not SelfTestPossible() then Print(L.selfNoMana) return end
  if ns.HideOptions then ns.HideOptions() end -- a setting changed there now would be put back at the end
  local steps = SelfTestSteps()
  local backup = {}
  for _, step in ipairs(steps) do
    for _, p in ipairs(step) do
      if backup[p[1]] == nil then
        local v = db[p[1]]
        if v == nil then backup[p[1]] = "__nil" else backup[p[1]] = v end
      end
    end
  end
  db.selftestBackup = backup -- put back at the next login if the test does not finish
  local t = { steps = steps, i = 0, backup = backup, list = {}, seen = {}, start = GetTime(),
    fight = InCombatLockdown() }
  function t.Note(msg)
    local line = t.label .. (L.colon or ":") .. " " .. tostring(msg)
    if not t.seen[line] then t.seen[line] = true; t.list[#t.list + 1] = line end
  end
  selfTest = t
  ns.selfTestNote = t.Note
  -- errors outside the addon's own protection (frame scripts) are noted too
  local okH, old = pcall(geterrorhandler)
  if okH and old and seterrorhandler then
    t.oldHandler = old
    t.ourHandler = function(e)
      -- only this addon's errors: other addons' errors in a raid are not ours (1.0 review)
      if selfTest and type(e) == "string" and e:find("FullManaForever", 1, true) then selfTest.Note(e) end
      return old(e)
    end
    pcall(seterrorhandler, t.ourHandler)
  end
  Print(L.selfStart:format(#steps, math.floor(#steps * SELFTEST_WAIT + 0.5), "/fmf selftest stop"))
  SelfTestNext()
end
-- a self-test cut off by a /reload or logout: the settings it changed come back
function ns.SelfTestRecover()
  -- also in the profiles not in use now: the next character may use or copy them
  for _, p in pairs(type(acct.profiles) == "table" and acct.profiles or {}) do
    local b = p ~= db and p.selftestBackup
    if type(b) == "table" then
      for k, v in pairs(b) do if v == "__nil" then p[k] = nil else p[k] = v end end
    end
    if p ~= db then p.selftestBackup = nil end
  end
  local backup = db and db.selftestBackup
  if type(backup) ~= "table" then return end
  SelfTestRestore(backup)
  Print(L.selfCutOff)
end
end

------------------------------------------------------------------------
-- probe
------------------------------------------------------------------------
-- /fmf probe: printed to the chat and kept in the saved variables (the last 3 runs), so a bug
-- report can send the file instead of a screenshot (0.9.5, like the Full Health Forever probe).
-- Only booleans, numbers and API names: never a secret, never a name.
local PROBE_KEEP = 3
local probeFrame
local function Probe()
  local lines = {}
  local function P(msg, ...)
    if select("#", ...) > 0 then msg = msg:format(...) end
    Print(msg)
    if not IsSecret(msg) then lines[#lines + 1] = msg end
  end
  local function yn(v) return v and "yes" or "no" end
  local function S(v) -- a value as text, "SECRET" for a secret
    if IsSecret(v) then return "SECRET" end
    return tostring(v)
  end
  P("v%s combat=%s  secretMana=%s  secretMax=%s", ns.VersionText(), tostring(InCombatLockdown()),
    tostring(IsSecret(UnitPower("player", MANA))), tostring(IsSecret(UnitPowerMax("player", MANA))))
  P("API: UnitPowerPercent=%s UnitHealthPercent=%s C_CurveUtil=%s LuaCurveType=%s",
    yn(UnitPowerPercent), yn(UnitHealthPercent), yn(C_CurveUtil and C_CurveUtil.CreateColorCurve),
    yn(Enum and Enum.LuaCurveType))
  local ok, err = pcall(function()
    local c = ManaCurve(0.5)
    local lo, hi = c:Evaluate(0.2 * Scale()), c:Evaluate(0.8 * Scale())
    P("curve test (expect 1 / 0): %s / %s", tostring(select(4, lo:GetRGBA())), tostring(select(4, hi:GetRGBA())))
    local r = PowerColor(c)
    P("UnitPowerPercent+curve: %s (variant %s)", r and "ok" or "FAILED", tostring(powerVariant))
  end)
  if not ok then P("curve probe error: %s", S(err)) end
  -- can the game's answer be read back? (0.9.9, asked in a comment: "say in chat when out of
  -- mana"). The alpha a curve gives is put on a hidden texture and read again, and the mana
  -- percentage is put into a hidden text and its width measured. A plain number here would let
  -- the addon test "mana below X"; a secret means it stays a picture only. Nothing is sent.
  local okB, errB = pcall(function()
    local r = PowerColor(ManaCurve(0.5))
    if not r then P("readback: no curve result") return end
    local a = select(4, r:GetRGBA())
    probeFrame = probeFrame or CreateFrame("Frame", nil, UIParent)
    probeFrame:Hide()
    local tex = probeFrame.tex or probeFrame:CreateTexture()
    probeFrame.tex = tex
    local okA = pcall(tex.SetAlpha, tex, a)
    local got = okA and tex:GetAlpha()
    P("readback alpha: set=%s get=%s (mana %s 50%%)", yn(okA), okA and S(got) or "-",
      okA and not IsSecret(got) and (got > 0.5 and "below" or "above") or "?")
    local fs = probeFrame.fs or probeFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    probeFrame.fs = fs
    local pctV = ManaPercent()
    if IsSecret(pctV) or type(pctV) == "number" then
      local okT = pcall(function() fs:SetText(string.format("%.0f", pctV)) end)
      local okW, w = pcall(fs.GetStringWidth, fs)
      local okG, t = pcall(fs.GetText, fs)
      P("readback text: set=%s text=%s width=%s", yn(okT), okG and S(t) or "?", okW and S(w) or "?")
    else
      P("readback text: no percent")
    end
  end)
  if not okB then P("readback error: %s", S(errB)) end
  -- where we are and which rules are on: dungeons and raids add restrictions (Map, Encounter)
  local okI, inInst, kind = pcall(function() return IsInInstance() end)
  P("instance=%s type=%s", okI and S(inInst) or "?", okI and S(kind) or "?")
  local RA = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState
  if RA then
    local st = {}
    -- types 0..5 (Enum.AddOnRestrictionType); states 0 off, 1 activating, 2 on
    for i, name in ipairs({ "combat", "encounter", "challenge", "pvp", "map", "chat" }) do
      local okR, v = pcall(RA, i - 1)
      st[#st + 1] = name .. "=" .. (okR and S(v) or "?")
    end
    P("restrictions: %s", table.concat(st, " "))
  else
    P("restrictions: no API")
  end
  local CS = C_Secrets
  if CS then
    local function q(f) local okQ, v = pcall(f) return okQ and S(v) or "?" end
    P("secret now: auras=%s cooldowns=%s stats=%s", CS.ShouldAurasBeSecret and q(CS.ShouldAurasBeSecret) or "-",
      CS.ShouldCooldownsBeSecret and q(CS.ShouldCooldownsBeSecret) or "-",
      CS.ShouldUnitStatsBeSecret and q(CS.ShouldUnitStatsBeSecret) or "-")
  end
  if ns.OomProbe then
    local okO, line = pcall(ns.OomProbe)
    P("%s", okO and line or "warnings: error")
  end
  P("scale100=%s locked=%s onlyCombat=%s iconsCombat=%s showIcons=%s custom=%d", tostring(ns.scale100 or false),
    tostring(db.locked), tostring(db.onlyCombat), tostring(db.iconsCombat), tostring(db.showIcons ~= false),
    #acct.custom)
  P("almanac=%s added=%s", tostring(ns.almanac and ns.almanac.built or (_G.AlmanacForever and "present" or "no")),
    tostring(ns.almanac and ns.almanac.added or 0))
  -- kept for the bug report: the newest first
  if type(acct.probe) ~= "table" then acct.probe = {} end
  local when = date and date("%Y-%m-%d %H:%M") or tostring(time and time() or "")
  table.insert(acct.probe, 1, { when = when, lines = lines })
  while #acct.probe > PROBE_KEEP do table.remove(acct.probe) end
  Print(L.probeSaved)
end

------------------------------------------------------------------------
-- slash commands
------------------------------------------------------------------------
SLASH_FULLMANAFOREVER1 = "/fmf"
SlashCmdList.FULLMANAFOREVER = function(msg)
  local args = {}
  for w in (msg or ""):gmatch("%S+") do args[#args + 1] = w:lower() end
  local cmd = args[1]
  -- a running self-test would put back what these change
  if cmd == "unlock" or cmd == "lock" or cmd == "test" or cmd == "reset" then ns.SelfTest("stop") end

  if not cmd or cmd == "config" or cmd == "options" then
    if ns.ToggleOptions then ns.ToggleOptions() else Print(L.help) end
  elseif cmd == "items" or cmd == "list" then
    if ns.ToggleLibrary then ns.ToggleLibrary() end
  elseif cmd == "profile" or cmd == "profiles" then
    -- shared | own | copy <name> | undo; nothing: the profile in use and who can be copied
    local P, sub = ns.Profiles, args[2]
    if sub == "shared" or sub == "own" then
      if not P.Use(sub) then Print(L.profNoChar) return end
    elseif sub == "copy" then
      local key, name = nil, args[3] and table.concat(args, " ", 3) -- "Name Surname"
      if name == "shared" then
        -- onto Shared itself it would replace the kept own profile: the window does not
        -- offer it, the command does not either (0.9.2)
        if not P.IsOwn() then Print(L.profHelp) return end
        key, name = P.SHARED, L.profShared
      else
        local o = P.Find(name)
        if o then key, name = o.key, o.name end
      end
      if not key or not P.CopyFrom(key) then Print(L.profUnknown, name or "") return end
      Print(L.profCopied, name)
      return
    elseif sub == "undo" then
      Print(P.Undo() and L.profUndone or L.profNoUndo)
      return
    elseif sub then
      Print(L.profHelp)
      return
    end
    Print(L.profNow, P.IsOwn() and L.profOwn or L.profShared)
    if not sub then
      local names = {}
      for _, o in ipairs(P.Others()) do names[#names + 1] = o.name end
      Print(#names > 0 and L.profList:format(table.concat(names, ", ")) or L.profNone)
      Print(L.profHelp)
    end
  elseif cmd == "hold" then
    ns.SetHold(not held)
    Print(held and L.holdOn or L.holdOff)
    if ns.RefreshOptions then ns.RefreshOptions() end
  elseif cmd == "reset" and args[2] and args[2] ~= "size" then
    Print(L.help) -- a word it does not know: nothing is reset
  elseif cmd == "unlock" then
    db.locked = false; ns.EndTag(); ns.ApplyLock(); Print(L.unlocked)
  elseif cmd == "lock" then
    db.locked = true; ns.ApplyLock(); Print(L.locked)
  elseif cmd == "test" then
    -- test mode and the unlocked frame are one thing now: the same as /fmf unlock
    db.locked = false; ns.EndTag(); ns.ApplyLock(); Print(L.unlocked)
  elseif cmd == "item" and args[2] == "clear" then
    wipe(acct.custom); ns.RebuildLists(); RefreshLibrary(); Print(L.itemClear)
  elseif cmd == "item" then
    if not args[2] or not args[3] then Print(L.itemUsage) return end
    ns.AddCustom(args[2], args[3], args[4])
  elseif cmd == "selftest" then
    ns.SelfTest(args[2])
  elseif cmd == "news" then
    if not (ns.ShowNews and ns.ShowNews(ns.VERSION, true)) then Print(L.newsNone) end
  elseif cmd == "probe" and args[2] == "5sr" then
    if ns.Probe5SR then ns.Probe5SR() end
  elseif cmd == "log" then
    if ns.LogCommand then ns.LogCommand(args[2]) end
  elseif cmd == "intro" then
    if ns.IntroCommand then ns.IntroCommand() end
  elseif cmd == "probe" then
    Probe()
    BugLink()
  elseif cmd == "debug" then
    acct.debug = not acct.debug; wipe(warned); Print(acct.debug and L.debugOn or L.debugOff)
  elseif cmd == "scale" then
    ns.scale100 = not ns.scale100
    ns.InvalidateCurves()
    Print(ns.scale100 and "scale test ON: icons may light up at the wrong mana. /fmf scale or /reload ends it"
      or "scale test off")
  elseif cmd == "reset" and args[2] == "size" then
    ns.ResetSize(); Print(L.resetSize)
  elseif cmd == "reset" then
    ns.ResetPosition(); Print(L.reset)
  else
    Print(L.help)
    BugLink()
  end
  if ns.RefreshOptions then ns.RefreshOptions() end
end

-- only items with a Use effect can restore mana
local function ValidateItem(id)
  local itemID = C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(id)
  if not itemID then return false, L.errUnknown:format(id) end
  local spell = C_Item.GetItemSpell and C_Item.GetItemSpell(id)
  if spell then return true end
  if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(id) then
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return false, L.errLoading:format(id)
  end
  return false, L.errNoUse:format(id)
end

RefreshLibrary = function()
  if ns.RebuildLibrary then ns.RebuildLibrary() end
end

-- returns a whole amount 1..MAX_RESTORE, or nil (also rejects nan and inf)
local function ValidAmount(amount)
  amount = tonumber(amount)
  if not amount or amount ~= amount or amount < 1 or amount > MAX_RESTORE then return nil end
  return math.floor(amount)
end

function ns.AddCustom(id, amount, group)
  id = tonumber(id)
  if not id or id < 1 or id > 2147483647 or id ~= math.floor(id) then
    Print("|cffff4444" .. L.errId .. "|r")
    return false
  end
  amount = ValidAmount(amount)
  if not amount then Print("|cffff4444" .. L.errAmount:format(MAX_RESTORE) .. "|r") return false end
  local ok, err = ValidateItem(id)
  if not ok then Print("|cffff4444" .. err .. "|r") return false end
  local valid, home = false, nil
  for _, g in ipairs(ns.GROUPS) do
    -- only groups this class can see: another class's group has no icon and no row in the
    -- item list, so the item would be added out of sight (0.9.2)
    local mine = ns.ForMyClass(g)
    if g.key == group and not g.spells and mine then valid = true end
    for _, it in ipairs(g.items) do if it.id == id and mine then home = g.key end end
  end
  -- no (valid) category given: a known item stays in its own group, others are potions
  if not valid then group = home or "potion" end
  for i = #acct.custom, 1, -1 do
    if acct.custom[i].id == id then table.remove(acct.custom, i) end
  end
  table.insert(acct.custom, 1, { id = id, max = amount, group = group })
  ns.RebuildLists()
  RefreshLibrary()
  Print(L.itemAdded, id, amount)
  return true
end

function ns.RemoveCustom(id)
  for i = #acct.custom, 1, -1 do
    if acct.custom[i].id == id then table.remove(acct.custom, i) end
  end
  ns.RebuildLists()
  RefreshLibrary()
end

-- addon compartment (minimap addon menu) entry
-- addon menu at the minimap: left-click settings, right-click the item list; a tooltip
-- like other addons have (name, version, what the clicks do)
function FullManaForever_OnCompartmentClick(_, button)
  if button == "RightButton" then
    if ns.ToggleLibrary then ns.ToggleLibrary() end
  elseif ns.ToggleOptions then
    ns.ToggleOptions()
  end
end

function FullManaForever_OnCompartmentEnter(_, frame)
  local L = ns.L
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  GameTooltip:AddDoubleLine("Full Mana Forever", "v" .. ns.VersionText(), 0.4, 0.7, 1, 1, 0.82, 0)
  GameTooltip:AddDoubleLine(L.cmpLeft, L.cmpSettings, 1, 0.82, 0, 1, 1, 1)
  GameTooltip:AddDoubleLine(L.cmpRight, L.libTitle, 1, 0.82, 0, 1, 1, 1)
  GameTooltip:Show()
end

function FullManaForever_OnCompartmentLeave()
  GameTooltip:Hide()
end

------------------------------------------------------------------------
-- boot
------------------------------------------------------------------------
local DB_VERSION = 10 -- the last migration below

local freshInstall = false
local function InitDB()
  -- a new install has nothing to migrate
  if FullManaForeverDB ~= nil and type(FullManaForeverDB) ~= "table" then FullManaForeverDB = nil end
  freshInstall = FullManaForeverDB == nil
  FullManaForeverDB = FullManaForeverDB or { dbVersion = DB_VERSION, intro = ns.IntroFresh() }
  acct = FullManaForeverDB
  ns.acct = acct
  CopyDefaults(ACCOUNT_DEFAULTS, acct)
  acct.scale100 = nil -- saved until 1.1.2: it lit every icon at any mana
  CleanCustom(acct.custom)
  -- migrations up to 8 work on the flat settings of before 0.8.3
  db = acct
  if (db.dbVersion or 0) < 2 then
    if db.runeMargin and db.runeMargin < 0.30 then db.runeMargin = 0.30 end
    db.dbVersion = 2
  end
  if db.dbVersion < 3 then
    for _, c in ipairs(acct.custom) do c.group = c.group or "potion" end
    db.dbVersion = 3
  end
  if db.dbVersion < 4 then
    db.macros = nil
    db.dbVersion = 4
  end
  if db.dbVersion < 5 then
    db.showAdvanced = nil
    db.dbVersion = 5
  end
  if db.dbVersion < 6 then
    -- 0.7.1: the separate test mode is gone (the unlocked frame shows everything); a test
    -- mode left on would have no switch to turn it off
    db.test = nil
    db.dbVersion = 6
  end
  if db.dbVersion < 7 then
    -- 0.8.1: the one-time removal of the old FMF_* macros (0.6.6) is gone; drop its flag and
    -- the test-mode key that 0.7.1 test builds left behind
    db.cleanMacros = nil
    db.test = nil
    db.dbVersion = 7
  end
  if db.dbVersion < 8 then
    -- 0.8.2: the mana numbers have their own switch; "none" was the old way to hide them
    if db.manaText == "none" then db.manaTextOn, db.manaText = false, "number" end
    db.dbVersion = 8
  end
  if db.dbVersion < 9 then
    -- 0.8.3: profiles. The flat settings become "Shared" (Profiles.Migrate)
    db.dbVersion = 9
  end
  ns.Profiles.Init(acct)
  if (acct.dbVersion or 0) < 10 then
    -- 0.8.7: each spell has its own threshold. A changed common one is kept for every spell,
    -- the untouched default (50 %) gives way to the spells' own defaults
    for _, p in pairs(acct.profiles) do
      local t = p.spellThreshold
      if type(t) == "number" and math.abs(t - 0.5) > 0.001 then
        p.spellThr = type(p.spellThr) == "table" and p.spellThr or {}
        for _, sp in ipairs(ns.SPELLS) do
          if not sp.fit and p.spellThr[sp.key] == nil then p.spellThr[sp.key] = t end
        end
      end
      p.spellThreshold = nil
    end
    acct.dbVersion = 10
  end
  db = ns.Profiles.ActiveTable()
  CopyDefaults(DEFAULTS, db)
  ns.SetLanguage(acct.language)
  ns.db = db
  ns.RebuildLists()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_LEVEL_UP") -- the profiles window shows each character's level
boot:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    InitDB()
  elseif event == "PLAYER_ENTERING_WORLD" then
    textFails = 0
  elseif event == "PLAYER_LEVEL_UP" then
    if acct then ns.Profiles.Level(arg1) end
  elseif event == "PLAYER_LOGIN" then
    if not db then InitDB() end -- saved variables not delivered (old beta builds)
    -- name, class and level are certain only now: pick this character's profile again
    ns.Profiles.Init(acct)
    db = ns.Profiles.ActiveTable()
    CopyDefaults(DEFAULTS, db)
    ns.db = db
    ns.RebuildLists() -- player class is known now
    -- an odd spell book (a patch) must not stop the whole addon (0.9.2)
    local okS, errS = pcall(ns.Spells.Rebuild)
    if not okS then WarnOnce("spells", L.warnUpdate:format(tostring(errS))) end
    CreateAnchor()
    ns.SelfTestRecover() -- before the lock, which keeps places
    ns.AutoLock() -- a reload in combat: the fight's start event has already passed
    if ns.InitOptions then
      local ok, err = pcall(ns.InitOptions)
      if not ok then Print(L.warnOptions, tostring(err)) end
    end
    C_Timer.NewTicker(0.1, SafeUpdate)
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- one line only when the version changes (a fresh install gets the introduction instead;
    -- settings from before 0.8.3 have no seenVersion: those players get the version line)
    if not freshInstall and (acct.seenVersion ~= ns.VERSION or (ns.BUILD and acct.seenBuild ~= ns.BUILD)) then
      -- also after a new test build of the same version
      Print(L.loaded, ns.VersionText())
      -- a new version (not a new build of the same one) may bring a short "what's new" window
      -- (a few seconds after the login: the game closes open windows when the loading screen ends)
      -- only news the player has not seen yet: a version without news of its own shows the
      -- newest earlier news only when they are newer than the version updated from (1.0.2)
      if acct.seenVersion ~= ns.VERSION and ns.NewsAfterUpdate then
        acct.newsPending = ns.NewsAfterUpdate(acct.seenVersion, ns.VERSION) or acct.newsPending
      end
    end
    -- the news wait until they were shown: a long loading screen or a quick /reload does not
    -- lose them (1.0 review)
    if acct.newsPending and ns.ShowNews then
      C_Timer.After(5, function()
        local okN, shown = pcall(ns.ShowNews, acct.newsPending)
        if not okN then Debug("news", tostring(shown)) end
        -- nothing to show (switched off, not important): done; shown ones clear themselves
        if okN and not shown then acct.newsPending = nil end
      end)
    end
    acct.seenVersion, acct.seenBuild = ns.VERSION, ns.BUILD
  end
end)
