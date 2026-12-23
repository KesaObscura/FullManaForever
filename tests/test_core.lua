local M, test, eq, ok = T.M, T.test, T.eq, T.ok

-- helpers ------------------------------------------------------------------
local function bar(ns) return M.upvalue(ns.PositionBar, "bar") end
local function buttons(ns) return M.upvalue(ns.Layout, "buttons") end
-- effective visibility of the potion slot: outer shown and some layer with alpha 1
local function slotVisible(ns, i)
  local b = buttons(ns)[i]
  if not b.outer.shown then return false end
  local lit
  for _, l in ipairs(b.layers) do
    if l.shown and l.alpha == 1 and l.gate.alpha == 1 then
      if lit then error("two icons lit in slot " .. i, 2) end
      lit = l
    end
  end
  return lit ~= nil, lit
end
local POT = { [3385] = 2 } -- Lesser Mana Potion, restores up to 360 (max)

-- baseline behaviour ---------------------------------------------------------
test("loads in every language without warnings", function()
  for _, loc in ipairs({ "enUS", "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local ns = M.load(nil, { locale = loc, bags = POT })
    M.tick()
    ns.ToggleOptions(true)
    ns.ToggleLibrary(true)
    eq(#M.warnings(), 0, loc .. " warnings: " .. table.concat(M.warnings(), "|"))
  end
end)

test("potion lights up only when the whole potion fits", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.70; M.tick()   -- deficit 300 < 360
  ok(not slotVisible(ns, 1), "visible at 70%")
  M.state.manaPct = 0.60; M.tick()   -- deficit 400 >= 360
  ok(slotVisible(ns, 1), "hidden at 60%")
end)

test("potion on cooldown is hidden", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 90, 120 }
  M.tick()
  ok(not buttons(ns)[1].outer.shown)
end)

test("old CENTER position is converted to a TOPLEFT pin", function()
  local ns = M.load({ point = { "CENTER", "UIParent", "CENTER", 0, 0 } })
  M.tick()
  eq(ns.db.point[1], "TOPLEFT"); eq(ns.db.point[3], "BOTTOMLEFT")
end)

test("solo/party/raid filter hides icons and bar", function()
  local ns = M.load({ showRaid = false }, { bags = POT })
  M.state.manaPct = 0.2
  M.tick(); ok(buttons(ns)[1].outer.shown, "solo")
  M.state.raid, M.state.group = true, true
  M.tick(); ok(not buttons(ns)[1].outer.shown, "raid"); ok(not bar(ns).shown, "bar in raid")
end)

test("auto bar length does not depend on lit icons, a switched-off group shortens it", function()
  local ns = M.load({ vertical = true, iconSize = 48 }, { bags = POT })
  M.state.manaPct = 1.0; M.tick(); local h1 = bar(ns).h
  M.state.manaPct = 0.2; M.tick()
  ok(slotVisible(ns, 1), "potion not lit")
  eq(bar(ns).h, h1, "a lit icon changed the length")
  ns.db.enabled.rune = false; ns.Layout(true)
  eq(bar(ns).h, h1 - 48 - 6, "a switched-off group still takes room")
end)

-- fixes ------------------------------------------------------------------------
test("mana check failing keeps icons hidden (no wasted potion)", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 1.0
  M.state.powerFails = true
  M.tick()
  ok(not slotVisible(ns, 1), "icon shown at full mana while the mana API fails")
end)

test("mana check recovers after a temporary failure", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.tick(); ok(slotVisible(ns, 1), "before")
  M.state.powerFails = true; M.tick()
  M.state.powerFails = false; M.tick()
  ok(slotVisible(ns, 1), "did not recover")
end)

test("custom item amount is validated", function()
  local ns = M.load(nil)
  for _, bad in ipairs({ 0, -5, 0/0, 1/0, 1e9 }) do
    ok(not ns.AddCustom(4242, bad, "potion"), "accepted " .. tostring(bad))
  end
  ok(ns.AddCustom(4242, 250.7, "potion"), "valid amount rejected")
  eq(ns.acct.custom[1].max, 250)
end)

test("custom entry for a built-in item replaces it instead of doubling", function()
  local ns = M.load(nil)
  ns.AddCustom(3385, 400, "potion")
  local n = 0
  for _, it in ipairs(ns.FullList(1)) do if it.id == 3385 then n = n + 1 end end
  eq(n, 1)
end)

test("equal restore: the sleep potion never wins the tie", function()
  local ns = M.load({ thresholdMode = "avg", disabled = { [12190] = false } },
    { bags = { [13443] = 1, [12190] = 1 } })
  -- put Dreamless Sleep first in the list as a custom item with the same average
  ns.AddCustom(12190, 1200, "potion") -- same as Superior average (900..1500)
  M.state.maxMana = 5000; M.state.manaPct = 0.2; M.tick()
  local _, layer = slotVisible(ns, 1)
  for _, l in ipairs(buttons(ns)[1].layers) do
    if l.shown then ok(l.itemID ~= 12190, "Dreamless Sleep picked") end
  end
end)

test("an error in one group does not blank the others", function()
  local ns = M.load(nil, { bags = { [3385] = 1, [12662] = 1 } })
  M.state.manaPct = 0.1; M.state.maxMana, M.state.maxHP = 5000, 5000
  local real = C_Container.GetItemCooldown
  C_Container.GetItemCooldown = function(id) if id == 3385 then error("boom") end return real(id) end
  M.tick()
  ok(buttons(ns)[2].outer.shown, "rune slot blanked by the potion error")
end)

test("bar does not claim full mana when the value cannot be set", function()
  local ns = M.load(nil)
  M.failSetValue = true; M.tick()
  ok(bar(ns).value ~= 1000, "bar shows full mana")
end)

test("mana text comes back after a loading screen", function()
  local ns = M.load(nil)
  local rawformat = string.format
  string.format = function(f, ...)
    if f == "%d / %d" then error("not now") end
    return rawformat(f, ...)
  end
  local okLoop, err = pcall(function() for _ = 1, 30 do M.tick() end end)
  string.format = rawformat
  assert(okLoop, err)
  M.Fire("PLAYER_ENTERING_WORLD")
  M.state.manaPct = 0.5; M.tick()
  eq(bar(ns).text.text, "500 / 1000")
end)

test("old saved data: the macro cleanup flag and the old test mode are dropped", function()
  local ns = M.load({ dbVersion = 6, cleanMacros = true, test = false })
  eq(ns.db.cleanMacros, nil, "macro flag kept")
  eq(ns.db.test, nil, "test key kept")
  eq(ns.acct.dbVersion, 10)
end)

-- performance ------------------------------------------------------------------
local function perTick(ns, n)
  for _ = 1, 5 do M.tick() end
  M.calls = {}
  collectgarbage("collect"); collectgarbage("stop")
  local before = collectgarbage("count")
  for _ = 1, n do M.tick() end
  local kb = (collectgarbage("count") - before) / n
  collectgarbage("restart")
  return kb, M.calls
end

test("perf: few item API calls per tick", function()
  local ns = M.load(nil, { bags = { [13444] = 1, [13443] = 1, [3827] = 1, [3385] = 1, [12662] = 1 } })
  M.state.maxMana = 5000; M.state.manaPct = 0.5
  local _, calls = perTick(ns, 10)
  local per = (calls.GetItemCount or 0) / 10
  -- at most one count per listed item and tick (the lists grow with the game's items)
  local items = 0
  for i, g in ipairs(ns.GROUPS) do if not g.equipped then items = items + #ns.FullList(i) end end
  ok(per <= items, ("GetItemCount per tick: %s for %d items"):format(per, items))
  ok((calls.IsInRaid or 0) / 10 <= 1, "IsInRaid per tick: " .. (calls.IsInRaid or 0) / 10)
  ok((calls.SetMinMaxValues or 0) <= 1, "SetMinMaxValues every tick")
  ok((calls.CreateColorCurve or 0) == 0, "curves rebuilt every tick")
end)

test("perf: little garbage per tick", function()
  local ns = M.load(nil, { bags = { [13444] = 1, [13443] = 1, [3827] = 1, [3385] = 1, [12662] = 1 } })
  M.state.maxMana = 5000; M.state.manaPct = 0.5
  local kb = perTick(ns, 200)
  ok(kb < 1.5, ("%.2f KB garbage per tick"):format(kb))
end)

test("own entry for a known rune keeps its HP safety check", function()
  local ns = M.load(nil, { bags = { [12662] = 1 } })
  ns.AddCustom(12662, 1400, "rune")
  local it
  for _, x in ipairs(ns.FullList(2)) do if x.id == 12662 then it = x end end
  eq(it.hpCost, 1250); eq(it.hpCrit, 2500)
end)

test("tick marks follow a bar thickness change", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.9; M.tick()
  local t = bar(ns).ticks[1][1]
  local before = t.front.h
  ns.db.barThickness = 30; ns.Layout(true); M.tick()
  eq(t.front.h, before + 14, "tick height after thickness 16 -> 30")
end)

test("own amount for a known rune keeps it in the rune slot", function()
  local ns = M.load(nil, { bags = { [12662] = 1 } })
  SlashCmdList.FULLMANAFOREVER("item 12662 1400")
  local inRune, inPotion = false, false
  for _, it in ipairs(ns.FullList(2)) do if it.id == 12662 then inRune = true end end
  for _, it in ipairs(ns.FullList(1)) do if it.id == 12662 then inPotion = true end end
  ok(inRune, "rune left its slot"); ok(not inPotion, "rune moved into the potion slot")
end)

test("known item added to another category stays in its own slot too", function()
  local ns = M.load(nil)
  ns.AddCustom(12662, 1400, "potion") -- explicit (odd) choice of the player
  local inRune = false
  for _, it in ipairs(ns.FullList(2)) do if it.id == 12662 then inRune = true end end
  ok(inRune, "built-in rune entry removed from the rune slot")
end)

test("reset size restores icon and bar sizes, keeps position and other settings", function()
  local ns = M.load({ iconSize = 80, iconGap = 20, barThickness = 30, barLength = 400, fsrScale = 1.5,
    barColor = "teal", point = { "TOPLEFT", "UIParent", "BOTTOMLEFT", 100, 500 } }, { bags = POT })
  M.tick()
  SlashCmdList.FULLMANAFOREVER("reset size")
  M.tick()
  eq(ns.db.iconSize, 48); eq(ns.db.iconGap, 6); eq(ns.db.barThickness, 16); eq(ns.db.barLength, 0)
  eq(ns.db.fsrScale, 1.3, "text size")
  eq(ns.db.barColor, "teal", "color")
  eq(ns.db.point[4], 100, "x"); eq(ns.db.point[5], 500, "y")
  eq(buttons(ns)[1].outer.w, 48, "icon width")
  eq(bar(ns).h, 16, "bar thickness")
end)

test("options: reset size button resets the sizes", function()
  local ns = M.load({ iconSize = 80 })
  local made, create = {}, CreateFrame
  _G.CreateFrame = function(...) local f = create(...); made[#made + 1] = f; return f end
  ns.ToggleOptions(true)
  _G.CreateFrame = create
  local btn, yes
  for _, f in ipairs(made) do
    if f.text == ns.L.optResetSize then btn = f end
    if f.text == ns.L.yes and not yes then yes = f end
  end
  ok(btn, "no reset size button")
  btn.scripts.OnClick(btn)
  eq(ns.db.iconSize, 80, "reset without asking first (0.9.1)")
  yes.scripts.OnClick(yes)
  eq(ns.db.iconSize, 48)
end)

-- level requirement -------------------------------------------------------------
-- level 16: Lesser Mana Potion (14) is fine, Mana Potion (22) and Greater (31) are not
local LOW = { level = 16, minLevel = { [3385] = 14, [3827] = 22, [6149] = 31 },
  bags = { [3385] = 2, [3827] = 2, [6149] = 2 } }

test("items above your level are never suggested", function()
  local ns = M.load(nil, LOW)
  M.state.manaPct = 0.05; M.tick()  -- low enough for any potion
  local vis, l = slotVisible(ns, 1)
  ok(vis, "no potion shown")
  eq(l.itemID, 3385, "suggested item")
  for _, layer in ipairs(buttons(ns)[1].layers) do
    ok(not (layer.shown and (layer.itemID == 3827 or layer.itemID == 6149)), "too-high potion in a layer")
  end
end)

test("strongest only also skips items above your level", function()
  local ns = M.load({ pickMode = "strongest" }, LOW)
  M.state.manaPct = 0.05; M.tick()
  local vis, l = slotVisible(ns, 1)
  ok(vis, "no potion shown"); eq(l.itemID, 3385)
  local item = ns.GetStatus(1)
  eq(item.id, 3385, "status names a potion you cannot drink")
end)

test("after a level-up the stronger potion comes back", function()
  local ns = M.load(nil, LOW)
  M.state.level = 31
  M.state.manaPct = 0.05; M.tick()
  local _, l = slotVisible(ns, 1)
  eq(l.itemID, 6149)
end)

test("an item the game has not loaded yet is not hidden", function()
  local ns = M.load(nil, { level = 16, uncached = { [3827] = true }, bags = { [3827] = 2 } })
  M.state.manaPct = 0.05; M.tick()
  local vis, l = slotVisible(ns, 1)
  ok(vis, "unknown item hidden"); eq(l.itemID, 3827)
end)

local function diagApis()
  _G.GetPowerRegen = function() return M.secret(3), 1 end
  _G.C_Spell = { GetSpellPowerCost = function() return { { type = 0, cost = 50 } } end,
    GetSpellName = function() return "Heal" end }
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) if i == 1 then return { name = "Innervate", spellId = 29166 } end end,
    GetPlayerAuraBySpellID = function(id) if id == 15271 then return { spellId = 15271 } end end }
end
local function noDiagApis() _G.GetPowerRegen, _G.C_Spell, _G.C_UnitAuras = nil, nil, nil end
local function diagFrame(ns) return M.upvalue(M.upvalue(ns.Probe5SR, "Start"), "frame") end

test("/fmf probe 5sr reports casts, costs and regen, then stops", function()
  local ns = M.load(nil)
  diagApis()
  SlashCmdList.FULLMANAFOREVER("probe 5sr")
  local probe = M.upvalue(ns.Probe5SR, "probe")
  ok(probe.running, "probe not running")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 2050)
  local all = table.concat(M.printed, "\n")
  ok(all:find("spell=2050 Heal", 1, true), "cast not printed")
  ok(all:find("cost=50", 1, true), "cost not printed")
  ok(all:find("base=SECRET casting=1", 1, true), "secret regen not marked")
  ok(all:find("Innervate(29166)", 1, true), "buffs not printed")
  local real = GetTime
  _G.GetTime = function() return 131 end
  local f = diagFrame(ns)
  f.scripts.OnUpdate(f)
  _G.GetTime = real
  ok(not probe.running, "probe did not stop")
  ok(not f.scripts.OnUpdate, "collector still running")
  ok(table.concat(M.printed, "\n"):find("probe done", 1, true), "no done line")
  eq(#M.warnings(), 0, "warnings")
  noDiagApis()
end)

test("/fmf log records into the saved log, never secret contents", function()
  local ns = M.load(nil)
  diagApis()
  SlashCmdList.FULLMANAFOREVER("log on")
  M.Fire("PLAYER_REGEN_DISABLED")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 2050)
  M.Fire("UNIT_AURA", "player")
  local f = diagFrame(ns)
  f.scripts.OnUpdate(f) -- one sample
  SlashCmdList.FULLMANAFOREVER("log off")
  local lines = FullManaForeverLog.lines
  local all = table.concat(lines, "\n")
  ok(all:find("---- session", 1, true), "no session header")
  ok(all:find("combat start", 1, true), "combat not logged")
  ok(all:find("spell=2050 Heal cost: type=0 cost=50", 1, true), "cast not logged")
  ok(all:find("log off", 1, true), "off not logged")
  ok(all:find("byID SpiritTap=yes Innervate=no", 1, true), "buffs by ID not logged")
  ok(all:find("text=ok", 1, true), "secret text test not logged")
  for _, l in ipairs(lines) do
    eq(type(l), "string", "non-string line")
    ok(not issecretvalue(l), "secret stored")
  end
  ok(not FullManaForeverLog.on, "still on")
  noDiagApis()
end)

test("/fmf log keeps running after a reload until switched off", function()
  M.reset()
  local ns = M.load(nil)
  SlashCmdList.FULLMANAFOREVER("log on")
  local saved = FullManaForeverLog
  -- reload: same saved table comes back
  ns = M.load(nil)
  _G.FullManaForeverLog = saved
  M.Fire("PLAYER_LOGIN")
  ok(FullManaForeverLog.on, "log not on after reload")
  ok(diagFrame(ns).scripts.OnUpdate, "collector not running after reload")
  SlashCmdList.FULLMANAFOREVER("log clear")
  eq(#FullManaForeverLog.lines, 0, "not cleared")
end)

-- five-second rule and regen on the mana bar (0.7.0) ----------------------------------
local function regenApis(base, casting)
  _G.GetPowerRegen = function() return base, casting end
  _G.C_Spell = { GetSpellPowerCost = function(id)
    if id == 5019 then return {} end                 -- wand: no cost
    return { { type = 0, cost = 60 } }
  end }
end
local function noRegenApis() _G.GetPowerRegen, _G.C_Spell = nil, nil end

test("a spell that costs mana starts the five-second rule, a wand does not", function()
  local ns = M.load(nil, { bags = POT })
  regenApis(14.75, 0)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 5019)
  eq(ns.FsrLeft(), 0, "wand started the rule")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 598)
  eq(ns.FsrLeft(), 0, "someone else's cast started the rule")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  eq(ns.FsrLeft(), 5, "smite did not start the rule")
  M.tick()
  ok(bar(ns).fsr.shown, "strip hidden during the rule")
  eq(bar(ns).fsr.value, 5)
  eq(bar(ns).regen.text, "0.0/s", "regen during the rule")
  eq(bar(ns).fsrText.text, "5", "whole seconds at the end of the bar")
  ok(bar(ns).fsrText.shown, "seconds hidden")
  local real = GetTime
  _G.GetTime = function() return 106 end
  M.tick()
  _G.GetTime = real
  ok(not bar(ns).fsr.shown, "strip still shown after 5 s")
  ok(not bar(ns).fsrText.shown, "seconds still shown after 5 s")
  eq(bar(ns).regen.text, "14.8/s", "normal regen text")
  noRegenApis()
end)

test("secret regen in combat is shown as text, per second", function()
  local ns = M.load(nil, { bags = POT })
  regenApis(M.secret(14.75), M.secret(0))
  M.tick()
  eq(bar(ns).regen.text, "14.8/s")
  noRegenApis()
end)

test("five-second rule and regen text can be switched off", function()
  local ns = M.load({ fsr = false, regenText = false }, { bags = POT })
  regenApis(14.75, 0)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  M.tick()
  ok(not bar(ns).fsr.shown, "strip shown while off")
  ok(not (bar(ns).regen.shown and bar(ns).regenBox.shown), "regen text shown while off")
  noRegenApis()
end)

test("during the rule in combat the secret casting rate is shown", function()
  local ns = M.load(nil, { bags = POT })
  regenApis(M.secret(23.25), M.secret(11.63))
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  M.tick()
  eq(bar(ns).regen.text, "11.6/s")
  noRegenApis()
end)


test("the regen unit is translated and sits right after the number", function()
  local ns = M.load({ language = "ruRU" }, { bags = POT, locale = "ruRU" })
  regenApis(M.secret(14.75), M.secret(0))
  M.tick()
  eq(bar(ns).regen.text, "14.8/с")
  noRegenApis()
end)

-- mana text like the game's "Status Text" ------------------------------------------------
local function withScale100(fn)
  M.SCALE100 = {}
  _G.CurveConstants = { ScaleTo100 = M.SCALE100 }
  fn()
  _G.CurveConstants, M.SCALE100 = nil, nil
end

test("mana text: number, percentage, both, or switched off", function()
  withScale100(function()
    local ns = M.load({ manaText = "percent" }, { bags = POT })
    M.state.manaPct = 0.89; M.tick()
    eq(bar(ns).text.text, "89%")
    ns.db.manaText = "both"; ns.db.vertical = false; M.tick()
    eq(bar(ns).text.text, "89%   890 / 1000")
    ns.db.vertical = true; M.tick()
    eq(bar(ns).text.text, "89%\n890 / 1000", "column: two lines")
    ns.db.manaTextOn = false; M.tick()
    ok(not bar(ns).manaBox.shown, "mana numbers shown while switched off")
    ns.db.manaTextOn = true; ns.db.manaText = "number"; M.tick()
    ok(bar(ns).manaBox.shown, "mana numbers not back")
    eq(bar(ns).text.text, "890 / 1000")
  end)
end)

test("mana text: without the game's percent curve the number is shown", function()
  local ns = M.load({ manaText = "percent" }, { bags = POT })
  M.state.manaPct = 0.89; M.tick()
  eq(bar(ns).text.text, "890 / 1000")
end)

test("bar markers stay inside the bar; the main one is thicker", function()
  local ns = M.load({ vertical = false }, { bags = { [3385] = 2, [2455] = 2 } })
  M.state.manaPct = 0.95; M.tick()
  local ticks = bar(ns).ticks[1]
  eq(ticks[1].front.h, 16, "main marker sticks out")
  eq(ticks[1].front.w, 3, "main marker not thicker")
  eq(ticks[1].front.alpha, 1)
  ok(ticks[2].front.shown, "second marker missing")
  eq(ticks[2].front.h, 16); eq(ticks[2].front.w, 2)
end)

test("the unlocked frame (test mode) shows the five-second rule without casting", function()
  local ns = M.load({ locked = false }, { bags = POT })
  regenApis(14.75, 0)
  M.tick()
  ok(bar(ns).fsr.shown, "strip hidden in test mode")
  ok(bar(ns).fsrText.shown, "seconds hidden in test mode")
  eq(bar(ns).regen.text, "14.8/s", "regen shows the real rate")
  ns.db.locked, ns.db.fsr = true, true
  M.tick()
  ok(not bar(ns).fsr.shown, "strip still shown after locking")
  ns.db.locked, ns.db.fsr = false, false
  M.tick()
  ok(not bar(ns).fsr.shown, "strip shown although switched off")
  noRegenApis()
end)

test("five-second seconds never cover the mana numbers or the frame label", function()
  local ns = M.load({ vertical = false, fsrScale = 2 }, { bags = POT })
  local b = bar(ns)
  local p = b.fsrBox.points[1]
  eq(p[1], "RIGHT"); eq(p[3], "LEFT", "row: seconds not left of the bar")
  ns.db.vertical = true; ns.Layout(true)
  local label = M.upvalue(ns.ApplyLock, "anchor").label
  ok(label.points[1][5] >= 8 + 28, "column: label not above the seconds: " .. tostring(label.points[1][5]))
  ns.db.fsr = false; ns.Layout(true)
  eq(label.points[1][5], 8, "label offset without the rule")
end)

test("/fmf test is the same as /fmf unlock (no toggle); an old test mode is switched off", function()
  local ns = M.load({ test = true, dbVersion = 5 })
  eq(ns.db.test, nil, "old test mode left on")
  eq(ns.db.locked, true)
  SlashCmdList.FULLMANAFOREVER("test")
  eq(ns.db.locked, false, "/fmf test did not unlock")
  SlashCmdList.FULLMANAFOREVER("test")
  eq(ns.db.locked, false, "a second /fmf test locked the frame again")
  SlashCmdList.FULLMANAFOREVER("lock")
  eq(ns.db.locked, true)
end)

test("row: mana numbers outside the bar, on the side away from the icons", function()
  local ns = M.load({ vertical = false, barPosition = "below" }, { bags = POT })
  local p = bar(ns).manaBox.points[1]
  eq(p[1], "TOP"); eq(p[2], bar(ns)); eq(p[3], "BOTTOM", "bar under the icons: numbers not below it")
  ns.db.barPosition = "above"; ns.Layout(true)
  p = bar(ns).manaBox.points[1]
  eq(p[1], "BOTTOM"); eq(p[2], bar(ns)); eq(p[3], "TOP", "bar above the icons: numbers not above it")
  local label = M.upvalue(ns.ApplyLock, "anchor").label
  eq(label.points[1][2], bar(ns).text, "frame label not above the numbers")
end)

-- 0.7.1 review ---------------------------------------------------------------------
test("rune stays hidden when max HP cannot be read (no HP check, no risk)", function()
  local ns = M.load(nil, { bags = { [12662] = 1 } })
  M.state.maxMana, M.state.manaPct, M.state.maxHP = 5000, 0.05, 4000 -- the rune (up to 1500) fits
  M.tick()
  ok(slotVisible(ns, 2), "rune hidden although HP is readable and full")
  M.state.maxHP = M.secret(4000)
  M.tick()
  ok(not slotVisible(ns, 2), "rune shown without an HP check")
end)

test("a cooldown waiting for the end of combat counts as not ready", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 0, 0, 0 } -- drunk in combat: enable 0 until combat ends
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "potion shown while its cooldown waits")
  M.state.cooldowns[3385] = nil
  M.tick()
  ok(buttons(ns)[1].outer.shown, "potion not back when ready")
end)

test("regen text turns gold during the rule even with the strip switched off", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  regenApis(14.75, 0)
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "normal colour")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  M.tick()
  eq(bar(ns).regen.text, "0.0/s", "casting rate not shown at once")
  eq(bar(ns).regen.color[1], 1, "casting rate not gold")
  ok(not bar(ns).fsr.shown, "strip shown although switched off")
  noRegenApis()
end)

test("a new install has nothing to migrate", function()
  local ns = M.load(nil)
  eq(ns.acct.dbVersion, 10)
  eq(ns.db.cleanMacros, nil, "macro cleanup on a new install")
  eq(ns.db.manaTextOn, true, "mana numbers off on a new install")
end)

test("switching the mana text off hides it even after format failures", function()
  local ns = M.load(nil, { bags = POT })
  _G.UnitPower = function() return {} end -- "%d" cannot format a table
  for _ = 1, 25 do M.tick() end
  ns.db.manaTextOn = false
  bar(ns).text.text = "stale"
  M.tick()
  ok(not bar(ns).manaBox.shown, "stale mana text still shown")
end)

test("old saved data: mana text 'none' becomes the switched-off mana numbers", function()
  local ns = M.load({ dbVersion = 7, manaText = "none" })
  eq(ns.db.manaTextOn, false, "mana numbers back on")
  eq(ns.db.manaText, "number", "'none' left in the list setting")
  ns = M.load({ dbVersion = 7, manaText = "both" })
  eq(ns.db.manaTextOn, true); eq(ns.db.manaText, "both")
end)

test("item ids out of range are rejected", function()
  local ns = M.load(nil)
  for _, id in ipairs({ "inf", "1e300", "0", "1.5" }) do
    ok(not ns.AddCustom(id, 300, "potion"), id .. " accepted")
  end
  ok(ns.AddCustom(4242, 300, "potion"), "valid id rejected")
end)

test("only the player's unit events are heard (no raid-wide handler calls)", function()
  local ns = M.load(nil)
  SlashCmdList.FULLMANAFOREVER("log on")
  local n = 0
  for f in pairs(M.eventFrames) do
    for e in pairs(f.events or {}) do
      if e:find("^UNIT_") and not f.allUnits then
        n = n + 1
        ok(f.unitFilter and f.unitFilter[e] and f.unitFilter[e].player, e .. " registered for every unit")
      end
    end
  end
  ok(n >= 2, "unit events found: " .. n)
  SlashCmdList.FULLMANAFOREVER("log off")
end)

test("/fmf log on with a full log says so instead of claiming it runs", function()
  local ns = M.load(nil)
  FullManaForeverLog.lines = {}
  for i = 1, 6000 do FullManaForeverLog.lines[i] = "x" end
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("log on")
  ok(not FullManaForeverLog.on, "log on although full")
  eq(#FullManaForeverLog.lines, 6000, "lines added past the limit")
  local all = table.concat(M.printed, "\n")
  ok(all:find("log full", 1, true), "no full message")
  ok(not all:find("log ON", 1, true), "claims the log runs")
end)

test("a failing sample does not keep the probe running", function()
  local ns = M.load(nil)
  SlashCmdList.FULLMANAFOREVER("probe 5sr")
  local fsr = ns.FsrLeft
  ns.FsrLeft = function() error("surprise") end
  local f = diagFrame(ns)
  local real = GetTime
  _G.GetTime = function() return 115 end
  f.scripts.OnUpdate(f)
  _G.GetTime = function() return 131 end
  f.scripts.OnUpdate(f)
  _G.GetTime = real
  ns.FsrLeft = fsr
  ok(not M.upvalue(ns.Probe5SR, "probe").running, "probe still running")
  ok(not f.scripts.OnUpdate, "collector still running")
end)

test("a probe started during a log counts its seconds from its own start", function()
  local ns = M.load(nil)
  diagApis()
  SlashCmdList.FULLMANAFOREVER("log on")
  local real = GetTime
  _G.GetTime = function() return 500 end
  SlashCmdList.FULLMANAFOREVER("probe 5sr")
  M.printed = {}
  _G.GetTime = function() return 503 end
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 2050)
  _G.GetTime = real
  ok(M.printed[1] and M.printed[1]:find("[^%d%.]3%.0 cast"), "chat stamp: " .. tostring(M.printed[1]))
  SlashCmdList.FULLMANAFOREVER("log off")
  noDiagApis()
end)

test("/fmf log records max health and the potion cooldowns as the game reports them", function()
  local ns = M.load(nil, { bags = POT })
  diagApis()
  M.state.maxHP = M.secret(2000)
  M.state.cooldowns[3385] = { 95, 120, 0 }
  SlashCmdList.FULLMANAFOREVER("log on")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 438)
  local f = diagFrame(ns)
  f.scripts.OnUpdate(f)
  SlashCmdList.FULLMANAFOREVER("log off")
  local all = table.concat(FullManaForeverLog.lines, "\n")
  ok(all:find("maxHP=SECRET", 1, true), "max health not logged")
  ok(all:find("pots 3385 x2 cd=95+120 en=0 ready=false", 1, true), "potion cooldown not logged: " .. all)
  -- the long potion line only when it changed (0.9.2): the sample after the cast says "same"
  eq(select(2, all:gsub("pots 3385", "")), 1, "unchanged potions written twice")
  ok(all:find("potions=same", 1, true), "sample line without the potion note")
  noDiagApis()
end)

test("/fmf log records group members' casts and the chat test", function()
  local ns = M.load(nil)
  M.state.group = true
  _G.GetNumGroupMembers = function() return 3 end
  _G.UnitName = function(u) return u == "player" and "Me" or ("N" .. u) end
  _G.UnitClass = function(u) if u == "party1" then return "Druid", "DRUID" end return "Class", "PRIEST" end
  SlashCmdList.FULLMANAFOREVER("log on")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "g", 29166)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "party2", "g", M.secret(5185))
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "g", 133)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "party2", "g", 585) -- Smite twice: logged once
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "party2", "g", 585)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "g", 19742) -- Blessing of Wisdom twice: both
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "g", 19742)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", M.secret("party1"), "g", 1)
  local sent = {}
  _G.SendChatMessage = function(text, kind, _, to) sent[#sent + 1] = kind .. ":" .. tostring(to) end
  _G.C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
    SendAddonMessage = function(p, text, kind, to) sent[#sent + 1] = "addon:" .. p .. ":" .. tostring(to or kind); return 0 end }
  SlashCmdList.FULLMANAFOREVER("log chat")
  M.Fire("CHAT_MSG_ADDON", "FMF", "test", "WHISPER", "Me")
  SlashCmdList.FULLMANAFOREVER("log off")
  local f = diagFrame(ns)
  f.scripts.OnUpdate(f)
  for g in pairs(M.eventFrames) do
    if g.allUnits then ok(not next(g.events), "group listener still registered after log off") end
  end
  local all = table.concat(FullManaForeverLog.lines, "\n")
  _G.SendChatMessage, _G.C_ChatInfo, _G.UnitName, _G.GetNumGroupMembers = nil, nil, nil, nil
  ok(all:find("group roster members=3 raid=false", 1, true), "roster: " .. all)
  -- other players' names never go into the log (bug reports are often public; 0.9.2)
  ok(all:find("group member party2 PRIEST level=60 who=readable", 1, true), "roster member")
  ok(all:find("group cast party1 DRUID spell=29166 ? WATCH Innervate combat=false who=readable", 1, true), "innervate: " .. all)
  ok(not all:find("Nparty", 1, true), "a group member's name in the log")
  ok(all:find("group cast party2 PRIEST spell=SECRET", 1, true), "secret group cast")
  ok(not all:find("nameplate3", 1, true), "non-group unit logged")
  local function count(pat) local n = 0; for _ in all:gmatch(pat) do n = n + 1 end return n end
  eq(count("spell=585 "), 1, "a plain spell is logged once per class")
  eq(count("WATCH Wisdom"), 2, "a mana spell is logged every time")
  ok(all:find("group cast unit=SECRET spell=1", 1, true), "secret unit")
  -- no whisper any more (one's own first name does not arrive in Forever), only the group
  -- 0.9.20: and one visible line in the group chat, with the game's chat state
  eq(sent[1], "addon:FMF:PARTY"); eq(sent[2], "PARTY:nil"); eq(sent[3], nil)
  ok(all:find("chat test combat=false prefix=true group=PARTY addonmsg=sent 0 say=sent", 1, true), "chat test line: " .. all)
  ok(all:find("addon msg text=test channel=WHISPER sender=readable", 1, true), "addon message not logged")
  ok(not all:find("sender=Me", 1, true), "the sender's name in the log")
end)

-- own mana spells (0.8.0) ------------------------------------------------------------
local SPELL_SLOT = 6
-- a spell book with the given spells (name = "Spell<id>"), cooldowns from cds[id] = { start, dur }
local function spellApis(book, opts)
  opts = opts or {}
  local cds = opts.cds or {}
  _G.Enum.SpellBookSpellBank = { Player = 0 }
  _G.Enum.SpellBookItemType = { Spell = 1, FutureSpell = 3 }
  _G.C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { name = "Class", itemIndexOffset = 0, numSpellBookItems = #book } end,
    GetSpellBookItemInfo = function(i)
      local id = book[i]
      return { spellID = id, name = opts.names and opts.names[id] or ("Spell" .. id),
        itemType = opts.future and opts.future[id] and 3 or 1 }
    end,
  }
  _G.C_Spell = {
    GetSpellName = function(id) return opts.names and opts.names[id] or ("Spell" .. id) end,
    GetSpellTexture = function(id) return "tex" .. id end,
    GetSpellDescription = function(id) return opts.desc and opts.desc[id] or "" end,
    GetSpellLevelLearned = function(id) return opts.learned and opts.learned[id] or 0 end,
    GetSpellCooldown = function(id)
      if opts.secretCd then return M.secret({}) end
      local c = cds[id] or { 0, 0 }
      return { startTime = c[1], duration = c[2], isEnabled = c[3] ~= false }
    end,
    GetSpellPowerCost = function(id)
      if id == 5019 then return {} end -- wand
      return { { type = 0, cost = 50 } }
    end,
  }
  _G.GetSpellBaseCooldown = function(id) return (opts.base and opts.base[id] or 0) * 1000, 1500 end
  return cds
end
local function noSpellApis() _G.C_SpellBook, _G.C_Spell, _G.GetSpellBaseCooldown = nil, nil, nil end
local function spellSlot(ns) return slotVisible(ns, SPELL_SLOT) end

test("Evocation lights up when ready and mana is at or below its own threshold (35 %)", function()
  local ns = M.load(nil, { class = "MAGE" })
  spellApis({ 12051 })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.4; M.tick()
  ok(not spellSlot(ns), "shown above 35%")
  M.state.manaPct = 0.3; M.tick()
  local vis, l = spellSlot(ns)
  ok(vis, "hidden at 30%")
  eq(l.icon.texture, "tex12051")
  noSpellApis()
end)

test("own spell on cooldown: exact out of combat, counted from the cast in combat", function()
  local ns = M.load(nil, { class = "MAGE" })
  ns.db.cdShow = 0 -- the icon is not shown before it is ready (counting checked here)
  local cds = spellApis({ 12051 }, { base = { [12051] = 480 } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2
  cds[12051] = { 99, 1.5 } -- only the global cooldown
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  M.tick()
  ok(spellSlot(ns), "global cooldown hides the spell")
  cds[12051] = { 90, 480 }
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  M.tick()
  ok(not spellSlot(ns), "spell on cooldown shown out of combat")
  -- in combat the game's cooldown is secret: our own count from the cast decides
  cds[12051] = nil
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  M.tick()
  ok(spellSlot(ns), "not ready again after its cooldown")
  spellApis({ 12051 }, { secretCd = true, base = { [12051] = 480 } })
  M.state.combat = true
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 12051)
  M.tick()
  ok(not spellSlot(ns), "shown in combat right after the cast")
  local real = GetTime
  _G.GetTime = function() return 100 + 479 end
  M.tick()
  ok(not spellSlot(ns), "shown before 480 s")
  _G.GetTime = function() return 100 + 481 end
  M.tick()
  _G.GetTime = real
  ok(spellSlot(ns), "not shown after 480 s")
  noSpellApis()
end)

test("Life Tap lights up when its mana fits, with the rune health check", function()
  local ns = M.load(nil, { class = "WARLOCK" })
  spellApis({ 1454 }, { desc = { [1454] = "Converts 300 Health into 300 Mana for you." } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.8; M.tick() -- deficit 200 < 300
  ok(not spellSlot(ns), "shown although 300 mana do not fit")
  M.state.manaPct = 0.6; M.tick() -- deficit 400
  ok(spellSlot(ns), "hidden although 300 mana fit")
  M.state.healthPct = 0.4; M.tick() -- 300/2000 + 30% = 45% needed
  ok(not spellSlot(ns), "shown with too little health")
  noSpellApis()
end)

test("Life Tap with its own threshold: lights up only when it fits and the mana is at or below it", function()
  local ns = M.load({ spellThr = { lifetap = 0.5 } }, { class = "WARLOCK" })
  spellApis({ 1454 }, { desc = { [1454] = "Converts 300 Health into 300 Mana for you." } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.6; M.tick() -- 300 fit, but above 50 %
  ok(not spellSlot(ns), "shown above its own threshold")
  M.state.manaPct = 0.45; M.tick()
  ok(spellSlot(ns), "hidden at or below its own threshold")
  ns.db.spellThr.lifetap = 0.95; M.state.manaPct = 0.9; M.tick() -- below 95 %, but 300 do not fit
  ok(not spellSlot(ns), "shown although 300 mana do not fit")
  noSpellApis()
end)

test("no mana spells: no slot, no room on the bar; spells are not items", function()
  local ns = M.load(nil, { class = "PRIEST" })
  local before = ns.AutoBarLength()
  spellApis({ 585 })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.1; M.tick()
  ok(not buttons(ns)[SPELL_SLOT].outer.shown, "slot without spells")
  eq(ns.AutoBarLength(), before, "bar room for a missing spell slot")
  spellApis({ 14751 })
  ns.Spells.Rebuild()
  ok(ns.AutoBarLength() > before, "no bar room for Inner Focus")
  ns.AddCustom(4242, 300, "spell")
  for _, c in ipairs(ns.acct.custom) do eq(c.group, "potion", "own item went into the spell slot") end
  noSpellApis()
end)

test("unlocked frame previews the own spell; options show its status", function()
  local ns = M.load({ locked = false }, { class = "PRIEST" })
  spellApis({ 14751 }, { names = { [14751] = "Inner Focus" } })
  ns.Spells.Rebuild()
  M.tick()
  local vis, l = spellSlot(ns)
  ok(vis, "no preview"); eq(l.icon.texture, "tex14751")
  ns.db.locked = true
  ns.ToggleOptions(true)
  local found
  for _, r in ipairs(M.upvalue(ns.RefreshOptions, "groupRows")) do
    if ns.GROUPS[r.i].spells then found = r.st.text end
  end
  ok(found and found:find(ns.L.stSpellReady:format("Inner Focus", 75), 1, true), "status: " .. tostring(found))
  noSpellApis()
end)

test("the spell threshold has its own marker on the mana bar", function()
  local ns = M.load({ spellThreshold = 0.3 }, { class = "PRIEST" })
  spellApis({ 1259823 })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.9; M.tick()
  local t = bar(ns).ticks[SPELL_SLOT][1]
  ok(t.front.shown, "no marker for own spells")
  local p = t.front.points[1]
  local len = bar(ns):GetWidth()
  ok(math.abs(p[4] - len * 0.3) < 0.01, "marker not at 30 %: " .. tostring(p[4]) .. " of " .. tostring(len))
  noSpellApis()
end)

test("a global cooldown (cast, wand shot) does not hide the potions", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 99.5, 1.5 } -- every wand shot / cast starts this on items too
  M.tick()
  ok(buttons(ns)[1].outer.shown, "potion hidden by the global cooldown")
  ok(bar(ns).ticks[1][1].front.shown, "potion marker hidden by the global cooldown")
  M.state.cooldowns[3385] = { 90, 120 } -- the potion's own cooldown still hides it
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "potion shown on its own cooldown")
end)

test("a wand shot shows a short sweep on the potion instead of hiding it", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 99, 1.8 }
  M.tick()
  local vis, l = slotVisible(ns, 1)
  ok(vis, "potion hidden during the wand's cooldown")
  ok(l.sweep, "no sweep frame on the icon")
  eq(l.sweep.cdStart, 99, "sweep not started"); eq(l.sweep.cdDur, 1.8)
  ok(l.sweep.hideNumbers, "countdown numbers on a 1.8 s sweep")
  M.calls = {}
  M.tick()
  eq(M.calls.SetCooldown or 0, 0, "sweep set again every tick")
  M.state.cooldowns[3385] = { 99, 4.5 } -- slow bow / two-hander: still not the potion's own
  M.tick()
  ok(slotVisible(ns, 1), "potion hidden by a 4.5 s swing")
  M.state.cooldowns[3385] = nil
  M.tick()
  eq(l.sweep.cdStart, nil, "sweep left on after the wait")
end)

test("nothing is shown while the character is dead or a ghost", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.tick()
  ok(buttons(ns)[1].outer.shown and bar(ns).shown, "not shown alive")
  M.state.dead = true
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "potion shown while dead")
  ok(not bar(ns).shown, "mana bar shown while dead")
  ns.db.locked = false
  M.tick()
  ok(buttons(ns)[1].outer.shown, "unlocked frame hidden while dead")
  ns.db.locked = true
  M.state.dead = false
  M.tick()
  ok(buttons(ns)[1].outer.shown and bar(ns).shown, "not back after resurrection")
end)

-- 0.8.1 review ---------------------------------------------------------------------
local function at(t, fn) local real = GetTime; _G.GetTime = function() return t end; fn(); _G.GetTime = real end

test("0.9.14: an own spell's cooldown is read after a change or once a second, not on every update", function()
  local ns = M.load(nil, { class = "MAGE" })
  local reads = 0
  spellApis({ 12051 }, { base = { [12051] = 480 } })
  local get = C_Spell.GetSpellCooldown
  C_Spell.GetSpellCooldown = function(...) reads = reads + 1 return get(...) end
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2
  at(100, function() M.tick() end)
  local first = reads
  for k = 1, 5 do at(100 + k * 0.1, function() M.tick() end) end
  eq(reads, first, "read on every update")
  M.Fire("SPELL_UPDATE_COOLDOWN")
  at(100.6, function() M.tick() end)
  eq(reads, first + 1, "not read after a cooldown change")
  at(101.7, function() M.tick() end)
  eq(reads, first + 2, "not read again after a second")
  noSpellApis()
end)


test("every spell cooldown is read before combat, not only the first ready spell's", function()
  local ns = M.load(nil, { class = "MAGE" })
  local cds = spellApis({ 12051, 1259823 }, { base = { [12051] = 480, [1259823] = 120 } })
  cds[1259823] = { 90, 120 } -- Eureka! on cooldown from before the reload
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick() -- out of combat: Evocation ready, shown first
  spellApis({ 12051, 1259823 }, { secretCd = true, base = { [12051] = 480, [1259823] = 120 } })
  M.state.combat = true
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 12051)
  M.tick()
  ok(not spellSlot(ns), "Eureka! shown in combat while still on cooldown")
  at(211, function() M.tick() end)
  ok(spellSlot(ns), "Eureka! not back after its cooldown")
  noSpellApis()
end)

test("with 'only in combat' the cooldowns are still read out of combat", function()
  local ns = M.load({ onlyCombat = true }, { class = "MAGE" })
  local cds = spellApis({ 12051 }, { base = { [12051] = 480 } })
  cds[12051] = { 90, 480 }
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick()
  spellApis({ 12051 }, { secretCd = true, base = { [12051] = 480 } })
  M.state.combat = true; M.tick()
  ok(not spellSlot(ns), "Evocation shown in combat although on cooldown")
  noSpellApis()
end)

test("a spell whose cooldown was never read counts as not ready in combat", function()
  local ns = M.load(nil, { class = "MAGE" })
  spellApis({ 12051 }, { secretCd = true })
  ns.Spells.Rebuild()
  M.state.combat = true; M.state.manaPct = 0.2; M.tick()
  ok(not spellSlot(ns), "unknown cooldown shown as ready")
  noSpellApis()
end)

test("Inner Focus: its cooldown starts when the next spell uses the buff", function()
  local ns = M.load(nil, { class = "PRIEST" })
  ns.db.cdShow = 0 -- the icon is not shown before it is ready (counting checked here)
  local cds = spellApis({ 14751 }, { base = { [14751] = 180 } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick()
  ok(spellSlot(ns), "Inner Focus not shown when ready")
  cds[14751] = { 0, 0, false } -- buff up, cooldown waits
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  M.tick()
  ok(not spellSlot(ns), "shown while its cooldown waits")
  spellApis({ 14751 }, { secretCd = true, base = { [14751] = 180 } })
  M.state.combat = true
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 14751)
  at(200, function() M.tick() end)
  ok(not spellSlot(ns), "shown before the buff was used")
  at(200, function() M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 5019) end) -- wand: no mana
  at(300, function() M.tick() end)
  ok(not spellSlot(ns), "a wand shot started the cooldown")
  at(300, function() M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2054) end) -- Heal uses it
  at(479, function() M.tick() end)
  ok(not spellSlot(ns), "shown before 180 s after the buff was used")
  at(481, function() M.tick() end)
  ok(spellSlot(ns), "not back 180 s after the buff was used")
  noSpellApis()
end)

test("Life Tap waits for its text: no icon without the health check", function()
  local ns = M.load(nil, { class = "WARLOCK" })
  local desc = {}
  spellApis({ 1454 }, { desc = desc })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.5; M.tick()
  ok(not spellSlot(ns), "Life Tap shown without knowing its mana")
  desc[1454] = "Converts 300 Health into 300 Mana for you."
  M.tick()
  ok(not spellSlot(ns), "the missing text is asked for at most once a second")
  at(101, function() M.tick() end)
  ok(spellSlot(ns), "Life Tap not shown once its text is loaded")
  noSpellApis()
end)

test("a cast of a lower rank starts the cooldown too; spells of later levels do not count", function()
  local ns = M.load(nil, { class = "SHAMAN" })
  spellApis({ 16190, 17359 }, { names = { [16190] = "Tide", [17359] = "Tide" }, base = { [16190] = 300, [17359] = 300 } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick()
  ok(spellSlot(ns), "Mana Tide not shown")
  spellApis({ 16190, 17359 }, { secretCd = true, names = { [16190] = "Tide", [17359] = "Tide" }, base = { [16190] = 300 } })
  M.state.combat = true
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 16190)
  M.tick()
  ok(not spellSlot(ns), "rank 1 cast did not start the cooldown")
  noSpellApis()
  local ns2 = M.load(nil, { class = "DRUID" })
  spellApis({ 29166 }, { future = { [29166] = true } })
  ns2.Spells.Rebuild()
  eq(ns2.Spells.AnyKnown(), false, "a spell of a later level counted as known")
  noSpellApis()
end)

test("options: spell status names the spell that comes back first", function()
  local ns = M.load(nil, { class = "MAGE" })
  local cds = spellApis({ 12051, 1259823 }, { names = { [12051] = "Evocation", [1259823] = "Eureka" } })
  cds[12051], cds[1259823] = { 90, 480 }, { 90, 120 }
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  ns.Spells.Rebuild()
  ns.ToggleOptions(true)
  local st
  for _, r in ipairs(M.upvalue(ns.RefreshOptions, "groupRows")) do
    if ns.GROUPS[r.i].spells then st = r.st.text end
  end
  ok(st and st:find("Eureka", 1, true), "status: " .. tostring(st))
  noSpellApis()
end)

test("a short wand cooldown does not hide a potion's own cooldown", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 90, 120 } -- drunk
  M.tick()
  M.state.cooldowns[3385] = { 99.5, 1.8 } -- next wand shot reported instead
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "potion shown while its own cooldown runs")
  M.state.cooldowns[3385] = nil
  at(211, function() M.tick() end)
  ok(buttons(ns)[1].outer.shown, "potion not back after its cooldown")
  local _, l = slotVisible(ns, 1)
  eq(l.sweep.drawBling, false, "sweep flashes after every shot")
end)

test("perf: little garbage per tick with percent and number text", function()
  local ns = M.load({ manaText = "both" }, { bags = { [13444] = 1, [3827] = 1, [3385] = 1 } })
  M.state.maxMana = 5000; M.state.manaPct = 0.5
  for _ = 1, 5 do M.tick() end
  collectgarbage("collect"); collectgarbage("stop")
  local before = collectgarbage("count")
  for _ = 1, 200 do M.tick() end
  local kb = (collectgarbage("count") - before) / 200
  collectgarbage("restart")
  ok(kb < 1.5, ("%.2f KB garbage per tick"):format(kb))
end)

test("1.1.2: the health tooltip names Life Tap as the game does, in every language", function()
  local ns = M.load(nil, { locale = "ptBR" })
  ok(ns.L.tipMargin:find("{lifetap}", 1, true), "ptBR tipMargin without the Life Tap name")
  _G.C_Spell = { GetSpellName = function(id) if id == 1454 then return "Tributo de Vida" end end }
  ok(ns.FillNames(ns.L.tipMargin):find("Tributo de Vida", 1, true), "the game's name not used")
  _G.C_Spell = nil
end)

test("the spell marker follows the spell the icon shows", function()
  local ns = M.load({ spellThreshold = 0.5 }, { class = "WARLOCK" })
  local cds = spellApis({ 1259823, 1454 }, { desc = { [1454] = "Converts 300 Health into 300 Mana." } })
  cds[1259823] = { 90, 120 } -- Eureka! (first in the list) on cooldown: Life Tap is shown
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  ns.Spells.Rebuild()
  M.state.manaPct = 0.9; M.tick()
  local p = bar(ns).ticks[SPELL_SLOT][1].front.points[1]
  local len = bar(ns):GetWidth()
  ok(math.abs(p[4] - len * 0.7) < 0.01, "marker not at Life Tap's 70 %: " .. tostring(p[4] / len))
  noSpellApis()
end)

test("icon shine fades out downwards, no hard half-way line", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2; M.tick()
  for _, b in ipairs(buttons(ns)) do
    for _, l in ipairs(b.layers) do
      eq(l.shine.grad, "VERTICAL")
      eq(l.shine.gradMin.a, 0)       -- bottom edge invisible
      ok(l.shine.gradMax.a <= 0.15, "top too bright")
    end
  end
end)

test("Ley Line reading waits its 2 minutes after a cast in combat, base cooldown unreadable", function()
  local ns = M.load(nil, { class = "PRIEST" })
  ns.db.cdShow = 0 -- the icon is not shown before it is ready (counting checked here)
  spellApis({ 1259705 }) -- GetSpellBaseCooldown reports 0
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick() -- read once out of combat: ready
  ok(spellSlot(ns), "ready spell hidden out of combat")
  spellApis({ 1259705 }, { secretCd = true })
  M.state.combat = true
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1259705)
  local real = GetTime
  _G.GetTime = function() return 100 + 119 end
  M.tick()
  ok(not spellSlot(ns), "shown before 120 s")
  _G.GetTime = function() return 100 + 121 end
  M.tick()
  _G.GetTime = real
  ok(spellSlot(ns), "not shown after 120 s")
  noSpellApis()
end)

test("auto bar length counts only the groups that are switched on, at least 3 icons", function()
  local ns = M.load(nil, { class = "PRIEST" })
  spellApis({ 1259823 }, { base = { [1259823] = 120 } })
  ns.Spells.Rebuild()
  local size, gap = ns.db.iconSize, ns.db.iconGap or 6
  local function len(n) return size * n + gap * (n - 1) end
  eq(ns.AutoBarLength(), len(5), "potion, rune, herb, gear and spell of a priest with Eureka")
  for k in pairs(ns.db.enabled) do ns.db.enabled[k] = false end
  ns.db.enabled.potion = true
  eq(ns.AutoBarLength(), len(3), "only potions: the minimum")
  ns.db.enabled.gem = true
  eq(ns.AutoBarLength(), len(3), "mage gems give a priest no room")
  ns.db.enabled.rune, ns.db.enabled.herb, ns.db.enabled.spell = true, true, true
  eq(ns.AutoBarLength(), len(4), "potion, rune, herb and spell")
  noSpellApis()
end)

test("a wand shot's lock shows on the spell icon too, and never hides it", function()
  local ns = M.load(nil, { class = "PRIEST", bags = POT })
  local cds = spellApis({ 1259823 }, { base = { [1259823] = 120 } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2
  -- out of combat the game reports the lock on the spell itself: not the spell's cooldown
  cds[1259823] = { 99, 1.8 }
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  M.state.cooldowns[3385] = { 99, 1.8 }
  M.tick()
  local vis, l = spellSlot(ns)
  ok(vis, "spell hidden by the wand's lock")
  eq(l.sweep.cdStart, 99, "no sweep on the spell"); eq(l.sweep.cdDur, 1.8)
  -- in combat the spell's cooldown is secret: the items tell
  spellApis({ 1259823 }, { secretCd = true, base = { [1259823] = 120 } })
  M.state.combat = true
  M.state.cooldowns[3385] = { 101, 1.8 }
  M.tick()
  vis, l = spellSlot(ns)
  ok(vis, "spell hidden in combat")
  eq(l.sweep.cdStart, 101, "sweep not following the new shot")
  M.state.cooldowns[3385] = nil
  local real = GetTime
  _G.GetTime = function() return 103 end
  M.tick()
  _G.GetTime = real
  eq(l.sweep.cdStart, nil, "spell sweep left on after the wait")
  noSpellApis()
end)

-- regen text on its own (0.8.2) --------------------------------------------------------
local function regenShown(ns) return bar(ns).regen.shown and bar(ns).regenBox.shown end

test("regen text shows without the mana bar", function()
  local ns = M.load({ showBar = false }, { bags = POT })
  regenApis(14.75, 0)
  M.tick()
  ok(not bar(ns).shown, "bar shown although switched off")
  ok(regenShown(ns), "regen text hidden with the bar")
  eq(bar(ns).regen.text, "14.8/s")
  ns.db.regenText = false; M.tick()
  ok(not bar(ns).regenBox.shown, "regen text shown while off")
  ns.db.regenText = true
  M.state.raid, M.state.group = true, true; ns.db.showRaid = false; M.tick()
  ok(not bar(ns).regenBox.shown, "regen text ignores the solo/party/raid filter")
  noRegenApis()
end)

test("regen text is hidden while dead", function()
  local ns = M.load(nil, { bags = POT })
  regenApis(14.75, 0)
  M.tick(); ok(regenShown(ns), "regen text missing")
  _G.UnitIsDeadOrGhost = function() return true end
  M.tick()
  _G.UnitIsDeadOrGhost = nil
  ok(not bar(ns).regenBox.shown, "regen text shown while dead")
  noRegenApis()
end)

test("regen above normal turns green out of combat; own Evocation also in combat", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  local base = 14.75
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "normal regen not light blue")
  base = 23.25 -- Spirit Tap
  M.state.now = (M.state.now or 100)
  local real = GetTime
  _G.GetTime = function() return 101 end
  M.tick()
  eq(bar(ns).regen.color[2], 1, "raised regen not green"); eq(bar(ns).regen.color[1], 0.45)
  base = 15.0 -- within 10 %: still normal
  _G.GetTime = function() return 102 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "small change turned green")
  -- in combat the value is secret: only an own Evocation counts, for 8 s
  base = M.secret(80)
  M.state.combat = true
  _G.GetTime = function() return 103 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "secret regen guessed as raised")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 12051)
  _G.GetTime = function() return 104 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.45, "Evocation not green")
  _G.GetTime = function() return 112 end
  M.tick()
  _G.GetTime = real
  eq(bar(ns).regen.color[1], 0.6, "still green after Evocation ended")
  noRegenApis()
end)

test("a new level or other gear learns the normal regen again", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  local base = 14.75
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  M.tick()
  base = 20
  local real = GetTime
  _G.GetTime = function() return 101 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.45, "raised regen not green")
  M.Fire("PLAYER_LEVEL_UP", 21)
  _G.GetTime = function() return 102 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "regen after a level-up counted as raised")
  base = 30
  _G.GetTime = function() return 103 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.45, "raised regen after the level-up not green")
  M.Fire("PLAYER_EQUIPMENT_CHANGED", 5, true)
  _G.GetTime = function() return 104 end
  M.tick()
  _G.GetTime = real
  eq(bar(ns).regen.color[1], 0.6, "regen after a gear change counted as raised")
  noRegenApis()
end)

test("regen lowered by Resurrection Sickness is not learned as normal (0.8.9)", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  local base, neg, sick = 3.9, -36, false   -- in game: Spirit 38 = 48 + 26 - 36; aura not seen
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  _G.UnitStat = function(_, i) return 48 + 26 + neg, 48 + 26 + neg, 26, neg end
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if sick and id == 15007 then return { spellId = 15007 } end end }
  local real = GetTime
  _G.GetTime = function() return 101 end
  M.tick()                                   -- under the debuff: nothing learned, not green
  eq(bar(ns).regen.color[1], 1, "lowered regen not red"); eq(bar(ns).regen.color[2], 0.35)
  ok(bar(ns).regenDown.shown, "no down arrow under the debuff")
  ok(not bar(ns).regenUp.shown, "up arrow under the debuff")
  base, neg, sick = 15.5, 0, false          -- debuff gone: this is normal regen
  _G.GetTime = function() return 102 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "normal regen after the debuff counted as raised")
  ok(not bar(ns).regenUp.shown, "arrow after the debuff")
  ok(not bar(ns).regenDown.shown, "down arrow after the debuff")
  base = 25                                  -- a real boost still turns green
  _G.GetTime = function() return 103 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.45, "raised regen not green")
  -- the aura alone (stats not lowered) also keeps the value out
  M.Fire("PLAYER_LEVEL_UP", 22)
  base, sick = 3.9, true
  _G.GetTime = function() return 104 end
  M.tick()
  base, sick = 15.5, false
  _G.GetTime = function() return 105 end
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "aura: normal regen counted as raised")
  -- gear with a few points less Spirit is normal: its regen is learned
  M.Fire("PLAYER_EQUIPMENT_CHANGED", 5, true)
  base, neg = 13, -3
  _G.GetTime = function() return 106 end
  M.tick()
  base, neg = 15.5, 0
  _G.GetTime = function() return 107 end
  M.tick()
  _G.GetTime = real
  eq(bar(ns).regen.color[1], 0.45, "regen with gear minus Spirit not learned as normal")
  _G.UnitStat, _G.C_UnitAuras = nil, nil
  noRegenApis()
end)

test("regen text can be dragged on its own and goes back with /fmf reset", function()
  local ns = M.load({ textFree = true }, { bags = POT })
  regenApis(14.75, 0)
  local box = bar(ns).regenBox
  M.tick()
  ok(not box.mouse, "regen text takes the mouse while locked")
  SlashCmdList.FULLMANAFOREVER("unlock")
  ok(box.mouse, "regen text cannot be dragged while unlocked")
  M.cx, M.cy = 700, 300
  box.scripts.OnDragStop(box)
  M.cx, M.cy = nil, nil
  eq(ns.db.textPoints.regen[1], 700); eq(ns.db.textPoints.regen[2], 300)
  local p = box.points[1]
  eq(p[1], "CENTER"); eq(p[3], "BOTTOMLEFT"); eq(p[4], 700); eq(p[5], 300)
  ns.db.textFree = false; ns.PositionBar()
  ok(box.points[1][2] ~= UIParent, "attached text still at its own place")
  ns.db.textFree = true
  SlashCmdList.FULLMANAFOREVER("reset")
  eq(ns.db.textPoints.regen, nil, "reset kept the regen position")
  ok(box.points[1][2] ~= UIParent, "reset did not put the text back at the bar")
  noRegenApis()
end)

test("a dragged regen text stays in place when its text size changes", function()
  local ns = M.load({ textFree = true, regenScale = 1.5 }, { bags = POT })
  regenApis(14.75, 0)
  local box = bar(ns).regenBox
  SlashCmdList.FULLMANAFOREVER("unlock")
  M.cx, M.cy = 400, 200 -- the frame's own units at 150 %
  box.scripts.OnDragStop(box)
  M.cx, M.cy = nil, nil
  eq(ns.db.textPoints.regen[1], 600); eq(ns.db.textPoints.regen[2], 300)
  -- the same screen spot at any size: offset x scale stays 600 / 300
  for _, scale in ipairs({ 1, 1.5, 2 }) do
    ns.db.regenScale = scale; ns.PositionBar()
    local p = box.points[1]
    eq(p[4] * box:GetScale(), 600, "x moved at scale " .. scale)
    eq(p[5] * box:GetScale(), 300, "y moved at scale " .. scale)
  end
  noRegenApis()
end)

test("mana numbers and the rule's seconds also show without the mana bar", function()
  local ns = M.load({ showBar = false }, { bags = POT })
  regenApis(14.75, 0)
  M.state.manaPct = 0.89; M.tick()
  ok(bar(ns).manaBox.shown, "mana numbers hidden with the bar")
  eq(bar(ns).text.text, "890 / 1000")
  ok(not bar(ns).fsrBox.shown, "seconds shown without a cast")
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  M.tick()
  ok(bar(ns).fsrBox.shown and bar(ns).fsrText.shown, "rule's seconds hidden with the bar")
  ok(not bar(ns).fsr.shown, "strip shown without the bar")
  ns.db.manaTextOn = false; M.tick()
  ok(not bar(ns).manaBox.shown, "mana numbers shown although switched off")
  noRegenApis()
end)

test("each text can be dragged on its own; the others stay with the bar", function()
  local ns = M.load({ textFree = true, vertical = true, fsrScale = 2 }, { bags = POT })
  regenApis(14.75, 0)
  local b = bar(ns)
  SlashCmdList.FULLMANAFOREVER("unlock")
  ok(b.manaBox.mouse and b.fsrBox.mouse and b.regenBox.mouse, "a text cannot be dragged")
  -- the mana numbers leave: the regen moves up under the bar instead of following them
  M.cx, M.cy = 100, 50
  b.manaBox.scripts.OnDragStop(b.manaBox)
  eq(ns.db.textPoints.mana[1], 100)
  eq(b.manaBox.points[1][1], "CENTER"); eq(b.manaBox.points[1][2], UIParent)
  eq(b.regenBox.points[1][2], b, "regen follows the dragged mana numbers")
  -- the seconds at 200 %: saved in screen units
  M.cx, M.cy = 30, 40
  b.fsrBox.scripts.OnDragStop(b.fsrBox)
  M.cx, M.cy = nil, nil
  eq(ns.db.textPoints.fsr[1], 60); eq(ns.db.textPoints.fsr[2], 80)
  eq(b.fsrBox.points[1][4], 30); eq(b.fsrBox.points[1][5], 40)
  SlashCmdList.FULLMANAFOREVER("reset")
  eq(next(ns.db.textPoints), nil, "reset kept a text position")
  ok(b.manaBox.points[1][2] == b and b.fsrBox.points[1][2] == b, "texts not back at the bar")
  SlashCmdList.FULLMANAFOREVER("lock")
  ok(not (b.manaBox.mouse or b.fsrBox.mouse or b.regenBox.mouse), "a text takes the mouse while locked")
  noRegenApis()
end)

test("row above the icons: the frame label leaves dragged mana numbers alone", function()
  local ns = M.load({ textFree = true, barPosition = "above" }, { bags = POT })
  local label = M.upvalue(ns.ApplyLock, "anchor").label
  eq(label.points[1][2], bar(ns).text)
  ns.db.textPoints.mana = { 300, 300 }; ns.PositionBar()
  eq(label.points[1][2], bar(ns), "label follows the dragged mana numbers")
end)


-- 0.8.3 ------------------------------------------------------------------------------
test("/fmf hold keeps the potion switch, shows the potion grey with HOLD, ends after the next fight", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2; M.tick()
  local b = buttons(ns)[1]
  ok(slotVisible(ns, 1), "potion not lit")
  SlashCmdList.FULLMANAFOREVER("hold")
  eq(ns.db.enabled.potion, true, "hold switched the potion group off")
  M.tick()
  ok(slotVisible(ns, 1), "held potion hidden instead of grey")
  ok(b.layers[1].icon.desaturated, "held potion not grey")
  local ht = b.layers[1].holdText
  ok(ht.shown, "no HOLD text"); eq(ht.text, ns.L.holdLabel)
  -- the word lives inside the layer, so the mana band (layer alpha) hides it with the icon
  ok(ht.parent.parent == b.layers[1], "HOLD text outside the potion layer")
  -- a long word (RESERVA) on a small icon shrinks to fit
  ht.textScale = nil; b.layers[1].holdFitW = nil; ht:SetText("RESERVA"); b.outer:SetSize(30, 30)
  M.tick()
  ok(ht.textScale and ht.textScale < 1 and 42 * ht.textScale <= 27.01, "word does not fit: " .. tostring(ht.textScale))
  ok(not b.layers[1].glow.shown, "held potion still glows")
  -- the unlocked frame shows the potion as it looks when lit, without HOLD
  ns.db.locked = false; M.tick()
  ok(not ht.shown and not b.layers[1].icon.desaturated, "HOLD on the unlocked frame")
  ns.db.locked = true; M.tick()
  ok(ht.shown, "HOLD not back after locking")
  -- out of combat nothing ends it; the end of a fight does
  M.Fire("PLAYER_REGEN_ENABLED"); eq(ns.IsHeld(), true, "hold ended without a fight")
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  eq(ns.IsHeld(), false, "hold still on after the fight")
  M.tick()
  ok(not b.layers[1].icon.desaturated, "potion stays grey"); ok(not ht.shown, "HOLD text stays")
  ok(b.layers[1].glow.shown, "glow not back")
  -- a second /fmf hold ends it early
  SlashCmdList.FULLMANAFOREVER("hold"); eq(ns.IsHeld(), true)
  SlashCmdList.FULLMANAFOREVER("hold"); eq(ns.IsHeld(), false)
end)

test("hold started during a fight ends when that fight ends", function()
  local ns = M.load(nil, { bags = POT })
  M.state.combat = true
  SlashCmdList.FULLMANAFOREVER("hold")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  eq(ns.IsHeld(), false)
end)

test("login: a short tip only the first time, the version line only when it changes", function()
  local function logins(db)
    local ns = M.load(db)
    return ns, table.concat(M.printed, "\n")
  end
  local ns, out = logins(nil)
  eq(out, "", "a line at the first login (the introduction comes later)")
  eq(ns.acct.seenVersion, ns.VERSION)
  ns, out = logins({ seenVersion = ns.VERSION })
  ok(not out:find(ns.VERSION, 1, true) and not out:find("unlock", 1, true), "login message on every login: " .. out)
  ns, out = logins({ seenVersion = "0.0.1" })
  ok(out:find(ns.VERSION, 1, true), "no line after an update: " .. out)
  ns, out = logins({ dbVersion = 8 })
  ok(out:find(ns.VERSION, 1, true) and not out:find(ns.L.firstRun, 1, true), "update from 0.8.2 shows the first-run tip: " .. out)
end)


test("0.8.4: whole seconds; a placeholder does not glow; optional sound when the potion is ready again", function()
  local ns = M.load(nil, { bags = { [3385] = 2 } })
  -- seconds: 4.2 left shows 5, 0.4 left shows 1
  regenApis(14.75, 0)
  local real = GetTime
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  _G.GetTime = function() return real() + 0.8 end; M.tick()
  eq(bar(ns).fsrText.text, "5")
  _G.GetTime = function() return real() + 4.6 end; M.tick()
  eq(bar(ns).fsrText.text, "1")
  ns.db.fsrWhole = false; M.tick()
  eq(bar(ns).fsrText.text, "0.4", "tenths when whole seconds are off")
  ns.db.fsrWhole = true
  _G.GetTime = real
  -- unlocked frame: a group with nothing in the bags shows a grey placeholder without glow
  ns.db.locked = false; M.tick()
  local b = buttons(ns)
  ok(b[1].layers[1].glow.shown, "potion in the bags does not glow in the preview")
  ok(not b[2].layers[1].glow.shown, "placeholder rune glows")
  ns.db.locked = true; M.tick()
  -- sound: off by default; on, it plays once when the potion cooldown is over
  local t0 = real()
  local function at(sec) _G.GetTime = function() return t0 + sec end; M.tick() end
  M.state.cooldowns[3385] = { t0, 120 }
  at(1); at(121)
  eq(#M.sounds, 0, "sound although switched off")
  ns.db.potionSound = true
  M.state.cooldowns[3385] = { t0 + 200, 120 }
  at(201); eq(#M.sounds, 0, "sound while on cooldown")
  at(321); eq(#M.sounds, 1, "no sound when the potion is ready again")
  ok(tostring(M.sounds[1]):find("Sounds\\drop%-and%-bell%.ogg"), "not the addon's own sound: " .. tostring(M.sounds[1]))
  at(322); eq(#M.sounds, 1, "sound repeats")
  -- a wand shot's short lock is no potion cooldown
  M.state.cooldowns[3385] = { t0 + 400, 1.8 }
  at(400.5); at(403)
  eq(#M.sounds, 1, "sound after a wand shot")
  -- another of the three sounds
  ns.db.potionSoundKind = "crystal"
  ns.PlayPotionSound()
  ok(tostring(M.sounds[#M.sounds]):find("crystal%-rise%.ogg"), "picked sound not played")
  _G.GetTime = real
end)


test("regen above normal also shows an up arrow (not colour alone)", function()
  local ns = M.load(nil)
  regenApis(15.5, 0); M.tick()
  ok(not bar(ns).regenUp.shown, "arrow at normal regen")
  regenApis(36.3, 20.8)
  _G.GetTime = (function(r) return function() return r() + 1 end end)(GetTime); M.tick()
  ok(bar(ns).regenUp.shown, "no arrow above normal")
end)

-- 0.8.6: fixes from the code review

test("Inner Focus still waits for the next spell after the spell book changes", function()
  local ns = M.load(nil, { class = "PRIEST" })
  local cds = spellApis({ 14751 }, { base = { [14751] = 180 } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick()
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 14751)
  cds[14751] = { 0, 0, false } -- buff up, cooldown waits
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  M.tick()
  M.Fire("SPELLS_CHANGED") -- a new rank or talent out of combat
  spellApis({ 14751 }, { secretCd = true, base = { [14751] = 180 } })
  M.state.combat = true
  at(200, function() M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2050) end) -- the next spell
  at(390, function() M.tick() end)
  ok(spellSlot(ns), "Inner Focus not back 180 s after the buff was used")
  M.state.combat = false
  noSpellApis()
end)

test("auto bar length follows the spell book (first mana spell learned)", function()
  local ns = M.load({ vertical = true, iconSize = 48, iconGap = 6 }, { class = "MAGE" })
  spellApis({})
  ns.Spells.Rebuild()
  M.tick()
  local bar = M.upvalue(ns.PositionBar, "bar")
  local h1 = bar.h
  spellApis({ 12051 })
  M.Fire("SPELLS_CHANGED")
  eq(bar.h, h1 + 48 + 6, "bar length after learning Evocation")
  noSpellApis()
end)

test("own spells: cooldowns are read once per tick, a missing Life Tap text once a second", function()
  local ns = M.load(nil, { class = "MAGE" })
  spellApis({ 12051 })
  local reads, real = 0, C_Spell.GetSpellCooldown
  C_Spell.GetSpellCooldown = function(id) reads = reads + 1; return real(id) end
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2
  M.tick(); reads = 0
  ns.ToggleOptions(true) -- the settings ask for the spells too
  at(101, function() M.tick() end)
  eq(reads, 1, "cooldown read again in the same tick")
  noSpellApis()
end)

test("battleground check once per tick", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.tick(); M.calls = {}
  M.tick()
  ok((M.calls.IsInInstance or 0) <= 1, "IsInInstance per tick: " .. tostring(M.calls.IsInInstance))
end)

test("a damaged saved position or text place does not break the login", function()
  local saved = { point = { "CENTER", "UIParent" }, textFree = true, textPoints = { mana = "x", fsr = { 1 } } }
  local ns = M.load(saved)
  local p = ns.db.point
  ok(type(p[4]) == "number" and type(p[5]) == "number", "position not repaired")
  local a = _G.FullManaForeverAnchor.points[1]
  ok(a and type(a[4]) == "number", "frame without a valid point")
  ok(ns.Layout and true, "login stopped")
end)

test("an empty mana band (lower edge = upper edge) is never shown", function()
  local ns = M.load(nil)
  -- the local function, reached through the upvalues of the addon's functions
  local seenFn, Band = {}, nil
  local function find(f)
    if Band or seenFn[f] then return end
    seenFn[f] = true
    local i = 1
    while true do
      local n, v = debug.getupvalue(f, i)
      if not n then return end
      if n == "BandCurve" then Band = v return end
      if type(v) == "function" then find(v) end
      i = i + 1
    end
  end
  for _, f in pairs(ns) do if type(f) == "function" then find(f) end end
  for _, fr in ipairs(M.all) do
    for _, sc in pairs(fr.scripts or {}) do if type(sc) == "function" then find(sc) end end
  end
  ok(Band, "BandCurve not found")
  local c = Band(0.5, 0.5)
  local xs = {}
  for _, pt in ipairs(M.upvalue(c.AddPoint, "pts")) do
    ok(not xs[pt[1]], "two curve points at " .. pt[1]); xs[pt[1]] = true
  end
  for _, x in ipairs({ 0, 0.3, 0.5, 0.50005, 0.7, 1 }) do
    eq(c:Evaluate(x).a, 0, "shown at " .. x)
  end
end)

test("HOLD follows a language change", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2; M.tick()
  SlashCmdList.FULLMANAFOREVER("hold")
  M.tick()
  local ht = buttons(ns)[1].layers[1].holdText
  eq(ht.text, "HOLD")
  ns.acct.language = "deDE"; ns.SetLanguage("deDE")
  M.tick()
  eq(ht.text, "PAUSE", "HOLD still in the old language")
end)

-- 0.8.7: spells in the item list, one icon per ready spell, a threshold per spell

local function spellIcon(ns, k) -- k-th spell icon (1 = the group's own button)
  local b = buttons(ns)
  local i = k == 1 and SPELL_SLOT or #ns.GROUPS + k - 1
  return slotVisible(ns, i), b[i]
end

test("every ready spell past its threshold gets its own icon; the auto bar has room for each", function()
  local ns = M.load(nil, { class = "MAGE" })
  spellApis({ 12051, 1259823 })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.6; M.tick()
  local v1, b1 = spellIcon(ns, 1)
  ok(v1, "Eureka! (90 %) not lit at 60 %")
  ok(not spellIcon(ns, 2), "Evocation (35 %) lit at 60 %")
  M.state.manaPct = 0.3; M.tick()
  ok(spellIcon(ns, 1) and spellIcon(ns, 2), "not both lit at 30 %")
  local _, b2 = spellIcon(ns, 2)
  -- highest threshold first: lit icons come first, an unlit one never leaves a gap before them
  eq(b1.layers[1].icon.texture, "tex1259823"); eq(b2.layers[1].icon.texture, "tex12051")
  ok(b2.outer.points[1][4] > b1.outer.points[1][4], "second spell icon not next to the first")
  -- the auto bar has room for every spell icon (a column must not run past the bar)
  local before = ns.AutoBarLength()
  ns.Spells.SetEnabled(ns.SPELLS[1], false) -- Evocation off
  M.tick()
  ok(not spellIcon(ns, 2), "switched-off spell still has an icon")
  eq(ns.AutoBarLength(), before - ns.db.iconSize - (ns.db.iconGap or 6), "bar keeps room for a switched-off spell")
  noSpellApis()
end)

test("each spell has its own threshold; a switched-off group hides every spell icon", function()
  local ns = M.load(nil, { class = "MAGE" })
  spellApis({ 12051, 1259823 })
  ns.Spells.Rebuild()
  ns.Spells.SetThreshold(ns.SPELLS[1], 0.7) -- Evocation
  M.state.manaPct = 0.6; M.tick()
  ok(spellIcon(ns, 1) and spellIcon(ns, 2), "own threshold ignored")
  ns.db.enabled.spell = false; M.tick()
  ok(not buttons(ns)[SPELL_SLOT].outer.shown and not buttons(ns)[#ns.GROUPS + 1].outer.shown,
    "spell icons left with the group off")
  noSpellApis()
end)

test("old common spell threshold: a changed one is kept for every spell, 50 % gives the defaults", function()
  local saved = { dbVersion = 9, profiles = { Shared = { spellThreshold = 0.3 }, ["Kesa-Forever"] = { spellThreshold = 0.5 } },
    chars = {} }
  local ns = M.load(saved)
  local sh, own = saved.profiles.Shared, saved.profiles["Kesa-Forever"]
  eq(sh.spellThreshold, nil); eq(own.spellThreshold, nil)
  eq(sh.spellThr.evocation, 0.3); eq(sh.spellThr.eureka, 0.3)
  eq(sh.spellThr.lifetap, nil, "Life Tap got a threshold")
  eq(next(own.spellThr or {}), nil, "untouched 50 % copied")
  eq(saved.dbVersion, 10)
end)

test("item list: spells of the class with their state, threshold -/+ and on/off", function()
  local ns = M.load(nil, { class = "MAGE", level = 10 })
  spellApis({ 1259823 }, { learned = { [12051] = 20 }, names = { [12051] = "Evocation", [1259823] = "Eureka!" } })
  ns.Spells.Rebuild()
  ns.ToggleLibrary(true)
  local rows = M.upvalue(M.upvalue(ns.ToggleLibrary, "RefreshRows"), "rows")
  local evo, eur, n = nil, nil, 0
  for _, r in ipairs(rows) do
    if r.sp and r.frame.shown then
      n = n + 1
      if r.sp.key == "evocation" then evo = r end
      if r.sp.key == "eureka" then eur = r end
    end
  end
  eq(n, 2, "spells listed (Evocation, Eureka!; no other class or race)")
  ok(evo.owned.text:find(ns.L.libLevel:format(20), 1, true), "level reason: " .. evo.owned.text)
  ok(eur.owned.text:find(ns.L.libKnown, 1, true), "known: " .. eur.owned.text)
  eq(eur.amount.text, ns.L.libSpellThr:format(90))
  -- the threshold's tooltip area ends before - / +, which sit above it (whole button clickable)
  local tipPts = eur.amountTip.points
  eq(tipPts[#tipPts][2], eur.minus, "tooltip area of the threshold reaches over the - button")
  eq(evo.amountTip.points[#evo.amountTip.points][2], evo.minus, "same for a spell not learned yet")
  ok(eur.minus.level and eur.minus.level > 1, "- not raised above the tooltip area")
  eur.minus.scripts.OnClick(eur.minus)
  eq(eur.amount.text, ns.L.libSpellThr:format(85), "- did not lower the threshold")
  ok(math.abs(ns.db.spellThr.eureka - 0.85) < 1e-9, "stored threshold")
  for _ = 1, 3 do eur.plus.scripts.OnClick(eur.plus) end
  ok(not eur.plus:IsEnabled(), "+ not greyed out at 95 %")
  eur.cb:SetChecked(false); eur.cb.scripts.OnClick(eur.cb)
  eq(ns.db.spellOff.eureka, true, "spell not switched off")
  ok(not ns.Spells.AnyActive(), "switched-off spell still active")
  noSpellApis()
end)

test("item list: why a spell is missing (level, talent, trainer); Life Tap: when it fits, or a threshold", function()
  local ns = M.load(nil, { class = "PRIEST", level = 30 })
  spellApis({}, { learned = {} })
  ns.Spells.Rebuild()
  eq(select(1, ns.Spells.Status(ns.SPELLS[5])), "talent", "Inner Focus is a talent")
  ns = M.load(nil, { class = "MAGE", level = 30 })
  spellApis({}, { learned = { [12051] = 20 } })
  ns.Spells.Rebuild()
  eq(ns.Spells.Status(ns.SPELLS[1]), "trainer", "level reached, not learned")
  ns = M.load(nil, { class = "WARLOCK" })
  spellApis({ 1454 }, { desc = { [1454] = "Converts 300 Health into 300 Mana." } })
  ns.Spells.Rebuild()
  ns.ToggleLibrary(true)
  local rows = M.upvalue(M.upvalue(ns.ToggleLibrary, "RefreshRows"), "rows")
  local tap
  for _, r in ipairs(rows) do if r.sp and r.sp.key == "lifetap" and r.frame.shown then tap = r end end
  ok(tap, "Life Tap not listed")
  eq(tap.amount.text, ns.L.libSpellFit)
  ok(tap.minus.shown and tap.plus.shown, "Life Tap has no -/+")
  ok(not tap.plus.enabled, "+ above \"when it fits\"")
  tap.minus.scripts.OnClick()
  ok(math.abs(ns.db.spellThr.lifetap - 0.95) < 1e-9, "not 95 %")
  eq(tap.amount.text, ns.L.libSpellThr:format(95))
  tap.plus.scripts.OnClick()
  eq(tap.amount.text, ns.L.libSpellFit, "back to when it fits")
  noSpellApis()
end)

test("a spell on cooldown has no mark on the bar; every ready spell has its own", function()
  local ns = M.load(nil, { class = "MAGE" })
  local cds = spellApis({ 12051, 1259823 })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.95; M.tick()
  local ticks = bar(ns).ticks[SPELL_SLOT]
  ok(ticks[1].front.shown and ticks[2].front.shown, "not one mark per ready spell")
  cds[12051], cds[1259823] = { 90, 480 }, { 95, 120 } -- both on cooldown
  M.Fire("SPELL_UPDATE_COOLDOWN") -- the game tells of every cooldown change
  at(100, function() M.tick() end)
  ok(not ticks[1].front.shown and not ticks[2].front.shown, "mark shown while every spell is on cooldown")
  noSpellApis()
end)

test("a bar set shorter than the icon column: the texts go beside the bar, away from the icons", function()
  local ns = M.load({ vertical = true, iconSize = 48, iconGap = 6, barLength = 100 }, { class = "MAGE" })
  spellApis({ 12051, 1259823 })
  ns.Spells.Rebuild()
  M.tick()
  local b = bar(ns)
  local p = b.manaBox.points[1]
  eq(p[1], "BOTTOMRIGHT", "bar left of the icons: texts not left of the bar")
  eq(p[3], "BOTTOMLEFT")
  ok(p[4] < 0, "texts not outside the bar")
  ns.db.barSide = "right"; ns.Layout(true)
  p = b.manaBox.points[1]
  eq(p[1], "BOTTOMLEFT", "bar right of the icons: texts not right of the bar"); eq(p[3], "BOTTOMRIGHT")
  ns.db.barLength = 0; ns.Layout(true) -- auto: the bar has room for every icon, texts under it
  p = b.manaBox.points[1]
  eq(p[1], "TOP"); eq(p[3], "BOTTOM"); eq(p[5], -4)
  noSpellApis()
end)

-- 0.8.8: icons show before their cooldown ends (db.cdShow seconds), grey, counting down

test("a potion shows db.cdShow seconds before its cooldown ends: grey, no glow, the game's countdown", function()
  local ns = M.load({ cdShow = 10 }, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 0, 120 } -- ends at 120; GetTime is 100: 20 s left
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "shown 20 s before (setting 10 s)")
  M.state.time = 112 -- 8 s left
  M.tick()
  local vis, l = slotVisible(ns, 1)
  ok(vis, "not shown 8 s before its cooldown ends")
  ok(l.icon.desaturated, "cooling potion not grey")
  ok(not l.glow.shown, "cooling potion glows")
  eq(l.sweep.cdStart, 0); eq(l.sweep.cdDur, 120)
  eq(l.sweep.hideNumbers, false, "no countdown numbers")
  M.state.time = 121 -- ready
  M.tick()
  vis, l = slotVisible(ns, 1)
  ok(vis and not l.icon.desaturated and l.glow.shown, "ready potion not lit")
  M.state.time = nil
end)

test("cdShow 0: nothing shows before it is ready; a wand lock still has no numbers", function()
  local ns = M.load({ cdShow = 0 }, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 99, 2 } -- a wand shot's short lock
  M.tick()
  local vis, l = slotVisible(ns, 1)
  ok(vis, "potion hidden by a wand lock")
  eq(l.sweep.hideNumbers, true, "numbers on a wand lock")
  M.state.cooldowns[3385] = { 0, 101 } -- 1 s left of its own cooldown
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "shown before ready with the setting off")
end)

test("a spell shows before its cooldown ends, counted from the cast in combat, grey with numbers", function()
  local ns = M.load({ cdShow = 10 }, { class = "MAGE" })
  spellApis({ 12051 }, { base = { [12051] = 480 } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.2; M.tick()
  ok(spellSlot(ns), "ready Evocation hidden")
  spellApis({ 12051 }, { secretCd = true, base = { [12051] = 480 } })
  M.state.combat = true
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 12051)
  at(560, function() M.tick() end) -- 20 s left
  ok(not buttons(ns)[SPELL_SLOT].outer.shown, "shown 20 s before")
  at(575, function() M.tick() end) -- 5 s left
  local vis, l = spellSlot(ns)
  ok(vis, "not shown 5 s before")
  ok(l.icon.desaturated and not l.glow.shown, "cooling spell not grey or still glowing")
  eq(l.sweep.cdDur, 480); eq(l.sweep.hideNumbers, false)
  M.state.combat = false
  noSpellApis()
end)

test("settings: 'Show before ready' on the Consumables tab, value on its label's line, 0 to 120 s in steps of 5 (the potion cooldown, 0.9.3)", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local st
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.label.text == ns.L.optCdShow .. ":" then st = w end
  end
  ok(st, "setting not found")
  eq(st.label.parent, FullManaForeverOptions.pages[1], "not on the Consumables tab")
  ok(st.field.points[1][5] == 0 and st.minus.points[1][5] == 0 and st.plus.points[1][5] == 0, "value and -/+ not on the label's line")
  eq(st.value.text, ns.L.cdShowSec:format(5), "default not 5 s")
  st.minus.scripts.OnClick(st.minus)
  eq(ns.db.cdShow, 0); eq(st.value.text, ns.L.cdShowOff)
  for _ = 1, 40 do st.plus.scripts.OnClick(st.plus) end
  eq(ns.db.cdShow, 120, "not capped at 120 s")
end)

test("1.1.0: 'Show icons before ready' ends before its value's left arrow in every language", function()
  for _, loc in ipairs({ "enUS", "deDE", "ruRU", "esES", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local ns = M.load(nil, { locale = loc })
    ns.ToggleOptions(true)
    local found
    for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
      if w.minus and w.label and w.label.text == ns.L.optCdShow .. ns.L.colon then
        found = true
        -- label from x = 20, arrow at x = label + minus offset; 6 px a letter (the game: about 5.3)
        ok(w.label:GetStringWidth() + 8 <= w.minus.points[1][4], loc .. ": label runs into the arrow")
      end
    end
    ok(found, loc .. ": setting not found")
  end
end)

-- data checked in game on 14 Oct 2026 ------------------------------------------------------
local function groupIndex(ns, key)
  for i, g in ipairs(ns.GROUPS) do if g.key == key then return i end end
end
local function listed(ns, key, id)
  for _, it in ipairs(ns.FullList(groupIndex(ns, key))) do if it.id == id then return it end end
end

test("battleground draughts share the potion cooldown: they are in the potion group", function()
  local ns = M.load(nil, { bags = POT })
  for _, id in ipairs({ 17351, 17352 }) do
    local it = listed(ns, "potion", id)
    ok(it and it.pvp, "draught " .. id .. " not a battleground potion")
    ok(not listed(ns, "herb", id), "draught " .. id .. " still with its own cooldown")
  end
end)

test("the three orbs are for mages only (their tooltip says Classes: Mage)", function()
  local ns = M.load(nil, { bags = POT, class = "PRIEST" })
  for _, id in ipairs({ 7507, 7508, 7515 }) do ok(not listed(ns, "gear", id), "orb " .. id .. " for a priest") end
  ns = M.load(nil, { bags = POT, class = "MAGE" })
  for _, id in ipairs({ 7507, 7508, 7515 }) do ok(listed(ns, "gear", id), "orb " .. id .. " missing for a mage") end
end)

test("Power Recycler: 20 % mana for 20 % health, needs the health to spare", function()
  local ns = M.load({ runeMargin = 0.1 }, { bags = { [275688] = 1 } })
  local herb = groupIndex(ns, "herb")
  M.state.manaPct = 0.7; M.state.healthPct = 1; M.tick()
  ok(slotVisible(ns, herb), "not lit with 30 % mana missing and full health")
  M.state.healthPct = 0.25; M.tick()
  ok(not slotVisible(ns, herb), "lit although 20 % health would leave too little")
  M.state.manaPct = 0.85; M.state.healthPct = 1; M.tick()
  ok(not slotVisible(ns, herb), "lit with only 15 % mana missing")
end)

test("1.0.6: a rune needs health for its hit plus the setting, and for a critical hit plus 5 %", function()
  local ns = M.load(nil, { bags = { [12662] = 1 } })
  M.state.maxMana, M.state.manaPct = 5000, 0.05
  local function at(maxHP, hp) M.state.maxHP, M.state.healthPct = maxHP, hp; M.tick(); return slotVisible(ns, 2) end
  -- 8000 HP: the normal hit decides, 1250 / 8000 + 30 % = 45.6 %
  ok(at(8000, 0.46), "8000 HP: hidden at 46 %")
  ok(not at(8000, 0.45), "8000 HP: lit at 45 %")
  -- 3000 HP: the critical hit decides, 2500 / 3000 + 5 % = 88.3 %
  ok(at(3000, 0.89), "3000 HP: hidden at 89 %")
  ok(not at(3000, 0.88), "3000 HP: lit at 88 %, a critical hit could kill")
  -- 2500 HP: a critical hit always could kill
  ok(not at(2500, 1), "2500 HP: lit at full health")
  local _, _, _, _, _, hpThr = ns.GetStatus(2)
  ok(hpThr >= 1, "2500 HP: status does not say never")
  -- the setting still counts: at 60 % the normal hit decides at 8000 HP (75.6 %)
  ns.db.runeMargin = 0.6
  ok(not at(8000, 0.75), "8000 HP, 60 %: lit at 75 %")
  ok(at(8000, 0.76), "8000 HP, 60 %: hidden at 76 %")
end)

test("1.0.6: Life Tap keeps the old health check, without a critical hit", function()
  local ns = M.load(nil)
  eq(ns.HpThreshold({ hpCost = 1000 }, 4000), 0.25 + ns.db.runeMargin)
end)

test("1.0.6: Power Recycler keeps its health check when max health is unreadable", function()
  local ns = M.load({ runeMargin = 0.1 }, { bags = { [275688] = 1 } })
  local herb = groupIndex(ns, "herb")
  M.state.maxHP = M.secret(4000)
  M.state.manaPct = 0.7; M.state.healthPct = 1; M.tick()
  ok(slotVisible(ns, herb), "hidden with full health")
  M.state.healthPct = 0.25; M.tick()
  ok(not slotVisible(ns, herb), "lit without a health check")
end)

test("1.0.6: an Almanac rune gets a critical hit of twice its cost", function()
  local items = {
    [900020] = { kind = "rune", when = "use", target = "self", cd = 120, min = 500, max = 800, hpCost = 600 },
  }
  _G.AlmanacForever = { GetManaItems = function() return items, "2026-12-13", 2 end }
  local ns = M.load(nil)
  local it = listed(ns, "rune", 900020)
  _G.AlmanacForever = nil
  ok(it, "Almanac rune missing"); eq(it.hpCost, 600); eq(it.hpCrit, 1200)
end)

test("potions found by the game's shared cooldown are in the potion group", function()
  local ns = M.load(nil, { bags = POT })
  for _, id in ipairs({ 9144, 287969, 287968 }) do
    ok(listed(ns, "potion", id), "item " .. id .. " not in the potion group")
  end
  ok(listed(ns, "potion", 9144).defaultOff, "Wildvine Potion (may give nothing) suggested by default")
end)

test("class items: Scroll of Minor Evocation for mages, Veildust Medicine Bag for druids", function()
  local ns = M.load(nil, { bags = POT, class = "PRIEST" })
  ok(not listed(ns, "herb", 213564) and not listed(ns, "gear", 15866), "class items for a priest")
  ok(listed(ns, "gear", 20525), "Earthen Sigil missing")
  ns = M.load(nil, { bags = POT, class = "DRUID" })
  ok(listed(ns, "gear", 15866), "Veildust Medicine Bag missing for a druid")
end)

test("1.1.1: the TOC names the live client first and the 1.60.2 test server", function()
  local toc = io.open("FullManaForever.toc"):read("*a")
  eq(toc:match("^## Interface: ([^\r\n]*)"), "16001, 16002", "interface line")
  -- the name in the addon list is blue like the FMF chat prefix
  eq(toc:match("\n## Title: ([^\r\n]*)"), "|cff4fa3ffFull Mana Forever|r", "title colour")
end)

test("the TOC icon is the addon's own icon.tga (64x64, 32 bit) and is packaged", function()
  local toc = io.open("FullManaForever.toc"):read("*a")
  ok(toc:find("## IconTexture: Interface\\AddOns\\FullManaForever\\icon", 1, true), "IconTexture not the own icon")
  local f = io.open("icon.tga", "rb")
  ok(f, "icon.tga missing")
  local h = f:read(18); f:close()
  eq(h:byte(3), 2, "not an uncompressed true-colour TGA")
  eq(h:byte(13) + h:byte(14) * 256, 64, "width"); eq(h:byte(15) + h:byte(16) * 256, 64, "height")
  eq(h:byte(17), 32, "bits per pixel")
  local meta = io.open(".pkgmeta"):read("*a")
  ok(not meta:find("icon"), ".pkgmeta leaves the icon out")
end)

-- 0.8.11: icons stand in the order they light up, so a column never has a gap

local function litOrder(ns) -- shown icons sorted by their place in the row: { {b, lit}, ... }
  local r = {}
  for i, b in ipairs(buttons(ns)) do
    if b.outer.shown then r[#r + 1] = { b = b, lit = slotVisible(ns, i), x = b.outer.points[1][4] } end
  end
  table.sort(r, function(a, c) return a.x < c.x end)
  return r
end

test("icons stand in the order they light up: lit icons never leave a gap, at any mana", function()
  local ns = M.load(nil, { class = "MAGE", bags = { [3385] = 2, [12662] = 1 } })
  M.state.maxMana, M.state.maxHP = 2000, 4000
  spellApis({ 12051, 1259823 })
  ns.Spells.Rebuild()
  ns.Spells.SetThreshold(ns.SPELLS[1], 0.1) -- Evocation below the rune (25 %)
  M.state.manaPct = 0.05; M.tick()
  local r = litOrder(ns)
  local tex = {}
  for k, e in ipairs(r) do tex[k] = e.b.layers[1].icon.texture end
  eq(table.concat(tex, " "), "tex1259823 icon3385 icon12662 tex12051",
    "Eureka! 90 %, potion 82 %, rune 25 %, Evocation 10 %")
  for pct = 100, 0, -1 do
    M.state.manaPct = pct / 100; M.tick()
    local seenUnlit = false
    for _, e in ipairs(litOrder(ns)) do
      if not e.lit then seenUnlit = true end
      ok(not (e.lit and seenUnlit), "gap at " .. pct .. " %")
    end
  end
  -- a changed spell threshold moves its icon at once
  ns.Spells.SetThreshold(ns.SPELLS[1], 0.95); M.tick()
  eq(litOrder(ns)[1].b.layers[1].icon.texture, "tex12051", "Evocation at 95 % not first")
  noSpellApis()
end)

test("a smaller potion turns into the bigger one in the same place", function()
  local ns = M.load(nil, { bags = { [3385] = 2, [13443] = 2 } })
  M.state.maxMana = 4000
  M.state.manaPct = 0.85; M.tick()
  local r = litOrder(ns)
  eq(r[1].b.layers[1].icon.texture ~= nil, true)
  local x1, b1 = r[1].x, r[1].b
  M.state.manaPct = 0.2; M.tick()
  ok(slotVisible(ns, 1), "potion slot not lit")
  eq(b1.outer.points[1][4], x1, "the potion slot moved")
end)

test("Read Leyline keeps the regen green for 30 s after the cast (game text, 17 Oct)", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  _G.GetPowerRegen = function() return M.secret(15.5), M.secret(0) end -- in combat: secret
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local real = GetTime
  _G.GetTime = function() return 100 end
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1259705)
  _G.GetTime = function() return 129 end
  local _, _, boosted = ns.RegenText()
  ok(boosted, "not green 29 s after the cast")
  _G.GetTime = function() return 131 end
  _, _, boosted = ns.RegenText()
  ok(not boosted, "still green 31 s after the cast")
  _G.GetTime = real
  noRegenApis()
end)

test("0.9.12: Blessing of Wisdom adds its mana to the regen, the time to full and the green", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1999, 942 / 1999, 100
  _G.GetPowerRegen = function() return 17.5, 0 end -- the game leaves the blessing out
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local aura
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if aura and id == aura.spellId then return aura end end }
  local b = bar(ns)
  M.tick()
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "regen without the blessing")
  -- rank 2: 18 mana every 5 s = 3.6 per second, out of combat in the number and the timer
  aura = { spellId = 19850, expirationTime = 3700 }
  M.Fire("UNIT_AURA", "player")
  local text, _, boosted = ns.RegenText()
  eq(text, "21.1" .. ns.L.regenUnit, "blessing not added")
  ok(boosted, "+20 % not green")
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(1057 / 21.1), "time to full without the blessing")
  -- within the rule it keeps running
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1)
  _G.C_Spell = { GetSpellPowerCost = function() return { { type = 0, cost = 50 } } end }
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2)
  eq((ns.RegenText()), "3.6" .. ns.L.regenUnit, "blessing lost within the rule")
  M.state.time = 200
  -- in combat: the regen is secret, the aura answer too; the kept amount shows as "+3.6"
  _G.GetPowerRegen = function() return M.secret(17.5), M.secret(0) end
  -- and the game says "no such buff" for a buff that is there: not believed in a fight
  M.state.combat = true
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function() return nil end }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "17.5|cffffffff+3.6|r" .. ns.L.regenUnit, "blessing not shown in combat")
  M.state.combat = false
  -- it runs out: nothing added any more
  M.state.time = 3701
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "blessing counted after it ran out")
  -- the buff is gone out of combat
  _G.GetPowerRegen = function() return 17.5, 0 end
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function() return nil end }
  M.state.time = 300; M.Fire("PLAYER_REGEN_ENABLED")
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "blessing counted after it was gone")
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.12: Mana Spring Totem adds its mana out of combat, not in a fight", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1999, 942 / 1999, 100
  _G.GetPowerRegen = function() return 16.93, 6.12 end -- the game leaves the totem out (16 Nov)
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local auras = {}
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end }
  M.tick()
  -- rank 1 near the totem: 4 mana every 2 s, no end time
  auras[5677] = { spellId = 5677, expirationTime = 0 }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "18.9" .. ns.L.regenUnit, "totem not added")
  -- with a blessing too (rank 1, 2.4 per second)
  auras[19742] = { spellId = 19742, expirationTime = 3700 }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "21.3" .. ns.L.regenUnit, "totem and blessing not added up")
  -- in a fight only the blessing: the totem buff comes and goes with the distance
  M.state.combat = true
  _G.GetPowerRegen = function() return M.secret(16.93), M.secret(6.12) end
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function() return nil end }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "16.9|cffffffff+2.4|r" .. ns.L.regenUnit, "totem counted in a fight")
  -- walked away from the totem, fight over
  M.state.combat = false
  _G.GetPowerRegen = function() return 16.93, 6.12 end
  auras[5677] = nil
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end }
  M.Fire("PLAYER_REGEN_ENABLED")
  eq((ns.RegenText()), "19.3" .. ns.L.regenUnit, "totem counted after it was gone")
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.12: the mana buffs are looked for again a second after a fight and after a loading screen", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1999, 0.5, 100
  _G.GetPowerRegen = function() return 17.5, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local aura = { spellId = 19850, expirationTime = 3700 }
  local answer = true
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if answer and id == 19850 then return aura end end }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "21.1" .. ns.L.regenUnit)
  -- the fight ends and the game still says "no such buff" at that moment
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  answer = false
  M.state.combat = false; M.state.time = 200; M.Fire("PLAYER_REGEN_ENABLED")
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "the early answer was not taken")
  answer = true; M.state.time = 201.1
  eq((ns.RegenText()), "21.1" .. ns.L.regenUnit, "no second look after the fight")
  -- death takes the blessing, also before the game says so
  M.Fire("PLAYER_DEAD")
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "blessing counted after death")
  -- an answer that is no table is ignored without an error
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function() return true end }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit)
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.12: a blessing that shows up a moment after login is no raise (not green)", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1999, 0.5, 100
  _G.GetPowerRegen = function() return 17.5, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local aura
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if aura and id == 19850 then return aura end end }
  M.Fire("PLAYER_ENTERING_WORLD")
  ns.RegenText()                                   -- the regen is there first
  aura = { spellId = 19850, expirationTime = 3700 }
  M.state.time = 102; M.Fire("UNIT_AURA", "player") -- the buffs two seconds later
  local text, _, boosted = ns.RegenText()
  eq(text, "21.1" .. ns.L.regenUnit)
  ok(not boosted, "green right after login")
  -- a blessing gained later is a raise
  aura = nil; M.state.time = 200; M.Fire("UNIT_AURA", "player"); ns.RegenText()
  aura = { spellId = 19850, expirationTime = 3700 }
  M.state.time = 230; M.Fire("UNIT_AURA", "player")
  _, _, boosted = ns.RegenText()
  ok(boosted, "a new blessing not green")
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.12: after a drink the time to full mana counts a blessing gained just now", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1879, 515 / 1879, 100
  local base = 15
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end, GetSpellName = function(id) return id == 430 and "Drink" or nil end }
  local drink, bless
  _G.C_UnitAuras = {
    GetAuraDataByIndex = function(_, i) if i == 1 then return drink end end,
    GetPlayerAuraBySpellID = function(id) if bless and id == 19850 then return bless end end,
  }
  local b = bar(ns)
  M.tick()                                          -- normal rate 15/s learned, no blessing yet
  bless = { spellId = 19850, expirationTime = 3700 }
  M.state.time = 110; M.Fire("UNIT_AURA", "player")
  base, M.state.time = 51, 111
  drink = { spellId = 430, name = "Drink", expirationTime = 121 }
  M.tick()
  -- 10 s of drink at 51 + 3.6, then 15 + 3.6
  eq(b.fullIn.text, ns.L.fullIn:format(10 + (1364 - 546) / 18.6), "blessing missing after the drink")
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.13: in a fight the game shows the buffs' '+' labels next to the regen, the text is the game's number alone", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT, auraBox = true })
  local b, box = bar(ns), M.auraBox
  ok(box, "no aura container made")
  eq(box.unit, "player"); eq(box.enabled, true)
  eq(#box.groups, 10, "one group per amount: 6 blessing, 4 totem")
  for _, g in ipairs(box.groups) do
    eq(g.filter, "HELPFUL"); eq(g.options.maxFrameCount, 1)
    eq(g.frame.mouse, false, "a label takes the mouse")
    local fs
    for _, o in ipairs(M.all) do if o.parent == g.frame and o.kind == "FontString" then fs = o end end
    ok(fs and fs.font and fs.font[3] == "OUTLINE", "a label without an outline (hard to read)")
  end
  -- rank 2 of the blessing and the Greater rank 1 with other amounts are apart; 19854 and 25894 share one
  local function group(id) for _, g in ipairs(box.groups) do if g.options.candidateFilters.includeSpellIDs[id] then return g end end end
  ok(group(19850) ~= group(19742), "two ranks in one label")
  eq(group(19854), group(25894), "equal amounts not in one label")
  ok(group(5677) and group(10494) and group(5677) ~= group(10494))
  local host = box.parent
  eq(host.parent, b.regenBox, "labels not in the regen box")
  eq(host.alpha, 0, "labels visible out of combat")
  eq(select(2, host:GetPoint()), b.regen, "labels not at the regen text")
  M.state.maxMana, M.state.manaPct, M.state.time = 1999, 0.5, 100
  _G.GetPowerRegen = function() return 17.5, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local aura = { spellId = 19850, expirationTime = 3700 }
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if id == 19850 then return aura end end }
  M.Fire("UNIT_AURA", "player")
  eq((ns.RegenText()), "21.1" .. ns.L.regenUnit, "out of combat: the sum")
  -- the fight: labels on, no "+" in the text
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  eq(host.alpha, 1, "labels hidden in a fight")
  _G.GetPowerRegen = function() return M.secret(17.5), M.secret(0) end
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "the blessing twice in a fight")
  -- in a fight the place of the regen text cannot be asked for (its text is hidden from addons)
  b.regen.GetPoint = function() error("secret") end
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  eq(host.alpha, 0, "labels left on after the fight")
  ns.Layout(true)
  b.regen.GetPoint = nil
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.13: entered the game in a fight: the '+' labels are made when it ends; until then the kept amount shows", function()
  local real = M.reset
  local ns
  M.reset = function(opts) real(opts); M.state.combat = true end
  ns = M.load({ fadeAlpha = 1 }, { bags = POT, auraBox = true })
  M.reset = real
  ok(not M.auraBox, "container made in a fight")
  ok(not ns.BuffPlusLive())
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  ok(M.auraBox and ns.BuffPlusLive(), "no container after the fight")
end)

test("0.9.14: a spell book that changes in a fight is read again after it, not during it", function()
  local ns = M.load({ oomChat = "auto" }, { bags = POT })
  local reads = 0
  local book = C_SpellBook
  local apis = spellApis({ 12051 }, { base = { [12051] = 480 } })
  local nl = C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines
  if not nl then return end -- this mock has no spell book lines: nothing to count
  C_SpellBook.GetNumSpellBookSkillLines = function(...) reads = reads + 1 return nl(...) end
  M.state.group, M.state.combat = true, true
  M.Fire("PLAYER_REGEN_DISABLED")
  ns.OomTick(1)
  local first = reads
  for _ = 1, 5 do M.Fire("SPELLS_CHANGED"); ns.OomTick(1) end
  ok(first > 0, "the book never read"); eq(reads, first, "the book read again during the fight")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  eq(reads, first + 1, "the book not read after the fight")
  noSpellApis()
end)

test("0.9.14: the icons take their alpha from a numeric curve; the colour curve stays as the fallback", function()
  local ns = M.load(nil, { bags = { [3385] = 2 } })
  M.state.maxMana = 4000
  local colour, numeric = 0, 0
  local real = _G.UnitPowerPercent
  _G.UnitPowerPercent = function(u, p, pr, curve)
    if type(curve) == "table" and curve.numeric then numeric = numeric + 1 else colour = colour + 1 end
    return real(u, p, pr, curve)
  end
  M.state.manaPct = 0.5; M.tick()
  ok(slotVisible(ns, 1), "potion not lit at 50 %")
  ok(numeric > 0, "no numeric curve read")
  eq(colour, 0, "a colour curve read while the numeric form works")
  local c0 = colour
  M.state.manaPct = 0.95; M.tick()
  ok(not slotVisible(ns, 1), "potion lit at 95 %")
  -- the numeric form stops working: the colour curves take over, the icon still right
  _G.UnitPowerPercent = function(u, p, pr, curve)
    if type(curve) == "table" and curve.numeric then return "x" end
    colour = colour + 1
    return real(u, p, pr, curve)
  end
  M.state.manaPct = 0.5; M.tick()
  ok(slotVisible(ns, 1), "potion not lit after the fallback")
  ok(colour > c0, "the colour curve not used as the fallback")
  _G.UnitPowerPercent = real
end)

-- 0.9.0: the bar with unit frames of other addons (a comment on CurseForge)

test("texts lie above the bar; 'Above other frames' raises the whole display", function()
  local ns = M.load(nil, { bags = POT })
  M.tick()
  local b = bar(ns)
  for _, box in ipairs({ b.manaBox, b.fsrBox, b.regenBox }) do
    ok(box:GetFrameLevel() > b.top:GetFrameLevel(), "a text box lies under the bar")
    eq(box:GetFrameStrata(), "MEDIUM")
  end
  ns.db.onTop = true; ns.Layout(true)
  eq(M.upvalue(ns.Layout, "anchor"):GetFrameStrata(), "HIGH", "icons not above other frames")
  eq(b:GetFrameStrata(), "HIGH", "bar not above other frames")
  eq(b.regenBox:GetFrameStrata(), "HIGH", "texts not above other frames")
end)

test("the rule's seconds can be switched off: the strip alone shows the rule, smoothly", function()
  local ns = M.load({ fsrNum = false }, { bags = POT })
  regenApis(14.75, 0)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 598)
  M.tick()
  ok(bar(ns).fsr.shown, "strip hidden")
  ok(not bar(ns).fsrText.shown, "seconds shown although switched off")
  -- the strip follows every frame, not only the tick
  local real = GetTime
  _G.GetTime = function() return 102.5 end
  bar(ns).fsr.scripts.OnUpdate(bar(ns).fsr)
  _G.GetTime = real
  ok(math.abs(bar(ns).fsr.value - 2.5) < 0.01, "strip not moved between ticks: " .. tostring(bar(ns).fsr.value))
  noRegenApis()
end)

test("0.9.13: the texts at the bar take the game's small outlined font (all alphabets)", function()
  local fam = { name = "SystemFont_Shadow_Small_Outline" }
  _G.SystemFont_Shadow_Small_Outline = fam
  local ns = M.load(nil, { bags = POT })
  M.tick()
  local b = bar(ns)
  for _, k in ipairs({ "text", "fsrText", "regen", "fullIn" }) do
    eq(b[k].fontObject, fam, k .. " without an outline")
  end
  _G.SystemFont_Shadow_Small_Outline = nil
end)

test("0.9.13: style 'Full bar, no border' takes the outline and the shadow away, the fill and the background stay", function()
  local ns = M.load(nil, { bags = POT })
  M.tick()
  local b = bar(ns)
  ok(b.shadow.shown and b.border[1].shown, "no border by default")
  ns.db.barBorder = false; ns.Layout(true)
  ok(not b.shadow.shown, "shadow left")
  for _, e in ipairs(b.border) do ok(not e.shown, "outline left") end
  ok(b.bg.shown and b.gloss.shown, "background or gloss gone with the border")
  ns.db.barBorder = true; ns.Layout(true)
  ok(b.shadow.shown and b.border[1].shown, "border not back")
end)

test("'Only markers': no fill, background or border; markers, strip and texts stay", function()
  local ns = M.load({ barStyle = "markers" }, { bags = POT })
  M.state.manaPct = 0.9; M.tick()
  local b = bar(ns)
  ok(b.shown, "bar frame hidden: the markers would go with it")
  eq(b:GetStatusBarTexture().alpha, 0, "fill still drawn")
  ok(not b.bg.shown and not b.shadow.shown and not b.gloss.shown, "background still drawn")
  for _, e in ipairs(b.border) do ok(not e.shown, "border still drawn") end
  ok(b.ticks[1][1].front.shown, "potion marker gone")
  ok(b.manaBox.shown, "mana numbers gone")
  ns.db.barStyle = "full"; ns.Layout(true)
  eq(b:GetStatusBarTexture().alpha, 1, "fill not back"); ok(b.bg.shown, "background not back")
end)

test("the bar can be moved apart from the icons; reset puts it back", function()
  local ns = M.load({ locked = false }, { bags = POT })
  M.tick()
  local b = bar(ns)
  M.left, M.top = 300, 500
  ns.FreeBar(true)
  ok(b.mouse, "free bar cannot be dragged while unlocked")
  ok(b.dragBg.shown, "free bar not highlighted while unlocked")
  M.left, M.top = 640, 200 -- dragged
  b.scripts.OnDragStop(b)
  eq(ns.db.barPoint[1], 640); eq(ns.db.barPoint[2], 200)
  local p = b.points[1]
  eq(p[1], "TOPLEFT"); eq(p[2], UIParent); eq(p[4], 640); eq(p[5], 200)
  ns.db.locked = true; ns.ApplyLock()
  ok(not b.mouse, "locked free bar still takes the mouse")
  ns.ResetPosition()
  eq(ns.db.barPoint, nil, "reset kept the free place")
  local anchor = M.upvalue(ns.Layout, "anchor")
  eq(b.points[1][2], anchor, "bar not back next to the icons")
  M.left, M.top = nil, nil
end)

test("the mana fill is eased by the game where it can (StatusBar interpolation)", function()
  local ns = M.load(nil, { bags = POT })
  _G.Enum.StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 }
  M.tick()
  eq(bar(ns).ease, 1, "fill not eased")
  _G.Enum.StatusBarInterpolation = nil
  M.tick()
  eq(bar(ns).ease, nil, "easing asked for without the game's support")
end)

test("item review 21 Oct: test-realm, unclear and pointless items are gone", function()
  local ns = M.load(nil, { bags = POT })
  -- Diet McWeaksauce (test realm only), Tessa's Tonic, Restored Mana Potion, Full Moonshine
  -- (unclear where they come from), Mug of Shimmer Stout, Tea with Sugar (quest rewards that
  -- share the potion / rune cooldown with better items)
  for _, id in ipairs({ 23578, 274935, 282013, 1072, 3087, 15723 }) do
    for _, g in ipairs(ns.GROUPS) do ok(not listed(ns, g.key, id), "item " .. id .. " still listed") end
  end
  -- kept: Wildvine Potion, Scroll of Minor Evocation, Power Recycler, Earthen Sigil
  ok(listed(ns, "potion", 9144) and listed(ns, "herb", 275688) and listed(ns, "gear", 20525), "a kept item is gone")
end)

-- 0.9.1: the three UX reviews (HUD, settings, first run)

test("all markers share one colour; the shape tells the rest", function()
  local ns = M.load(nil, { bags = { [3385] = 2, [13443] = 2, [12662] = 1 }, class = "MAGE" })
  M.state.maxMana = 4000; M.state.manaPct = 0.9; M.tick()
  local seen
  for i = 1, #ns.GROUPS do
    for _, t in ipairs(bar(ns).ticks[i]) do
      if t.front.shown then
        local c = t.front.color
        seen = seen or c
        eq(c[1], seen[1]); eq(c[2], seen[2]); eq(c[3], seen[3])
      end
    end
  end
  ok(seen, "no marker shown")
end)

test("a 'soon' icon is dimmer than a lit one and flashes once when it is ready", function()
  local ns = M.load({ cdShow = 10 }, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 0, 120 }
  M.state.time = 112; M.tick()
  local _, l = slotVisible(ns, 1)
  eq(l.icon.alpha, 0.6, "soon icon as bright as a lit one")
  M.state.time = 121; M.tick()
  _, l = slotVisible(ns, 1)
  eq(l.icon.alpha, 1, "ready icon still dim")
  eq(l.flashAG.played, 1, "no flash when the wait was over")
  M.tick()
  eq(l.flashAG.played, 1, "flashed again without a new wait")
  M.state.time = nil
end)

test("HOLD is white, not the gold of the five-second rule", function()
  local ns = M.load(nil, { bags = POT })
  local l = buttons(ns)[1].layers[1]
  eq(l.holdText.color[1], 1); eq(l.holdText.color[2], 1); eq(l.holdText.color[3], 1)
end)

test("a fight locks a frame that was left unlocked (it showed every icon lit)", function()
  local ns = M.load({ locked = false }, { bags = POT })
  M.tick()
  M.state.combat = true
  M.Fire("PLAYER_REGEN_DISABLED")
  ok(ns.db.locked, "unlocked frame kept in combat")
  local anchor = M.upvalue(ns.Layout, "anchor")
  ok(not anchor.lockBtn.shown and not anchor.cfgBtn.shown, "frame buttons still shown")
  M.state.combat = false
end)

test("unlocked: Lock and Settings buttons on the frame; the bar drags the frame", function()
  local ns = M.load({ locked = false }, { bags = POT })
  M.tick()
  local anchor = M.upvalue(ns.Layout, "anchor")
  ok(anchor.lockBtn.shown and anchor.cfgBtn.shown, "no buttons on the unlocked frame")
  ok(anchor.lockBtn.scripts.OnEnter and anchor.cfgBtn.scripts.OnEnter, "a frame button has no tooltip")
  -- the bar next to the icons takes the mouse and moves the frame
  local b = bar(ns)
  ok(b.mouse, "bar does not take the mouse while unlocked")
  local moved
  anchor.scripts.OnDragStart = function() moved = true end
  b.scripts.OnDragStart(b)
  ok(moved, "dragging the bar did not move the frame")
  anchor.lockBtn.scripts.OnClick(anchor.lockBtn)
  ok(ns.db.locked, "Lock did not lock")
  ok(not b.mouse, "locked bar still takes the mouse")
end)

test("potions above your level: the status says the level, not 'none in bags'", function()
  local ns = M.load(nil, { level = 10, minLevel = { [3827] = 22 }, bags = { [3827] = 2 } })
  ns.ToggleOptions(true)
  local text = M.upvalue(ns.RefreshOptions, "StatusText")(1, ns.GROUPS[1])
  ok(text:find(ns.L.libLevel:format(22), 1, true), "status: " .. text)
end)

test("the settings window keeps its place for the account and fits the screen", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local win = M.upvalue(ns.ToggleOptions, "win")
  eq(win.points[1][1], "RIGHT", "first time not at the right edge")
  M.left, M.top = 120, 700
  win.scripts.OnDragStop(win)
  eq(ns.acct.optPoint[1], 120); eq(ns.acct.optPoint[2], 700)
  M.left, M.top = nil, nil
end)

-- 0.9.2: three developer reviews (HUD logic, settings and data, performance and robustness)

test("an error outside the groups hides every icon instead of freezing a lit one", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2; M.tick()
  ok(slotVisible(ns, 1), "potion not lit at 20 %")
  local real = UnitHealthMax
  _G.UnitHealthMax = function() error("patched away") end
  M.state.manaPct = 1; M.tick()
  ok(not buttons(ns)[1].outer.shown, "potion stays lit at full mana after an error")
  _G.UnitHealthMax = real
end)

test("a broken spell or sound part does not stop the potions", function()
  local ns = M.load(nil, { bags = POT })
  ns.Spells.Refresh = function() error("spell book") end
  M.state.manaPct = 0.2; M.tick()
  ok(slotVisible(ns, 1), "potion gone because the spell part failed")
end)

test("an odd spell book answer at login does not stop the addon", function()
  M.reset()
  _G.Enum = _G.Enum or {}
  local ns = M.load(nil, { bags = POT, class = "MAGE" })
  _G.C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { name = "Class" } end, -- no offsets
    GetSpellBookItemInfo = function() return nil end }
  ns.Spells.Rebuild() -- the answer changed: skipped, no error
  M.state.manaPct = 0.2; M.tick()
  ok(slotVisible(ns, 1), "potion icon missing after an odd spell book")
  _G.C_SpellBook = nil
end)

test("damaged saved data never stops the addon at login", function()
  local cases = {
    { custom = { 5 } },
    { custom = { { id = 4242, group = "potion" } } },          -- no amount
    { profiles = { Shared = true } },
    { profiles = { Shared = {} }, chars = { ["Somebody-Realm"] = "x" } },
    { profiles = { Shared = { iconSize = "big", barThickness = "x", cdShow = "5", runeMargin = "x",
      barLength = "abc", spellThr = { evocation = "x" } } } },
  }
  for n, saved in ipairs(cases) do
    local ok1, err = pcall(function()
      local ns = M.load(saved, { bags = POT, class = "MAGE" })
      M.state.manaPct = 0.2; M.tick()
      ns.ToggleOptions(true); ns.RefreshOptions(); ns.ToggleLibrary(true)
      ok(slotVisible(ns, 1), "case " .. n .. ": potion icon missing")
    end)
    ok(ok1, "case " .. n .. ": " .. tostring(err))
  end
  local ok2, err2 = pcall(M.load, "x", { bags = POT })
  ok(ok2, "a saved file that is not a table: " .. tostring(err2))
end)

test("a wand shot right after a potion cannot hide the potion's own cooldown", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 100, 120 }       -- the potion's own 2 min start
  M.Fire("BAG_UPDATE_COOLDOWN")                -- read at once, before the next tick
  M.state.cooldowns[3385] = { 100.5, 1.8 }     -- then only the wand's short lock shows
  M.state.time = 101; M.tick()
  ok(not slotVisible(ns, 1), "potion lit while its own cooldown runs")
  M.state.time = nil
end)

test("a reload in combat locks a frame that was left unlocked", function()
  M.reset()
  M.state.combat = true
  local ns = M.load({ profiles = { Shared = { locked = false } } }, { bags = POT })
  M.state.combat = true
  ns.AutoLock()
  ok(ns.db.locked, "unlocked frame kept after a reload in combat")
  M.state.combat = false
end)

test("druid forms: the regen of mana is shown, never energy or rage", function()
  local ns = M.load({ fsr = false }, { bags = POT, class = "DRUID" })
  local ptype, regen = 0, 20
  _G.UnitPowerType = function() return ptype end
  _G.GetPowerRegen = function() return regen, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  M.tick()
  ptype, regen = 3, 10 -- cat form: energy
  M.tick()
  ok(not bar(ns).regen.text:find("10.0", 1, true), "energy regen shown as mana: " .. bar(ns).regen.text)
  ptype, regen = 0, 20 -- back
  M.tick()
  eq(bar(ns).regen.color[1], 0.6, "normal mana regen green after the cat form")
  _G.UnitPowerType, _G.GetPowerRegen, _G.C_Spell = nil, nil, nil
end)

test("a held potion does not flash 'ready' when its cooldown ends", function()
  local ns = M.load({ cdShow = 10 }, { bags = POT })
  M.state.manaPct = 0.2
  M.state.cooldowns[3385] = { 0, 120 }
  SlashCmdList.FULLMANAFOREVER("hold")
  M.state.time = 112; M.tick()
  M.state.time = 121; M.tick()
  local l = buttons(ns)[1].layers[1]
  eq(l.flashAG.played or 0, 0, "held potion flashed")
  M.state.time = nil
end)

test("the mana numbers come back after a run of format errors", function()
  local ns = M.load(nil, { bags = POT })
  local real = string.format
  string.format = function(f, ...) if f == "%d / %d" then error("x") end return real(f, ...) end
  for _ = 1, 25 do M.tick() end
  string.format = real
  M.state.time = 200; M.tick()
  ok(bar(ns).text.text ~= "", "mana numbers gone for the session")
  M.state.time = nil
end)

test("the reset question is gone when the settings are closed and opened again", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  ns.Confirm("?", ns.ResetSize)
  local ask = M.upvalue(ns.Confirm, "ask")
  _G.FullManaForeverOptions:Hide()
  ns.ToggleOptions(true)
  ok(not ask:IsShown(), "question still waiting after the window was closed")
end)

test("own item: another class's group is never used (it would be out of sight)", function()
  local ns = M.load(nil, { class = "PRIEST" })
  ns.AddCustom(4242, 300, "gem")
  eq(ns.acct.custom[1].group, "potion", "added to the mage gems of a priest")
end)

test("profile copy shared on Shared keeps the kept own profile", function()
  local ns = M.load(nil, { bags = POT })
  ns.Profiles.Use("own"); ns.db.iconSize = 80
  ns.Profiles.Use("shared")
  SlashCmdList.FULLMANAFOREVER("profile copy shared")
  ns.Profiles.Use("own")
  eq(ns.db.iconSize, 80, "own profile overwritten")
end)

test("a profile switch refreshes the open settings instead of building new frames", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local made, create = 0, CreateFrame
  _G.CreateFrame = function(...) made = made + 1; return create(...) end
  ns.Profiles.Use("own")
  _G.CreateFrame = create
  eq(made, 0, "frames built for a profile switch")
end)

test("the log never counts more addon messages than the group cap", function()
  local ns = M.load(nil)
  SlashCmdList.FULLMANAFOREVER("log on")
  _G.C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function() return 0 end }
  SlashCmdList.FULLMANAFOREVER("log chat")
  for _ = 1, 400 do M.Fire("CHAT_MSG_ADDON", "FMF", "spam", "WHISPER", "Stranger") end
  SlashCmdList.FULLMANAFOREVER("log off")
  local n = 0
  for _, l in ipairs(FullManaForeverLog.lines) do if l:find("addon msg", 1, true) then n = n + 1 end end
  ok(n <= 300, "addon messages not capped: " .. n)
  _G.C_ChatInfo = nil
end)

-- 0.9.3: from the three player reviews -------------------------------------------------

test("0.9.3: a group buff kept up becomes the normal regen after 5 minutes out of combat; drinking stays green", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  local base = 14.75
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local real, now = GetTime, 100
  _G.GetTime = function() return now end
  local function at(t) now = t; M.tick() end
  at(100)
  base = 30 -- Blessing of Wisdom / Mana Spring from the group
  at(101); eq(bar(ns).regen.color[1], 0.45, "buff not green at first")
  for t = 130, 400, 30 do at(t) end
  eq(bar(ns).regen.color[1], 0.6, "buff kept up for 5 minutes still green")
  base = 60 -- drinking with the buff up
  at(401); eq(bar(ns).regen.color[1], 0.45, "drinking not green")
  -- a long fight takes no samples: the normal rate from before it is kept
  base = 30; at(402)
  M.state.combat = true
  base = M.secret(30); at(500); at(900)
  M.state.combat = false
  base = 60; at(901)
  eq(bar(ns).regen.color[1], 0.45, "drinking after a long fight not green")
  _G.GetTime = real
  noRegenApis()
end)

test("0.9.3: the potion sound follows 'Show only in combat' and the solo / party / raid filter", function()
  local ns = M.load({ potionSound = true }, { bags = { [3385] = 2 } })
  local real = GetTime
  local t0 = real()
  local function at(sec) _G.GetTime = function() return t0 + sec end; M.tick() end
  ns.db.onlyCombat = true
  M.state.cooldowns[3385] = { t0, 120 }
  at(1); at(121)
  eq(#M.sounds, 0, "sound out of combat with 'Show only in combat'")
  M.state.combat = true
  M.state.cooldowns[3385] = { t0 + 200, 120 }
  at(201); at(321)
  eq(#M.sounds, 1, "no sound in combat")
  M.state.combat = false
  ns.db.onlyCombat = false; ns.db.showSolo = false
  M.state.cooldowns[3385] = { t0 + 400, 120 }
  at(401); at(521)
  eq(#M.sounds, 1, "sound while icons are hidden when solo")
  _G.GetTime = real
end)

test("0.9.3: help, probe and the first warning say where to report bugs", function()
  local ns = M.load(nil)
  local function linked()
    for _, p in ipairs(M.printed) do if p:find(ns.BUG_URL, 1, true) then return true end end
  end
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("help")
  ok(linked(), "no bug link after the help")
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("probe")
  ok(linked(), "no bug link after the probe")
  ok(ns.BUG_URL:find("^https://github%.com/KesaObscura/FullManaForever/issues$"), "wrong link")
end)

test("0.9.9: /fmf probe reads the curve's alpha and the percent text back, sends nothing", function()
  local ns = M.load(nil)
  local sent = false
  _G.SendChatMessage = function() sent = true end
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("probe")
  local all = table.concat(M.printed, "\n")
  ok(all:find("readback alpha:", 1, true), "no alpha readback line")
  ok(all:find("readback text:", 1, true) or all:find("readback error", 1, true) == nil, "no text readback line")
  ok(not all:find("readback error", 1, true), "readback raised an error: " .. all)
  ok(not sent, "the probe sent a chat message")
  _G.SendChatMessage = nil
end)

test("0.9.10: a cast failing for lack of mana in a fight says 'Out of mana!' to the chosen chat, throttled", function()
  local ns = M.load({ oomChat = "auto" })
  local sent = {}
  _G.SendChatMessage = function(msg, ch) sent[#sent + 1] = ch .. ":" .. msg end
  _G.ERR_OUT_OF_MANA = "Not enough mana"
  local function fail(t) M.state.time = t; M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana") end
  M.state.group, M.state.raid, M.state.combat = true, false, false
  fail(100); eq(#sent, 0, "sent out of combat")
  M.state.combat = true
  M.Fire("UI_ERROR_MESSAGE", 50, "Out of range"); eq(#sent, 0, "another error sent")
  fail(101); eq(sent[1], "PARTY:" .. ns.L.oomMsg)
  fail(110); eq(#sent, 1, "not throttled")
  fail(132); eq(#sent, 2, "no second message after 30 s")
  -- the fight ends: the next fight's first failed cast is said at once
  fail(140); eq(#sent, 2)
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED"); M.state.combat = true
  M.state.raid = true
  fail(145); eq(sent[3], "RAID:" .. ns.L.oomMsg, "auto in a raid, new fight")
  ns.db.oomChat = "party"; fail(210); eq(sent[4], "PARTY:" .. ns.L.oomMsg, "party chat in a raid")
  M.state.raid = false
  ns.db.oomChat = "raid"; fail(250); eq(#sent, 4, "raid chat chosen, only in a party")
  M.state.group = false
  ns.db.oomChat = "auto"; fail(290); eq(#sent, 4, "sent while solo")
  ns.db.oomChat = "off"; M.state.group = true; fail(330); eq(#sent, 4, "sent while off")
  -- there is no command for it any more (0.9.12): "/fmf oom" sends nothing
  SlashCmdList.FULLMANAFOREVER("oom"); eq(#sent, 4, "/fmf oom sent a message")
  -- the game locks addon chat: nothing is sent, the player is told once
  M.state.group = true; ns.db.oomChat = "auto"; M.printed = {}
  _G.C_RestrictedActions = { GetAddOnRestrictionState = function(i) return i == 5 and 2 or 0 end }
  fail(400); fail(440); eq(#sent, 4, "sent during a chat lockdown")
  local n = 0
  for _, p in ipairs(M.printed) do if p:find(ns.L.oomBlocked, 1, true) then n = n + 1 end end
  eq(n, 1, "the lockdown hint not shown exactly once")
  -- a secret error text is never compared
  _G.C_RestrictedActions = nil
  M.Fire("UI_ERROR_MESSAGE", 51, M.secret and M.secret("x") or "other"); eq(#sent, 4)
  _G.SendChatMessage, _G.ERR_OUT_OF_MANA = nil, nil
  M.state.group, M.state.raid, M.state.combat, M.state.time = false, false, false, nil
end)

test("0.9.10: 'Low mana!' and 'Out of mana!' from two spells of the spell book that cost about 20 % and 5 % of the mana", function()
  local ns = M.load({ oomChat = "auto" })
  local sent = {}
  _G.SendChatMessage = function(msg, ch) sent[#sent + 1] = ch .. ":" .. msg end
  -- costs: 20 (1 %, too cheap), 95 (4.75 %: out), 215, 400 (20 %: low), 1500 (too dear), a passive
  local cost = { [1] = 20, [2] = 95, [3] = 215, [4] = 400, [5] = 1500, [6] = 100, [7] = 110 }
  local mana = 2000
  _G.C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 7 } end,
    GetSpellBookItemInfo = function(k) return { spellID = k, name = "s" .. k, isPassive = k == 6 } end,
  }
  _G.C_Spell = { GetSpellPowerCost = function(id) return { { type = 0, cost = cost[id] } } end,
    IsSpellUsable = function(id)
      if id == 7 then return false, false end -- blocked by something else: no measure
      return mana >= cost[id], mana < cost[id]
    end }
  M.state.maxMana, M.state.group, M.state.combat, M.state.time = 2000, true, true, 100
  M.Fire("SPELLS_CHANGED")
  local function tick(t) M.state.time = t; ns.OomTick(1) end
  local low, out = ns.OomInfo()
  eq(low, 0.2, "low mark"); eq(out, 95 / 2000, "out mark (not the passive 100, not the blocked 110)")
  tick(101); eq(#sent, 0, "a warning with enough mana")
  mana = 300; eq(ns.ManaWarning(), "low")
  tick(102); eq(sent[1], "PARTY:" .. ns.L.lowMsg)
  tick(103); eq(#sent, 1, "low said twice")
  mana = 50; eq(ns.ManaWarning(), "out")
  tick(104); eq(sent[2], "PARTY:" .. ns.L.oomMsg)
  mana = 300; tick(110); eq(#sent, 2, "low right after out")
  mana = 1000; tick(111); mana = 300; tick(140); eq(sent[3], "PARTY:" .. ns.L.lowMsg, "low again after the pause")
  -- a cast failing for lack of mana: "low" while the out measure can still be paid, else "out"
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED"); M.state.combat = true
  _G.ERR_OUT_OF_MANA = "Not enough mana"
  mana = 1000
  M.state.time = 150; M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana"); eq(sent[4], "PARTY:" .. ns.L.lowMsg, "failed dear cast")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED"); M.state.combat = true
  mana = 50
  M.state.time = 160; M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana"); eq(sent[5], "PARTY:" .. ns.L.oomMsg, "failed cast without mana")
  -- more maximum mana: other measures (400 is now 10 %: the low mark moves to 1500 of 6000)
  M.state.maxMana = 6000; mana = 6000
  low, out = ns.OomInfo(); eq(low, 0.25, "low mark not picked again"); eq(out, 215 / 6000)
  -- a measure that the game blocks in a fight (it says nothing about the mana there) is dropped:
  -- the next nearest spell takes its place
  M.state.maxMana = 2000; mana = 2000
  low = ns.OomInfo(); eq(low, 0.2)
  local inFight = true
  _G.C_Spell.IsSpellUsable = function(id)
    if id == 7 or (id == 4 and inFight) then return false, false end
    return mana >= cost[id], mana < cost[id]
  end
  mana = 150; eq(ns.ManaWarning(), "low", "low not taken over by the next spell")
  low = ns.OomInfo(); eq(low, 215 / 2000, "blocked measure kept")
  low = ns.OomInfo(); eq(low, 215 / 2000, "blocked measure taken back within the fight")
  -- after the fight it is a measure again (a druid leaving cat form must get warnings back)
  inFight = false; M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  low = ns.OomInfo(); eq(low, 0.2, "blocked measure not back after the fight")
  M.state.combat = true
  -- a secret answer is no warning
  if M.secret then
    _G.C_Spell.IsSpellUsable = function() return M.secret(true), M.secret(true) end
    eq(ns.ManaWarning(), nil, "secret answer taken as no mana")
  end
  _G.SendChatMessage, _G.C_Spell, _G.C_SpellBook, _G.ERR_OUT_OF_MANA = nil, nil, nil, nil
  M.state.maxMana, M.state.group, M.state.combat, M.state.time = 1000, false, false, nil
end)

test("0.9.10: the marks also come from the ruler spells, the same for every class (about 30 % and 5 %)", function()
  local ns = M.load({ oomChat = "auto" })
  local cost = { [133] = 45, [10] = 320, [10187] = 1400, [1245] = 70 }
  _G.C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end,
    GetSpellBookItemInfo = function() return { spellID = 1245, name = "own" } end, -- also in the ruler: once
  }
  _G.C_Spell = { GetSpellPowerCost = function(id) return cost[id] and { { type = 0, cost = cost[id] } } or {} end,
    IsSpellUsable = function() return true, false end }
  M.state.maxMana = 1000
  M.Fire("SPELLS_CHANGED")
  local low, out = ns.OomInfo()
  eq(low, 0.32, "low mark from the ruler"); eq(out, 0.045, "out mark from the ruler")
  ok(ns.OomProbe():find("withCost=4", 1, true), "ruler and book not merged: " .. ns.OomProbe())
  -- own marks and a switch for each warning
  ns.db.oomLowAt, ns.db.oomOutAt = 0.05, 0.07
  low, out = ns.OomInfo(); eq(out, 0.07, "own out mark"); eq(low, nil, "low mark not above the out mark")
  ns.db.oomLowAt, ns.db.oomOutAt = 0.30, 0.05
  ns.db.oomLow = false; low, out = ns.OomInfo(); eq(low, nil, "low switched off"); eq(out, 0.045)
  ns.db.oomLow, ns.db.oomOut = true, false; low, out = ns.OomInfo(); eq(low, 0.32); eq(out, nil, "out switched off")
  local sent = {}
  _G.SendChatMessage = function(msg) sent[#sent + 1] = msg end
  _G.ERR_OUT_OF_MANA = "Not enough mana"
  M.state.group, M.state.combat, M.state.time = true, true, 500
  M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana"); eq(sent[1], ns.L.lowMsg, "failed cast with 'out' off")
  ns.db.oomLow, ns.db.oomOut = false, false
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED"); M.state.combat = true
  M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana"); eq(#sent, 1, "a warning with both switched off")
  ns.db.oomLow, ns.db.oomOut = true, true
  _G.SendChatMessage, _G.ERR_OUT_OF_MANA = nil, nil
  M.state.group, M.state.combat, M.state.time = false, false, nil
  -- a big mana pool: the dearest ruler spell is the low mark while it is at least 10 %
  M.state.maxMana = 10000; low = ns.OomInfo(); eq(low, 0.14)
  M.state.maxMana = 20000; low = ns.OomInfo(); eq(low, nil, "low below a tenth of the mana")
  _G.C_Spell, _G.C_SpellBook = nil, nil
  M.state.maxMana = 1000
end)

-- 0.9.4: fading out of combat (asked for in a CurseForge comment) --------------------------

test("0.9.4: out of combat the bar and its texts fade at full mana, come back when mana is spent, full in combat", function()
  -- the mock keeps UnitPower secret, as Forever does also out of combat: "full" comes from the curve
  local ns = M.load({ fadeAlpha = 0.3 }, { bags = POT })
  M.state.manaPct = 1
  local b = bar(ns)
  local function alphas() return b.alpha, b.manaBox.alpha, b.regenBox.alpha, b.fsrBox.alpha end
  local function at(t) M.state.time = t; M.tick() end
  local function power(t) M.state.time = t; M.Fire("UNIT_POWER_FREQUENT", "player", "MANA"); M.tick() end
  -- after a login or /reload: faded at once, no flash; the power events of the loading screen
  -- do not count
  at(100)
  for _, a in ipairs({ alphas() }) do eq(a, 0.3, "bar or a text not faded to 30 % at login") end
  power(100.5)
  eq(b.alpha, 0.3, "loading screen power event brought the bar back")
  -- mana spent out of combat: back at once; one point missing is not full
  M.state.manaPct = 0.9; power(110)
  for _, a in ipairs({ alphas() }) do eq(a, 1, "not back after mana was spent") end
  M.state.maxMana = 1208; M.state.manaPct = 1207 / 1208; at(115)
  eq(b.alpha, 1, "one missing point counted as full")
  -- the mana fills up: the events stop, and after a short wait the bar fades smoothly over 1.5 s
  -- (one late mana update right after "full" must not bring it back)
  M.state.manaPct = 1; power(120)
  eq(b.alpha, 1, "faded while the mana was still changing")
  at(121.5); eq(b.alpha, 1, "faded before the wait was over")
  power(121.6) -- the game's late update after the mana is full
  eq(b.alpha, 1)
  at(124.6); local mid = b.alpha
  ok(mid < 1 and mid > 0.3, "no smooth fade when the mana filled up: " .. tostring(mid))
  at(125.1); ok(b.alpha < mid and b.alpha > 0.3, "fade does not go on: " .. tostring(b.alpha))
  ok(select(2, ns.FadeAlpha()), "fade not updated on every frame")
  at(125.7); eq(b.alpha, 0.3)
  M.state.time = 125.8; M.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY"); at(125.9)
  eq(b.alpha, 0.3, "energy in cat form brought the mana bar back")
  ok(not select(2, ns.FadeAlpha()), "frame update left running after the fade")
  -- a fight shows everything at once, even at full mana; after it the bar fades smoothly
  M.state.combat = true; at(132.5)
  for _, a in ipairs({ alphas() }) do eq(a, 1, "faded in combat") end
  M.state.combat = false; at(135.5)
  ok(b.alpha < 1 and b.alpha > 0.3, "no smooth fade after the fight: " .. tostring(b.alpha))
  at(137); eq(b.alpha, 0.3)
  -- with the settings open the fading shows as it is: a change is seen at once
  ns.ToggleOptions(true); at(138)
  eq(b.alpha, 0.3, "settings window stops the fading")
  ns.db.fadeAlpha = 0.6; at(138.1)
  eq(b.alpha, 0.6, "a change of the setting not seen at once")
  ns.ToggleOptions(); ns.db.fadeAlpha = 0.3; at(138.2)
  eq(b.alpha, 0.3)
  -- without "only at full mana": fades with mana missing too, mana changes do not count
  M.state.manaPct = 0.5
  ns.db.fadeFull = false
  power(139)
  eq(b.alpha, 0.3, "not faded with mana missing while 'only at full mana' is off")
  -- the unlocked frame and the default never fade
  ns.db.locked = false; at(140)
  eq(b.alpha, 1, "unlocked frame faded")
  ns.db.locked = true; ns.db.fadeAlpha = 1; at(145)
  eq(b.alpha, 1, "faded with the setting off")
  M.state.maxMana, M.state.time = 1000, nil
end)

test("0.9.4: settings: fading sits under 'Out of combat', no fade to 0 %, usable with 'Nothing' (1.1.2)", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local fade, when, combat
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.label.text == ns.L.optFade .. ":" then fade = w end
    if w.entries and w.entries[1].value == "full" then when = w end
    if w.entries and w.entries[1].value == "all" then combat = w end
  end
  ok(fade and when and combat, "settings not found")
  ok(fade.label.points[1][5] < combat.points[1][5], "not under 'Out of combat'")
  eq(fade.value.text, ns.L.cdShowOff, "default not 'Off'")
  ok(not when:IsEnabled(), "'When it fades' usable while fading is off")
  fade.minus.scripts.OnClick(fade.minus)
  eq(ns.db.fadeAlpha, 0.9); eq(fade.value.text, "90%")
  ok(when:IsEnabled(), "'When it fades' grey while fading is on")
  for _ = 1, 12 do fade.minus.scripts.OnClick(fade.minus) end
  eq(ns.db.fadeAlpha, 0, "not down to 0 %")
  -- "Nothing" hides the bar out of combat; "In combat too" still fades it in a fight (1.1.2)
  combat.Select("none")
  ok(fade.plus:IsEnabled() and when:IsEnabled(), "fading greyed with 'Nothing' out of combat")
end)

test("0.9.4: a failing fade shows the bar fully and fades again once it works", function()
  local ns = M.load({ fadeAlpha = 0.3 }, { bags = POT })
  M.state.manaPct = 1
  local b = bar(ns)
  M.tick(); eq(b.alpha, 0.3)
  local real, realN = C_CurveUtil.CreateColorCurve, C_CurveUtil.CreateCurve
  C_CurveUtil.CreateColorCurve = function() error("broken") end
  C_CurveUtil.CreateCurve = function() error("broken") end
  M.state.maxMana = 1200 -- a new curve is needed
  M.tick(); eq(b.alpha, 1, "faded bar after an error")
  C_CurveUtil.CreateColorCurve, C_CurveUtil.CreateCurve = real, realN
  M.state.maxMana = 1000
  M.tick(); M.tick()
  ok(b.alpha < 1, "stuck at full after the error was gone")
end)

-- 0.9.5 ------------------------------------------------------------------------------------

test("0.9.5: 'Icons only in combat' hides the icons and the potion sound out of combat, the bar stays", function()
  local ns = M.load({ iconsCombat = true, potionSound = true }, { bags = POT })
  M.state.manaPct = 0.2
  M.tick()
  ok(not slotVisible(ns, 1), "potion lit out of combat")
  ok(bar(ns).shown, "bar hidden out of combat")
  M.state.combat = true; M.tick()
  ok(slotVisible(ns, 1), "potion not lit in combat")
  M.state.combat = false
  -- the sound follows the icons: a cooldown ending out of combat makes no sound
  local real, t0 = GetTime, GetTime()
  local function at(sec) _G.GetTime = function() return t0 + sec end; M.tick() end
  M.state.cooldowns[3385] = { t0, 120 }
  at(1); at(121)
  eq(#M.sounds, 0, "sound out of combat with 'Icons only in combat'")
  _G.GetTime = real
  -- the unlocked frame still shows every icon
  ns.db.locked = false; M.tick()
  ok(buttons(ns)[1].outer.shown, "unlocked frame hides the icons")
  M.state.manaPct = 1
end)

test("0.9.5: 'Also in combat' fades the bar at full mana in a fight too, back when mana is spent", function()
  local ns = M.load({ fadeAlpha = 0.3, fadeCombat = true }, { bags = POT })
  M.state.manaPct = 1
  local b = bar(ns)
  local function at(t) M.state.time = t; M.tick() end
  at(100); eq(b.alpha, 0.3)
  M.state.combat = true; at(101)
  eq(b.alpha, 0.3, "not faded in combat at full mana")
  M.state.manaPct = 0.8; at(102)
  eq(b.alpha, 1, "not back in combat after mana was spent")
  -- off: a fight shows the bar fully again
  M.state.manaPct = 1; ns.db.fadeCombat = false; at(103)
  eq(b.alpha, 1, "faded in combat without 'Also in combat'")
  -- without "Only at full mana" a fight never hides the bar
  ns.db.fadeCombat, ns.db.fadeFull = true, false; at(104)
  eq(b.alpha, 1, "faded in combat with mana missing allowed")
  M.state.combat, M.state.time = false, nil
end)

test("1.1.2: with 'Out of combat: Nothing' and 'In combat too' the bar fades in combat at full mana, as in 1.1.1", function()
  local ns = M.load({ fadeAlpha = 0, fadeCombat = true, onlyCombat = true }, { bags = POT })
  M.state.manaPct = 1
  local b = bar(ns)
  local function at(t) M.state.time = t; M.tick() end
  M.state.combat = true
  at(100); at(103); at(106)
  eq(b.alpha, 0, "bar not faded in combat at full mana")
  -- mana spent: back at once
  M.state.manaPct = 0.8; at(107)
  eq(b.alpha, 1, "bar not back after mana was spent")
  -- the settings: fading not greyed by "Nothing"
  ns.ToggleOptions(true)
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label.text == ns.L.optFade .. ":" then
      ok(w.plus:IsEnabled() and w.valueBtn:IsEnabled(), "fade greyed with 'Nothing'")
      ok(not (w.tipInfo.active and not w.tipInfo.active()), "fade has a Needs line")
    end
  end
  M.state.combat, M.state.time, M.state.manaPct = false, nil, 1
end)

test("1.1.2: the self-test runs 'Out of combat: Nothing' with fading to 0 % in combat", function()
  local ns = M.load(nil)
  local found = false
  for _, step in ipairs(M.upvalue(ns.SelfTestKeys, "SelfTestSteps")()) do
    local t = {}
    for _, p in ipairs(step) do t[p[1]] = p[2] end
    if t.onlyCombat == true and t.fadeAlpha == 0 and t.fadeCombat == true then found = true end
  end
  ok(found, "no self-test step for onlyCombat with fadeAlpha 0 and fadeCombat")
end)

test("0.9.5: settings: one list for out of combat and one for when it fades, on the same saved keys", function()
  local ns = M.load({ fadeAlpha = 0.5 })
  ns.ToggleOptions(true)
  local ooc, when
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "all" then ooc = w end
    if w.entries and w.entries[1].value == "full" then when = w end
  end
  ok(ooc and when, "lists not found")
  eq(ooc.text, ns.L.ooAll); eq(when.text, ns.L.fwFull, "defaults")
  ooc.Select("icons"); eq(ns.db.iconsCombat, true); eq(ns.db.onlyCombat, false); eq(ooc.text, ns.L.ooNoIcons)
  ooc.Select("none"); eq(ns.db.onlyCombat, true); eq(ooc.text, ns.L.ooNothing)
  ooc.Select("all"); eq(ns.db.onlyCombat, false); eq(ns.db.iconsCombat, false)
  when.Select("combat"); eq(ns.db.fadeFull, true); eq(ns.db.fadeCombat, true); eq(when.text, ns.L.fwFullCombat)
  when.Select("after"); eq(ns.db.fadeFull, false); eq(ns.db.fadeCombat, false); eq(when.text, ns.L.fwAfter)
  when.Select("full"); eq(ns.db.fadeFull, true); eq(ns.db.fadeCombat, false)
  -- saved 0.9.4 settings show as they are
  ns = M.load({ onlyCombat = true, fadeAlpha = 0.5, fadeFull = false })
  ns.ToggleOptions(true)
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "all" then ooc = w end
    if w.entries and w.entries[1].value == "full" then when = w end
  end
  eq(ooc.text, ns.L.ooNothing); eq(when.text, ns.L.fwAfter, "old saved settings not shown")
end)

test("0.9.5: 'Show icons' off: no icons, no markers, no sound; the bar stays; the groups grey but kept", function()
  local ns = M.load({ showIcons = false, potionSound = true }, { bags = POT })
  M.state.manaPct = 0.2
  M.tick()
  ok(not buttons(ns)[1].outer.shown, "potion icon with icons off")
  ok(bar(ns).shown, "bar hidden with icons off")
  for _, t in ipairs(bar(ns).ticks[1]) do ok(not t.front.shown, "potion marker with icons off") end
  ns.db.locked = false; M.tick()
  ok(not buttons(ns)[1].outer.shown, "unlocked frame shows icons that are off")
  ns.db.locked = true
  ns.ToggleOptions(true)
  local grp, sw
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.label and w.label.text == ns.L.grp_potion then grp = w end
    if w.label and w.label.text == ns.L.optShowIcons then sw = w end
  end
  ok(grp and sw, "switches not found")
  ok(not grp:IsEnabled() and grp:GetChecked(), "potion group not grey-but-kept")
  sw:SetChecked(true); sw.scripts.OnClick(sw)
  eq(ns.db.showIcons, true); M.tick()
  ok(slotVisible(ns, 1), "potion not back after switching icons on")
  ok(grp:IsEnabled(), "group stays grey")
  M.state.manaPct = 1
end)

test("0.9.5: /fmf probe is also kept in the saved variables (last 3 runs), without secrets", function()
  local ns = M.load(nil)
  _G.C_RestrictedActions = { GetAddOnRestrictionState = function(t) return t == 4 and 2 or 0 end }
  _G.C_Secrets = { ShouldAurasBeSecret = function() return M.secret(true) end,
    ShouldCooldownsBeSecret = function() return false end }
  _G.IsInInstance = function() return true, "party" end
  for _ = 1, 4 do SlashCmdList.FULLMANAFOREVER("probe") end
  local saved = ns.acct.probe
  eq(#saved, 3, "not the last 3 runs")
  local all = table.concat(saved[1].lines, "\n")
  ok(all:find("secretMana=true", 1, true), "mana line missing")
  ok(all:find("instance=true type=party", 1, true), "instance missing")
  ok(all:find("map=2", 1, true) and all:find("combat=0", 1, true), "restriction states missing")
  ok(all:find("auras=SECRET", 1, true), "a secret answer not marked")
  for _, run in ipairs(saved) do
    for _, l in ipairs(run.lines) do ok(not M.isSecret or not M.isSecret(l), "secret stored") end
  end
  ok(ns.Profiles.ACCOUNT.probe, "probe not an account key (would go into a profile)")
  _G.C_RestrictedActions, _G.C_Secrets, _G.IsInInstance = nil, nil, nil
end)

-- 0.9.6 ------------------------------------------------------------------------------------

test("0.9.6: icons can grow to the left (up) from the far end of the bar", function()
  local ns = M.load({ iconGrow = "reverse", barLength = 300 }, { bags = POT })
  M.state.manaPct = 0.2
  M.tick()
  local b = buttons(ns)[1]
  ok(b.outer.shown, "potion not lit")
  local p = b.outer.points[1]
  eq(p[1], "RIGHT"); eq(p[3], "RIGHT"); eq(p[4], 0, "first icon not at the right end")
  local anchor = M.upvalue(ns.Layout, "anchor")
  eq(anchor.w, 300, "frame not as long as the bar (icons not at the bar's end)")
  -- column: from the bottom up
  ns.db.vertical = true; ns.Layout(true)
  p = b.outer.points[1]
  eq(p[1], "BOTTOM"); eq(p[5], 0, "first icon not at the bottom")
  eq(anchor.h, 300)
  -- back to normal: left to right, the frame as long as the icons
  ns.db.vertical, ns.db.iconGrow = false, "normal"; ns.Layout(true)
  p = b.outer.points[1]
  eq(p[1], "LEFT"); eq(p[4], 0)
  ok(anchor.w < 300, "normal growth keeps the fixed length")
  M.state.manaPct = 1
end)

test("0.9.6: 'Only markers' keeps the fill transparent, also when the game resets its alpha", function()
  local ns = M.load({ barStyle = "markers" }, { bags = POT })
  M.tick()
  local tex = bar(ns):GetStatusBarTexture()
  eq(tex.alpha, 0, "fill visible with only markers")
  tex:SetAlpha(1) -- the game gives it back (form change, new texture)
  M.tick()
  eq(tex.alpha, 0, "fill came back with only markers")
  ns.db.barStyle = "full"; ns.Layout(true); M.tick()
  eq(tex.alpha, 1, "fill hidden with the full bar")
end)

-- 0.9.7 ------------------------------------------------------------------------------------

test("0.9.7: time to full mana out of combat, through a numeric curve; rule and casting rate counted", function()
  local ns = M.load(nil, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1879, 515 / 1879, 100
  regenApis(51, 0)
  local b = bar(ns)
  M.tick()
  ok(b.fullIn.shown, "timer not shown")
  eq(b.fullIn.text, ns.L.fullIn:format(26.7), "drinking case")
  eq(b.fullIn.text, "full in ~27 s")
  -- a spell that costs mana: the rule runs first at 0 regen
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2050)
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(5 + 1364 / 51), "rule not counted")
  -- casting rate during the rule (Spirit Tap: half): first 5 s at 10/s, then 20/s
  regenApis(20, 10); M.state.time = 100.001; M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2050); M.tick()
  local left = ns.FsrLeft()
  eq(b.fullIn.text, ns.L.fullIn:format(left + (1364 - left * 10) / 20), "casting rate not counted")
  -- full mana: hidden by the curve's alpha
  M.state.time = 200; regenApis(51, 0); M.state.manaPct = 1; M.tick()
  eq(b.fullIn.alpha, 0, "timer shown at full mana")
  M.state.manaPct = 0.5; M.tick()
  eq(b.fullIn.alpha, 1)
  -- in combat: hidden (the regen is secret there)
  M.state.combat = true; M.tick()
  ok(not b.fullIn.shown, "timer in combat")
  M.state.combat = false
  -- switched off, or the regen text off: hidden
  ns.db.fullTimer = false; M.tick()
  ok(not b.fullIn.shown, "timer while switched off")
  ns.db.fullTimer, ns.db.regenText = true, false; M.tick()
  ok(not b.fullIn.shown, "timer without the regen text")
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.8: the Forever teas (Nutritious Drink) count as drinking, by ID and by name", function()
  for _, case in ipairs({ { 1249920, "Something" }, { 1300000, "Nutritious Drink" }, { 23698, "Alterac Spring Water" } }) do
    local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
    M.state.maxMana, M.state.manaPct, M.state.time = 1879, 515 / 1879, 100
    local base = 15
    _G.GetPowerRegen = function() return base, 0 end
    _G.C_Spell = { GetSpellPowerCost = function() return {} end, GetSpellName = function(id)
      return id == 430 and "Drink" or id == 1249914 and "Nutritious Drink" or nil end }
    local aura
    _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) if i == 1 then return aura end end }
    local b = bar(ns)
    M.tick()
    base, M.state.time = 51, 101
    aura = { spellId = case[1], name = case[2], expirationTime = 111 }
    M.Fire("UNIT_AURA", "player") -- the game tells of every buff change
    M.tick()
    eq(b.fullIn.text, ns.L.fullIn:format(10 + (1364 - 510) / 15), "drink " .. case[1] .. " not counted")
    -- food without mana is no drink
    aura = { spellId = 1300001, name = "Well Fed", expirationTime = 111 }
    M.Fire("UNIT_AURA", "player") -- the game tells of every buff change
    M.tick(); M.state.time = 104; M.tick() -- a moment after the drink its rate is no longer trusted
    eq(b.fullIn.text, ns.L.fullIn:format(1364 / 51), "a buff taken for a drink")
    _G.C_UnitAuras = nil
    M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
    _G.GetPowerRegen, _G.C_Spell = nil, nil
  end
end)

test("0.9.8: Mindtap Talisman and Second Wind are in the gear group", function()
  local ns = M.load()
  ok(listed(ns, "gear", 18371), "Mindtap Talisman missing")
  ok(listed(ns, "gear", 11819), "Second Wind missing")
end)

test("0.9.14: the buffs are read for a drink only after they changed, not on every update", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1879, 0.5, 100
  _G.GetPowerRegen = function() return 15, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end, GetSpellName = function(id) return id == 430 and "Drink" or nil end }
  local reads = 0
  local buffs = { { spellId = 1245, name = "Fortitude", expirationTime = 4000 }, { spellId = 7128, name = "Inner Fire", expirationTime = 4000 } }
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) reads = reads + 1 return buffs[i] end }
  M.tick()
  local first = reads
  for _ = 1, 50 do M.state.time = M.state.time + 0.1; M.tick() end
  eq(reads, first, "the buffs read on every update")
  M.Fire("UNIT_AURA", "player"); M.state.time = M.state.time + 0.5; M.tick()
  ok(reads > first and reads <= first + 3, "the buffs not read again after they changed")
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  _G.GetPowerRegen, _G.C_Spell = nil, nil
end)

test("0.9.15: time to full mana in a fight only with 'In combat too', counted with the rate from before the fight", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 0.5, 100
  _G.GetPowerRegen = function() return 20, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local b = bar(ns)
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(500 / 20), "no time out of combat")
  -- the fight: the game's rate is secret
  M.state.combat = true
  _G.GetPowerRegen = function() return M.secret(20), M.secret(0) end
  M.tick()
  ok(not b.fullIn.shown, "time shown in a fight with the setting off")
  ns.db.fullTimerCombat = true; M.tick()
  ok(b.fullIn.shown, "no time in a fight with the setting on")
  eq(b.fullIn.text, ns.L.fullIn:format(500 / 20), "not the rate from before the fight")
  -- own Evocation: no estimate while it runs
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 12051); M.tick()
  ok(not b.fullIn.shown, "an estimate shown during Evocation")
  M.state.combat = false
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("0.9.7: time to full mana counts the end of drinking (drink aura out of combat)", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1879, 515 / 1879, 100
  local base = 15
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end, GetSpellName = function(id) return id == 430 and "Drink" or nil end }
  local aura
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) if i == 1 then return aura end end }
  local b = bar(ns)
  M.tick()                                      -- normal rate 15/s learned
  eq(b.fullIn.text, ns.L.fullIn:format(1364 / 15))
  -- drinking a new Forever water (unknown ID, same name): 51/s for 10 more seconds, then 15/s
  base, M.state.time = 51, 101
  aura = { spellId = 1249999, name = "Drink", expirationTime = 111 }
  M.Fire("UNIT_AURA", "player") -- the game tells of every buff change
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(10 + (1364 - 510) / 15), "end of drinking not counted")
  -- enough drink left for all of it
  aura.expirationTime = 200
  M.Fire("UNIT_AURA", "player") -- the game tells of every buff change
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(1364 / 51))
  -- the drink is over: the plain rate
  aura, base = nil, 15
  M.Fire("UNIT_AURA", "player") -- the game tells of every buff change
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(1364 / 15))
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  _G.GetPowerRegen, _G.C_Spell = nil, nil
end)

for _, ev in ipairs({ { "PLAYER_LEVEL_UP", 21 }, { "PLAYER_EQUIPMENT_CHANGED", 5, true } }) do
  test("1.0.4: drinking right after " .. ev[1] .. " keeps the drink's end in the time to full and stays green", function()
    local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
    M.state.maxMana, M.state.manaPct, M.state.time = 1879, 515 / 1879, 100
    local base = 15
    _G.GetPowerRegen = function() return base, 0 end
    _G.C_Spell = { GetSpellPowerCost = function() return {} end, GetSpellName = function(id) return id == 430 and "Drink" or nil end }
    local aura
    _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) if i == 1 then return aura end end }
    local b = bar(ns)
    M.tick()                                    -- normal rate 15/s learned
    M.Fire(ev[1], ev[2], ev[3])
    base, M.state.time = 51, 101
    aura = { spellId = 430, name = "Drink", expirationTime = 111 }
    M.Fire("UNIT_AURA", "player")
    M.tick()
    eq(b.fullIn.text, ns.L.fullIn:format(10 + (1364 - 510) / 15), "drink counted as never ending")
    eq(b.regen.color[1], 0.45, "drinking not green")
    M.state.time = 105; M.tick()                -- still drinking, a few samples later
    eq(b.fullIn.text, ns.L.fullIn:format(6 + (1364 - 306) / 15), "drink learned as the normal rate")
    -- the drink is over: the new normal rate (16/s) is learned from the first clean sample
    aura, base, M.state.time = nil, 16, 112
    M.Fire("UNIT_AURA", "player")
    M.tick()
    eq(b.regen.color[1], 0.6, "the new normal rate counted as raised")
    eq(b.fullIn.text, ns.L.fullIn:format(1364 / 16))
    base, M.state.time = 51, 113
    aura = { spellId = 430, name = "Drink", expirationTime = 123 }
    M.Fire("UNIT_AURA", "player")
    M.tick()
    eq(b.fullIn.text, ns.L.fullIn:format(10 + (1364 - 510) / 16), "after the drink not the new normal rate")
    _G.C_UnitAuras = nil
    M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
    noRegenApis()
  end)
end

test("1.0.4: Spirit Tap from a level-up kill and own Evocation are not learned as the normal regen", function()
  local ns = M.load({ fsr = false }, { bags = POT })
  local base = 14.75
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local aura
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) if i == 1 then return aura end end }
  local real, now = GetTime, 100
  _G.GetTime = function() return now end
  local function at(t) now = t; M.tick() end
  at(100)
  M.Fire("PLAYER_LEVEL_UP", 21)
  base, aura = 23.25, { spellId = 15271, name = "Spirit Tap", expirationTime = 116 }
  M.Fire("UNIT_AURA", "player")
  at(101); eq(bar(ns).regen.color[1], 0.45, "Spirit Tap after a level-up not green")
  at(110); eq(bar(ns).regen.color[1], 0.45, "Spirit Tap learned as normal")
  base, aura = 15, nil
  M.Fire("UNIT_AURA", "player")
  at(117); eq(bar(ns).regen.color[1], 0.6, "normal regen after Spirit Tap counted as raised")
  base = 23.25; at(118)
  eq(bar(ns).regen.color[1], 0.45, "the new level's normal rate not learned after Spirit Tap")
  -- own Evocation out of combat: green for 8 s and not learned
  base = 15; at(150)
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 12051)
  base = 60; at(151); at(157)
  base = 40; at(160)
  eq(bar(ns).regen.color[1], 0.45, "Evocation learned as the normal regen")
  _G.GetTime = real
  _G.C_UnitAuras = nil
  noRegenApis()
end)

test("1.0.4: drinking with no normal rate known yet: time at the drink's rate as before, the drink not learned as normal", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 1879, 515 / 1879, 100
  local base = 51
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end, GetSpellName = function(id) return id == 430 and "Drink" or nil end }
  local aura = { spellId = 430, name = "Drink", expirationTime = 120 }
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) if i == 1 then return aura end end }
  local b = bar(ns)
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(1364 / 51), "not the time at the current rate (as in 1.0.3)")
  M.state.time = 110; M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(1364 / 51))
  aura, base, M.state.time = nil, 15, 121
  M.Fire("UNIT_AURA", "player")
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(1364 / 15))
  -- the next drink: its end is counted with the clean normal rate, not with the first drink
  base, M.state.time = 51, 122
  aura = { spellId = 430, name = "Drink", expirationTime = 132 }
  M.Fire("UNIT_AURA", "player")
  M.tick()
  eq(b.fullIn.text, ns.L.fullIn:format(10 + (1364 - 510) / 15), "the first drink learned as the normal rate")
  _G.C_UnitAuras = nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  noRegenApis()
end)

test("cast cost: a darker part at the end of the fill while a spell is cast", function()
  local ns = M.load(nil, { bags = POT })
  M.state.manaPct = 0.80
  local casting
  _G.C_Spell = { GetSpellPowerCost = function(id) if id == 6063 then return { { type = 0, cost = 255 } } end
    if id == 1 then return { { type = 3, cost = 40 } } end return {} end }
  _G.UnitCastingInfo = function() return casting end
  local b = bar(ns)
  M.tick()
  ok(not b.costDark.shown and not b.costAfter.shown, "cost part shown without a cast")
  casting = "Heal"
  M.Fire("UNIT_SPELLCAST_START", "player", "g", 6063)
  eq(ns.CastCost(), 255)
  ok(b.costDark.shown and b.costAfter.shown, "cost part not shown")
  eq(b.costDark.min, 0); eq(b.costDark.max, 1000)
  eq(b.costAfter.min, 255, "upper bar does not count from the cost"); eq(b.costAfter.max, 1255)
  ok(b.costAfter.value ~= nil and b.costDark.value ~= nil, "mana not passed to the cost bars")
  -- another unit's cast changes nothing
  M.Fire("UNIT_SPELLCAST_START", "target", "g", 1)
  eq(ns.CastCost(), 255)
  casting = nil
  M.Fire("UNIT_SPELLCAST_STOP", "player", "g", 6063)
  eq(ns.CastCost(), 0)
  ok(not b.costDark.shown and not b.costAfter.shown, "cost part stays after the cast")
  -- a spell without mana cost, and a secret ID: nothing
  casting = "X"
  M.Fire("UNIT_SPELLCAST_START", "player", "g", 1)
  eq(ns.CastCost(), 0)
  M.Fire("UNIT_SPELLCAST_START", "player", "g", M.secret(6063))
  eq(ns.CastCost(), 0)
  -- "only markers": no cost part
  M.Fire("UNIT_SPELLCAST_START", "player", "g", 6063)
  ok(b.costDark.shown, "cost part missing")
  ns.db.barStyle = "markers"; M.tick()
  ok(not b.costDark.shown and not b.costAfter.shown, "cost part in the markers style")
  _G.C_Spell, _G.UnitCastingInfo = nil, nil
  M.state.manaPct = 1
end)

test("cast cost: a cast at full mana shows the faded bar at once, it fades again after the cast", function()
  local ns = M.load({ fadeAlpha = 0.3 }, { bags = POT })
  M.state.manaPct = 1
  local casting
  _G.C_Spell = { GetSpellPowerCost = function() return { { type = 0, cost = 255 } } end }
  _G.UnitCastingInfo = function() return casting end
  local b = bar(ns)
  M.state.time = 100; M.tick()
  eq(b.alpha, 0.3, "not faded at full mana")
  casting = "Heal"
  M.state.time = 101; M.Fire("UNIT_SPELLCAST_START", "player", "g", 6063)
  eq(b.alpha, 1, "faded bar not shown when the cast starts")
  ok(b.costDark.shown, "cost part not shown at full mana")
  casting = nil
  M.state.time = 103; M.Fire("UNIT_SPELLCAST_STOP", "player", "g", 6063)
  eq(b.alpha, 1, "faded right at the end of the cast")
  M.state.time = 110; M.tick()
  eq(b.alpha, 0.3, "not faded again after the cast")
  _G.C_Spell, _G.UnitCastingInfo = nil, nil
  M.state.time = nil
end)

test("0.9.15: with the time to full in a fight the '+' labels go under the regen, not into the timer", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT, auraBox = true })
  local b = bar(ns)
  local host = M.upvalue(ns.BuffPlusPlace, "plus").host
  ok(host, "no label host")
  eq(host.points[1][1], "LEFT", "labels not next to the regen by default")
  ns.db.fullTimerCombat = true; ns.PlacePlus()
  eq(host.points[1][1], "TOPLEFT"); eq(host.points[1][2], b.regen); eq(host.points[1][3], "BOTTOMLEFT")
  ns.db.fullTimer = false; ns.PlacePlus()
  eq(host.points[1][1], "LEFT", "labels moved down without a timer")
end)

test("the commit of a test build shows next to the version; none when run from the repository", function()
  local ns = M.load(nil, { bags = POT })
  eq(ns.BUILD, nil, "placeholder taken for a commit")
  eq(ns.VersionText(), ns.VERSION)
end)

test("0.9.15: the blessing's '+' in a fight can be switched off; then the plain regen number", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT, auraBox = true })
  M.state.maxMana, M.state.manaPct, M.state.time = 1999, 942 / 1999, 100
  _G.GetPowerRegen = function() return 17.5, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local aura = { spellId = 19850, expirationTime = 3700 }
  _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if id == aura.spellId then return aura end end }
  M.tick(); M.Fire("UNIT_AURA", "player")
  eq(ns.db.regenPlus, true, "switch not on by default")
  local host = M.upvalue(ns.BuffPlusPlace, "plus").host
  -- on: the game's labels show in a fight
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  eq(host.alpha, 1, "labels hidden in a fight while switched on")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  eq(host.alpha, 0)
  -- off: no labels in a fight, and no white "+" either when the game gives no labels
  ns.db.regenPlus = false
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  eq(host.alpha, 0, "labels shown although switched off")
  M.upvalue(ns.BuffPlusPlace, "plus").live = false
  _G.GetPowerRegen = function() return M.secret(17.5), M.secret(0) end
  eq((ns.RegenText()), "17.5" .. ns.L.regenUnit, "white + shown although switched off")
  ns.db.regenPlus = true
  eq((ns.RegenText()), "17.5|cffffffff+3.6|r" .. ns.L.regenUnit)
  -- out of combat the blessing still counts in the one number
  M.state.combat = false; _G.GetPowerRegen = function() return 17.5, 0 end
  ns.db.regenPlus = false
  eq((ns.RegenText()), "21.1" .. ns.L.regenUnit, "blessing lost out of combat")
  _G.C_UnitAuras, _G.GetPowerRegen, _G.C_Spell = nil, nil, nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
end)

test("'Only markers': a secret alpha of the fill does not hide the bar and its markers", function()
  local ns = M.load({ barStyle = "markers" }, { bags = POT })
  M.state.manaPct = 0.9; M.tick()
  local b = bar(ns)
  local tex = b:GetStatusBarTexture()
  -- the game hands the alpha out as a secret: comparing it fails like this
  tex.GetAlpha = function() error("attempt to compare a secret number value") end
  M.tick()
  ok(b.shown, "bar hidden after a secret alpha")
  ok(b.ticks[1][1].front.shown, "potion marker gone")
  eq(tex.alpha, 0, "fill visible with only markers")
  eq(#M.warnings(), 0, "warning: " .. table.concat(M.warnings(), "|"))
end)

test("/fmf selftest walks the settings, reports errors and puts every setting back", function()
  local ns = M.load({ barStyle = "full", vertical = false, fadeAlpha = 1 }, { bags = POT })
  M.state.manaPct = 0.8; M.tick()
  local before = {}
  for k, v in pairs(ns.db) do if type(v) ~= "table" then before[k] = v end end
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("selftest")
  local all = table.concat(M.printed, "\n")
  ok(all:find("Self-test done", 1, true), "no end line: " .. all)
  ok(all:find("No errors", 1, true), "errors in a clean run: " .. all)
  for k, v in pairs(before) do eq(ns.db[k], v, "setting not put back: " .. k) end
  eq(ns.db.selftestBackup, nil, "backup left in the settings")
  -- an error in one setting is named with that setting
  local b = bar(ns)
  local real = b.costDark.SetShown
  b.costDark.SetShown = function(self, v)
    if ns.db.barStyle == "markers" then error("boom") end
    return real(self, v)
  end
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("selftest")
  all = table.concat(M.printed, "\n")
  ok(all:find("barStyle=markers", 1, true) and all:find("boom", 1, true), "error not reported with its setting: " .. all)
  b.costDark.SetShown = real
  for k, v in pairs(before) do eq(ns.db[k], v, "setting not put back after errors: " .. k) end
  -- cut off by a reload: the settings come back at the next login
  ns.db.selftestBackup = { barStyle = "full", vertical = "__nil" }
  ns.db.barStyle, ns.db.vertical = "markers", true
  ns.SelfTestRecover()
  eq(ns.db.barStyle, "full"); eq(ns.db.vertical, nil); eq(ns.db.selftestBackup, nil)
end)

test("/fmf selftest covers every setting: a new one goes into its steps or, with a reason, into its skip list", function()
  local ns = M.load(nil, { bags = POT })
  local keys = ns.SelfTestKeys()
  for k in pairs(ns.DEFAULTS) do
    ok(keys[k] or ns.SELFTEST_SKIP[k], "setting not in /fmf selftest (add it to SelfTestSteps or SELFTEST_SKIP): " .. k)
  end
  for k in pairs(ns.SELFTEST_SKIP) do
    ok(not keys[k], "setting both tested and skipped: " .. k)
  end
end)

-- 0.9.17 ------------------------------------------------------------------------------------

test("0.9.17: \"Drink\" under the regen out of combat at low mana, not in a fight, off by default", function()
  local ns = M.load(nil, { bags = POT })
  regenApis(15, 0)
  local b = bar(ns)
  M.state.manaPct = 0.3; M.tick()
  ok(not b.drink.shown, "shown although switched off")
  ns.db.drinkHint, ns.db.drinkAt = true, 0.5
  M.tick()
  ok(b.drink.shown, "not shown when switched on")
  eq(b.drink.text, ns.L.drinkHint)
  eq(b.drink.alpha, 1, "not visible at 30 % with the mark at 50 %")
  M.state.manaPct = 0.8; M.tick()
  eq(b.drink.alpha, 0, "visible above the mark")
  M.state.manaPct = 0.3; M.state.combat = true; M.tick()
  ok(not b.drink.shown, "shown in a fight")
  M.state.combat = false; M.tick()
  ok(b.drink.shown, "not back after the fight")
  ns.db.regenText = false; M.tick()
  ok(not b.drink.shown, "shown without the regen text")
end)

test("1.1.0: the what's new window has the box \"Show what's new after an update\" of the settings", function()
  local ns = M.load(nil)
  ok(ns.ShowNews(ns.VERSION, true), "no news shown")
  local skip = _G.FullManaForeverNews.skip
  ok(skip and skip.scripts.OnEnter, "box missing or without tooltip")
  ok(skip:GetChecked(), "not ticked although news are on")
  skip:SetChecked(false); skip.scripts.OnClick(skip)
  eq(ns.db.showNews, false)
  skip:SetChecked(true); skip.scripts.OnClick(skip)
  eq(ns.db.showNews, true)
  ns.db.showNews = false
  ns.ShowNews(ns.VERSION, true)
  ok(not skip:GetChecked(), "box does not follow the setting")
end)

test("0.9.17: \"what's new\" window once after an update to a version with news, not on a fresh install", function()
  local function shown()
    local f = _G.FullManaForeverNews
    return f and f.shown and true or false
  end
  _G.FullManaForeverNews = nil
  local ns = M.load(nil)
  ok(not shown(), "news on a fresh install")
  local hasNews = ns.NEWS[ns.VERSION] ~= nil
  _G.FullManaForeverNews = nil
  ns = M.load({ seenVersion = "0.9.16" })
  if hasNews then
    ok(shown(), "no news after the update")
  else
    -- a version without news of its own (a small fix, 1.0.1): the newest earlier news show
    ok(shown(), "the last news were lost by a version without news")
    ok(ns.NewsVersion(ns.VERSION) ~= ns.VERSION, "news found for this version")
  end
  -- news already seen are not shown again (1.0.2: 1.0.1 -> 1.0.2 showed the 1.0 note again)
  local A = ns.NewsAfterUpdate
  eq(A("1.0.0", "1.0.1"), nil, "1.0 news again after 1.0.1")
  eq(A("1.0.1", "1.0.1"), nil)
  eq(A("0.9.20", "1.0.1"), "1.0.0", "1.0 news lost when updating from 0.9.20")
  eq(A(nil, "1.0.1"), "1.0.0", "settings from before 0.8.3")
  eq(A("1.0.1", "1.0.2"), nil, "a window for 1.0.2, which is not important")
  eq(A("0.9.20", "1.0.2"), "1.0.0", "1.0 lost when updating from 0.9.20 to 1.0.2")
  -- every version has its own news, and /fmf news shows them
  ok(ns.NEWS[ns.VERSION], "no news for " .. ns.VERSION)
  eq(ns.NewsVersion(ns.VERSION), ns.VERSION)
  _G.FullManaForeverNews = nil
  ns = M.load({ seenVersion = ns.VERSION })
  ok(not shown(), "news of the same version again")
  -- a waiting entry for a version without news of its own (left from a test build) shows nothing
  _G.FullManaForeverNews = nil
  ns = M.load({ seenVersion = ns.VERSION, newsPending = "1.0.2" })
  ok(not shown(), "1.0.2 news (not important) or old news from a waiting entry")
  _G.FullManaForeverNews = nil
  ns.acct.seenVersion = ns.VERSION
  -- switched off: nothing on its own; /fmf news still shows it
  ns.db.showNews = false
  ok(not ns.ShowNews("1.0.0") and not shown(), "news although switched off")
  ns.db.showNews = true
  ok(ns.ShowNews("1.0.0") and shown(), "important news not shown with the switch on")
  ok(not ns.ShowNews(ns.NEWS[ns.VERSION].popup and "0.0.0" or ns.VERSION), "a version that is not important opened the window")
  _G.FullManaForeverNews = nil
  ns.db.showNews = false
  SlashCmdList.FULLMANAFOREVER("news")
  ok(shown(), "/fmf news does not show it")
  ns.db.showNews = true
  -- in a fight it waits for the fight's end
  _G.FullManaForeverNews = nil
  M.state.combat = true
  ns.ShowNews(ns.VERSION, true)
  ok(not shown(), "news window in a fight")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  ok(shown(), "news window not shown after the fight")
end)

-- 0.9.18 ------------------------------------------------------------------------------------

test("0.9.18: marks on the bar: all, one per icon, potions only, none", function()
  -- two potions: a thick mark where the icon lights up and a thin one for the stronger potion
  local ns = M.load(nil, { bags = { [3385] = 2, [2455] = 2 }, class = "MAGE" })
  spellApis({ 12051 })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.95
  local b = bar(ns)
  local function count(slot)
    local n = 0
    for _, t in ipairs(b.ticks[slot]) do if t.front.shown then n = n + 1 end end
    return n
  end
  local potion, spell
  for i, g in ipairs(ns.GROUPS) do
    if g.key == "potion" then potion = i elseif g.spells then spell = i end
  end
  M.tick()
  local allPotion, allSpell = count(potion), count(spell)
  ok(allPotion >= 2, "no thin mark to test with: " .. allPotion)
  ok(allSpell >= 1, "no spell mark to test with")
  ns.db.barMarks = "main"; ns.Layout(true); M.tick()
  eq(count(potion), 1, "one per icon: thin marks still shown")
  eq(count(spell), allSpell, "one per icon: spell marks lost")
  ns.db.barMarks = "potions"; ns.Layout(true); M.tick()
  eq(count(potion), allPotion, "potions only: potion marks lost")
  eq(count(spell), 0, "potions only: spell marks shown")
  ns.db.barMarks = "none"; ns.Layout(true); M.tick()
  eq(count(potion) + count(spell), 0, "none: marks shown")
  noSpellApis()
end)

-- 0.9.20 (1.0 review) ------------------------------------------------------------------------

test("0.9.20: a cooldown that turns secret keeps the last known end; unknown counts as ready", function()
  local ns = M.load(nil, { bags = { [3385] = 2 } })
  M.state.manaPct, M.state.time = 0.5, 100
  M.state.cooldowns[3385] = { 90, 120 } -- drunk 10 s ago
  M.tick()
  ok(not slotVisible(ns, 1), "lit on cooldown")
  local real = C_Container.GetItemCooldown
  C_Container.GetItemCooldown = function() return M.secret(90), M.secret(120), M.secret(1) end
  M.state.time = 110; M.tick()
  ok(not slotVisible(ns, 1), "lit again when the cooldown turned secret")
  M.state.time = 215; M.tick()
  ok(slotVisible(ns, 1), "not lit after the known end")
  C_Container.GetItemCooldown = real
end)

test("0.9.20: no group warning with an unreadable chat state or in a battleground", function()
  local ns = M.load({ oomChat = "auto" })
  local sent = {}
  _G.SendChatMessage = function(msg, ch) sent[#sent + 1] = ch end
  _G.ERR_OUT_OF_MANA = "Not enough mana"
  M.state.group, M.state.raid, M.state.combat = true, true, true
  -- the game's answer about the chat cannot be read: silent
  _G.C_RestrictedActions = { GetAddOnRestrictionState = function() return M.secret(0) end }
  M.state.time = 100; M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana")
  eq(#sent, 0, "sent although the chat state was unreadable")
  _G.C_RestrictedActions = nil
  M.state.instance = "pvp"
  M.state.time = 200; M.tick(); M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana")
  M.state.time = 240; M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana")
  eq(#sent, 0, "sent in a battleground")
  M.state.instance = "none"
  M.state.time = 300; M.tick(); M.Fire("UI_ERROR_MESSAGE", 51, "Not enough mana")
  eq(sent[1], "RAID", "nothing sent outside the boss fight")
  _G.SendChatMessage = nil
end)

test("0.9.20: /fmf log records the chat state at the start of fights and boss fights", function()
  local ns = M.load(nil)
  SlashCmdList.FULLMANAFOREVER("log clear")
  SlashCmdList.FULLMANAFOREVER("log on")
  _G.C_RestrictedActions = { GetAddOnRestrictionState = function(i) return i == 5 and 2 or 0 end }
  _G.IsEncounterInProgress = function() return true end
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  M.Fire("ENCOUNTER_START", 1234, "Boss", 1, 5)
  M.Fire("ADDON_ACTION_BLOCKED", "FullManaForever", "SendChatMessage()")
  SlashCmdList.FULLMANAFOREVER("log off")
  local all = table.concat(FullManaForeverLog.lines, "\n")
  _G.C_RestrictedActions, _G.IsEncounterInProgress = nil, nil
  ok(all:find("chat state combat=0 encounter=0 challenge=0 pvp=0 map=0 chat=2 boss=true", 1, true), "chat state: " .. all)
  ok(all:find("boss start id=1234", 1, true), "boss start not logged")
  ok(all:find("ADDON_ACTION_BLOCKED addon=FullManaForever", 1, true), "blocked action not logged")
end)

test("1.0.0: the self-test hands errors on, notes only its own and leaves another addon's new handler in place", function()
  local ns = M.load(nil)
  local handler
  local function bugsack(e) return "bugsack" end
  handler = bugsack
  _G.geterrorhandler = function() return handler end
  _G.seterrorhandler = function(f) handler = f end
  -- a normal run: our handler while it runs, BugSack's again afterwards
  local during
  local realAfter = C_Timer.After
  C_Timer.After = function(_, f) if not during then during = handler end f() end
  SlashCmdList.FULLMANAFOREVER("selftest")
  ok(during ~= bugsack, "no own handler during the run")
  eq(during("other addon broke"), "bugsack", "an error not handed on")
  eq(handler, bugsack, "the old handler not back after the run")
  -- another addon sets its handler during the run: it stays
  local function foreign() return "foreign" end
  during = nil
  C_Timer.After = function(_, f) if not during then during = true; handler = foreign end f() end
  SlashCmdList.FULLMANAFOREVER("selftest")
  eq(handler, foreign, "another addon's handler replaced at the end")
  C_Timer.After, _G.geterrorhandler, _G.seterrorhandler = realAfter, nil, nil
end)


test("1.0.1: \"full in ~0 s\" is hidden in the last half second before full mana", function()
  local ns = M.load(nil, { bags = POT })
  M.state.maxMana, M.state.time = 3463, 100
  regenApis(27.6, 0)
  local b = bar(ns)
  M.state.manaPct = (3463 - 100) / 3463; M.tick() -- about 3.6 s left
  ok(b.fullIn.shown and b.fullIn.alpha == 1, "timer hidden with 3.6 s left")
  M.state.manaPct = (3463 - 10) / 3463; M.tick() -- 10 missing: 0.36 s, would read "~0 s"
  eq(b.fullIn.alpha, 0, "\"~0 s\" still visible")
end)

test("1.0.2: own warning texts: cleaned (no '|', one line, at most 255 bytes between characters), empty keeps the addon's", function()
  local ns = M.load({ oomChat = "auto" })
  local C = ns.CleanOomText
  eq(C(nil), ""); eq(C(12), ""); eq(C("   "), "")
  eq(C("  Need |cffff0000mana|r\nnow\t "), "Need cffff0000manar now")
  eq(#C(("a"):rep(300)), 255)
  local ru = C(("ж"):rep(200)) -- 2 bytes each: cut at 254, not in the middle of a letter
  eq(#ru, 254); eq(ru, ("ж"):rep(127))
  eq(#C(("a"):rep(254) .. "€"), 254, "three-byte character across the end")
  local sent = {}
  _G.SendChatMessage = function(msg, ch) sent[#sent + 1] = ch .. ":" .. msg end
  M.state.group, M.state.raid, M.state.time = true, false, 100
  ns.db.oomOutText = " Mana leer | "
  ok(ns.AnnounceOom("out")); eq(sent[1], "PARTY:Mana leer")
  ns.db.oomLowText = ""
  M.state.time = 200; ok(ns.AnnounceOom("low")); eq(sent[2], "PARTY:" .. ns.L.lowMsg, "empty text: the addon's")
  ns.db.oomLowText = "Low on mana, slow down"
  M.state.time = 300; ok(ns.AnnounceOom("low")); eq(sent[3], "PARTY:Low on mana, slow down")
  _G.SendChatMessage = nil
  M.state.group, M.state.time = false, nil
end)

-- 1.0.3 -------------------------------------------------------------------------------------

test("1.0.3: Dark Sacrifice (undead priest) lights up like Life Tap; a small number in its text is not taken as its mana", function()
  local ns = M.load(nil, { class = "PRIEST" })
  spellApis({ 1277324 }, { desc = { [1277324] = "Sacrifices 400 health to restore 400 mana over 15 sec." } })
  ns.Spells.Rebuild()
  M.state.manaPct = 0.9; M.tick() -- deficit 200 < 400
  ok(not spellSlot(ns), "shown although 400 mana do not fit")
  M.state.manaPct = 0.6; M.tick()
  ok(spellSlot(ns), "hidden although 400 mana fit")
  M.state.healthPct = 0.4; M.tick() -- 400/2000 + 30 % = 50 % needed
  ok(not spellSlot(ns), "shown with too little health")
  -- a text that starts with another number (15 sec): no icon instead of a wrong one
  M.state.healthPct = 1
  spellApis({ 1277324 }, { desc = { [1277324] = "Over 15 sec, sacrifices health for mana." } })
  ns.Spells.Rebuild(); M.tick()
  ok(not spellSlot(ns), "shown with 15 taken as its mana")
  noSpellApis()
  -- a priest of another race does not have it: no row in the item list
  ns = M.load(nil, { class = "PRIEST" })
  spellApis({}, {})
  ns.Spells.Rebuild()
  for _, sp in ipairs(ns.Spells.ListForMe()) do ok(sp.key ~= "darksacrifice", "listed for a priest without it") end
  noSpellApis()
end)

test("1.0.3: Almanac Forever adds only items this addon does not know, switched off, and never changes own values", function()
  _G.AlmanacForever = {
    GetManaItems = function(self) return self.items, "2026-12-09", 1 end,
    items = {
      [13444] = { kind = "potion", min = 1, max = 9999 },                 -- known: untouched
      [900010] = { kind = "potion", min = 900, max = 1500, level = 1 },   -- new potion
      [900011] = { kind = "other", min = 1313, max = 2188 },              -- new, other
      [288897] = { kind = "potion", min = 900, max = 1500, level = 1 },   -- on the skip list (1.0.4)
      [15723] = { kind = "other", min = 1313, max = 2188 },               -- on the skip list (1.0.4)
      [23578] = { kind = "potion", min = 1350, max = 2250 },              -- on the skip list
      [900001] = { kind = "rune", min = 900, max = 1500 },                -- rune without health cost
      [900002] = { kind = "potion", min = 500, max = 100 },               -- min above max
      [900003] = { kind = "weird", min = 1, max = 2 },                    -- unknown kind
      [900004] = { kind = "gear", min = 450, max = 450, save = true, class = "MAGE" },
      [900005] = { kind = "potion", min = "x", max = 5 },
      [900006] = "broken",
      bad = { kind = "potion", min = 1, max = 2 },
    },
  }
  local ns = M.load(nil, { bags = { [900010] = 2 } })
  local added, built = ns.MergeAlmanac()
  eq(added, 3, "items added"); eq(built, "2026-12-09")
  local byId = {}
  for _, g in ipairs(ns.GROUPS) do for _, it in ipairs(g.items) do byId[it.id] = { it = it, g = g.key } end end
  eq(byId[13444].it.max, 2250, "own value replaced")
  eq(byId[900010].g, "potion"); ok(byId[900010].it.almanac and byId[900010].it.defaultOff)
  eq(byId[900011].g, "herb"); eq(byId[900004].g, "gear"); ok(byId[900004].it.save)
  for _, id in ipairs({ 23578, 288897, 15723, 900001, 900002, 900003, 900005, 900006 }) do ok(not byId[id], "taken: " .. id) end
  ok(not ns.IsItemEnabled(byId[900010].it), "on without the player's tick")
  -- off: never on an icon; ticked: used like any other potion
  M.state.manaPct = 0.1; M.tick()
  local function inList(i, id) for _, it in ipairs(ns.FullList(i)) do if it.id == id then return true end end end
  ok(inList(1, 900010), "not in the item list")
  ns.SetItemEnabled(900010, true)
  ok(ns.IsItemEnabled(byId[900010].it))
  -- a second call adds nothing
  eq(ns.MergeAlmanac(), 3)
  _G.AlmanacForever = nil
end)

test("1.0.4: thrown-out items never come back through Almanac Forever; new gear items are listed", function()
  local items = {}
  for _, id in ipairs({ 23578, 288897, 255663, 3087, 15723, 274935, 14894 }) do
    items[id] = { kind = "potion", spell = 1, min = 100, max = 200, cd = 120 }
  end
  _G.AlmanacForever = { GetManaItems = function() return items, "2026-12-11", 1 end }
  local ns = M.load(nil)
  eq(ns.MergeAlmanac(), 0, "items added")
  for id in pairs(items) do
    for _, g in ipairs(ns.GROUPS) do ok(not listed(ns, g.key, id), "item " .. id .. " listed") end
  end
  _G.AlmanacForever = nil
  local function own(key, id)
    for _, g in ipairs(ns.GROUPS) do
      if g.key == key then for _, it in ipairs(g.items) do if it.id == id then return it end end end
    end
  end
  ok(not listed(ns, "gear", 20512), "Sanctified Orb listed for another class")
  local orb, robes, vine = own("gear", 20512), listed(ns, "gear", 940), listed(ns, "potion", 9144)
  ok(orb and orb.class == "PALADIN" and orb.min == 319 and orb.max == 361, "Sanctified Orb")
  ok(robes and robes.save and robes.max == 600, "Robes of Insight saves about 600")
  ok(vine and vine.min == 1 and vine.max == 1875 and vine.defaultOff, "Wildvine Potion 1-1875, off by default")
end)


test("1.0.5: tooltips of the settings sit beside the window, level with the control, never over it", function()
  local ns = M.load(nil)
  local tip = GameTooltip
  local saved = { UIParent.GetEffectiveScale, UIParent.GetWidth, tip.SetOwner }
  UIParent.GetEffectiveScale = function() return 1 end
  UIParent.GetWidth = function() return 1920 end
  local mode
  tip.SetOwner = function(_, _, m) mode = m end
  local function frame(parent, l, r, t)
    return { GetParent = function() return parent end, GetLeft = function() return l end,
      GetRight = function() return r end, GetTop = function() return t end,
      GetEffectiveScale = function() return 1 end }
  end
  -- window at the left: the tooltip goes right of the window, at the control's height
  local win = frame(UIParent, 0, 880, 1000)
  tip.points = {}; ns.PlaceTip(frame(win, 40, 60, 900))
  eq(mode, "ANCHOR_NONE"); eq(tip.points[1][1], "TOPLEFT"); eq(tip.points[1][4], 884); eq(tip.points[1][5], 900)
  -- window at the right: left of it
  win = frame(UIParent, 1040, 1920, 1000)
  tip.points = {}; ns.PlaceTip(frame(win, 1100, 1120, 700))
  eq(tip.points[1][1], "TOPRIGHT"); eq(tip.points[1][4], 1036); eq(tip.points[1][5], 700)
  -- no room on either side: next to the control as before
  win = frame(UIParent, 100, 1820, 1000)
  ns.PlaceTip(frame(win, 200, 220, 500)); eq(mode, "ANCHOR_RIGHT")
  UIParent.GetEffectiveScale, UIParent.GetWidth, tip.SetOwner = saved[1], saved[2], saved[3]
end)

test("1.0.5: Almanac Forever format 2: only use effects on the player's own mana with a cooldown are taken", function()
  local items = {
    [13444] = { kind = "potion", when = "use", target = "self", min = 1, max = 9999, cd = 120 }, -- known
    [900020] = { kind = "potion", when = "use", target = "self", pct = 0.2, cd = 120 },
    [900021] = { kind = "other", when = "use", target = "self", min = 750, max = 750, over = 10, cd = 120 },
    [900022] = { kind = "gear", when = "use", target = "friendly", min = 96, max = 160, cd = 300, slot = "TRINKET" },
    [900023] = { kind = "save", when = "use", target = "self", costCut = 150, costCutFor = "all", dur = 10, cd = 360, slot = "TRINKET" },
    [900024] = { kind = "save", when = "use", target = "self", costCut = 100, costCutFor = "all", costCutCasts = 1, cd = 600 },
    [900025] = { kind = "rune", when = "use", target = "self", min = 900, max = 1500, hpCost = 1000, cd = 120 },
    [900026] = { kind = "potion", when = "use", target = "self", min = 980, max = 1260, cd = 300, zone = "PvP Battlegrounds", pvp = true },
    -- not taken
    [900030] = { kind = "gear", when = "equip", target = "self", slot = "TRINKET", stats = { spirit = 8 } },
    [900031] = { kind = "other", when = "permanent", target = "self", proc = { min = 350, max = 450 } },
    [900032] = { kind = "other", when = "resurrect", target = "other", pct = 0.15, cd = 1 },
    [900033] = { kind = "other", when = "use", target = "enemy", cd = 60, dur = 5 },
    [900034] = { kind = "other", when = "use", target = "party", mp5 = 29, cd = 3600 },
    [900035] = { kind = "other", when = "use", target = "self", min = 21, max = 59, cd = 120, zone = "Skywall" },
    [900036] = { kind = "other", when = "use", target = "self", min = 900, max = 1500, cd = 120, requires = "Lei of Lillies" },
    [900037] = { kind = "other", when = "use", target = "self", spirit = 25, dur = 900 },
    [900038] = { kind = "potion", when = "use", target = "self", min = 900, max = 1500 },            -- no cooldown
    [900039] = { kind = "save", when = "equip", target = "self", costCut = 15, costCutFor = "Arcane Shot" },
    [900040] = { kind = "save", when = "use", target = "self", costCutPct = 0.05, costCutFor = "healing spells", cd = 180 },
    [900041] = { kind = "other", when = "use", target = "self", regenPct = 0.3, dur = 3600, cd = 3 },
    [900042] = { kind = "gear", when = "use", target = "self", cd = 300, dur = 10, slot = "HOLDABLE", stats = { int = 7 } },
    [900043] = { kind = "potion", when = "use", target = "self", min = 500, max = 100, cd = 120 },
    [900044] = { kind = "rune", when = "use", target = "self", min = 900, max = 1500, cd = 120 },     -- a rune without its health cost
    [15723] = { kind = "other", when = "use", target = "self", min = 1313, max = 2188, cd = 120 },     -- skip list
    [900045] = "broken",
  }
  _G.AlmanacForever = { GetManaItems = function() return items, "2026-12-11", 2 end }
  local ns = M.load(nil)
  local byId = {}
  for _, g in ipairs(ns.GROUPS) do for _, it in ipairs(g.items) do byId[it.id] = { it = it, g = g.key } end end
  eq(byId[13444].it.max, 2250, "own value replaced")
  local want = { [900020] = "potion", [900021] = "herb", [900022] = "gear", [900023] = "gear", [900024] = "herb",
    [900025] = "rune", [900026] = "potion" }
  for id, key in pairs(want) do
    ok(byId[id] and byId[id].g == key, "item " .. id .. " in " .. key)
    ok(byId[id] and byId[id].it.almanac and byId[id].it.defaultOff, "item " .. id .. " marked and off")
  end
  eq(byId[900020].it.pct, 0.2); eq(byId[900022].it.max, 160)
  ok(byId[900023].it.save and byId[900023].it.min == 450 and byId[900023].it.max == 450, "saves three spells' worth")
  ok(byId[900024].it.save and byId[900024].it.max == 100, "saves one spell's worth")
  eq(byId[900025].it.hpCost, 1000); ok(byId[900026].it.pvp, "battleground item")
  for id = 900030, 900044 do ok(not byId[id], "taken: " .. id) end
  ok(not byId[15723], "taken: 15723")
  eq(ns.MergeAlmanac(), 7, "items added")
  eq(#M.warnings(), 0, "warnings")
  _G.AlmanacForever = nil
end)

test("1.0.3: without Almanac Forever, with another format or with a broken library nothing changes", function()
  local function count(ns) local n = 0; for _, g in ipairs(ns.GROUPS) do n = n + #g.items end; return n end
  _G.AlmanacForever = nil
  local ns = M.load(nil)
  local base = count(ns)
  eq(ns.MergeAlmanac(), 0)
  for _, lib in ipairs({
    { GetManaItems = function() return { [900010] = { kind = "potion", min = 1, max = 2 } }, "2027-01-01", 3 end },
    { GetManaItems = function() error("boom") end },
    { GetManaItems = function() return "x", nil, 1 end },
    { items = {} },
    "text",
  }) do
    _G.AlmanacForever = lib
    ns = M.load(nil)
    eq(count(ns), base, "items added from a library that must be ignored")
    eq(#M.warnings(), 0, "a warning from a broken library")
  end
  _G.AlmanacForever = nil
end)

-- first acquaintance (1.1.3): the chat line and the note under the bar ------------------------
local INTRO = "|cff4fa3ffFull Mana Forever|r: "
local function introLines(ns)
  local out = {}
  for _, p in ipairs(M.printed) do
    if p:find(ns.L.firstRun, 1, true) or p:find(ns.L.introNoMana, 1, true) then out[#out + 1] = p end
  end
  return out
end
local function tag(ns) return bar(ns).tag end
-- line 1 in the font's gold, line 2 white
local function tagText(ns, line2) return ns.L.anchor .. "  ·  /fmf\n|cffebebeb" .. line2 .. "|r" end
-- n ticks of dt seconds each
local function run(n, dt)
  for _ = 1, n do M.state.time = (M.state.time or 100) + (dt or 0.5); M.tick() end
end
local function fight(ns)
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED"); M.tick()
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED"); M.tick()
end

test("intro: the line comes after the first loading screen, only on a fresh install", function()
  local ns = M.load(nil)
  eq(#introLines(ns), 0, "a line at PLAYER_LOGIN")
  eq(ns.acct.intro.line, true)
  M.Fire("PLAYER_ENTERING_WORLD")
  local lines = introLines(ns)
  eq(#lines, 1, "no intro line after the loading screen")
  eq(lines[1], INTRO .. ns.L.firstRun)
  ok(not lines[1]:find("FMF|r:", 1, true), "short prefix")
  eq(ns.acct.intro.line, nil, "line still pending")
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#introLines(ns), 1, "the line twice")
  -- existing settings, flat settings of before 0.8.3, a new character on an existing account
  for _, saved in ipairs({ { seenVersion = ns.VERSION }, { dbVersion = 8, iconSize = 60 },
    { seenVersion = "1.1.2", profiles = { Shared = {} }, chars = { ["Old-Forever"] = { profile = "Shared" } } } }) do
    ns = M.load(saved, { name = "New" })
    M.Fire("PLAYER_ENTERING_WORLD"); run(3)
    eq(#introLines(ns), 0, "an intro line on an existing account")
    eq(ns.acct.intro, nil, "intro state on an existing account")
    ok(not tag(ns).shown, "the note on an existing account")
  end
end)

test("intro: the line waits 10 s, then for the end of a fight, and survives a /reload", function()
  local pending = {}
  local function load(saved)
    local ns = M.load(saved)
    _G.C_Timer.After = function(sec, f) pending[#pending + 1] = { sec, f } end
    return ns
  end
  local ns = load(nil)
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#pending, 1, "no timer"); eq(pending[1][1], 10, "not 10 s")
  M.state.combat = true
  pending[1][2]()
  eq(#introLines(ns), 0, "printed in a fight")
  M.state.combat = false; M.Fire("PLAYER_REGEN_ENABLED")
  eq(#introLines(ns), 1, "not printed after the fight")
  -- a /reload before the timer ran: still pending, printed after the next loading screen
  pending = {}
  ns = load(nil)
  M.Fire("PLAYER_ENTERING_WORLD")
  local saved = ns.acct
  ns = M.load(saved)
  eq(ns.acct.intro.line, true, "lost on /reload")
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#introLines(ns), 1, "not printed after the /reload")
end)

test("intro: no mana gets its own line once, the real line waits for a mana character", function()
  local ns = M.load(nil, { class = "WARRIOR" })
  M.state.maxMana = 0
  M.Fire("PLAYER_ENTERING_WORLD"); run(2)
  local lines = introLines(ns)
  eq(#lines, 1); eq(lines[1], INTRO .. ns.L.introNoMana)
  eq(ns.acct.intro.line, true, "the mana line was used up")
  ok(not tag(ns).shown, "the note on a character without mana")
  local saved = ns.acct
  ns = M.load(saved, { class = "WARRIOR", name = "Second" })
  M.state.maxMana = 0
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#introLines(ns), 0, "a second warrior got a line")
  ns = M.load(saved, { name = "Third" })
  M.Fire("PLAYER_ENTERING_WORLD")
  lines = introLines(ns)
  eq(#lines, 1); eq(lines[1], INTRO .. ns.L.firstRun)
end)

test("intro: the real line uses up the no-mana line too", function()
  local ns = M.load(nil)
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#introLines(ns), 1)
  eq(ns.acct.intro.noMana, nil, "no-mana line still pending")
  ns = M.load(ns.acct, { class = "WARRIOR", name = "Second" })
  M.state.maxMana = 0
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#introLines(ns), 0, "a warrior after a priest got the no-mana line")
end)

test("intro: the note's text is chosen at most once a second, and again when it appears", function()
  local ns = M.load(nil); M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTagNone))
  M.state.bags[3385] = 2
  M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTagNone), "text chosen again within the second")
  M.state.time = (M.state.time or 100) + 1; M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTag), "text not chosen again after a second")
  M.state.bags[3385] = nil
  ns.db.showBar = false; M.tick(); ns.db.showBar = true; M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTagNone), "text not chosen when it appears again")
end)

test("intro: the note says 'carry a potion' only when nothing is carried or known", function()
  local ns = M.load(nil)
  M.tick()
  ok(tag(ns).shown, "no note on a fresh install")
  eq(tag(ns).text, tagText(ns, ns.L.introTagNone))
  ns = M.load(nil, { bags = POT }); M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTag), "a carried potion")
  -- a potion above the character's level
  ns = M.load(nil, { level = 10, minLevel = { [3827] = 22 }, bags = { [3827] = 2 } }); M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTag), "a potion for later")
  -- a potion of a switched-off group does not count
  ns = M.load(nil, { bags = POT }); ns.db.enabled.potion = false; M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTagNone), "a switched-off group")
  -- an own mana spell
  ns = M.load(nil, { class = "WARLOCK" })
  spellApis({ 1454 })
  ns.Spells.Rebuild(); M.tick()
  eq(tag(ns).text, tagText(ns, ns.L.introTag), "a known spell")
  noSpellApis()
end)

test("intro: the note shows only in the default kind of layout, locked, out of combat and fights", function()
  local cases = {
    { "locked", false }, { "showBar", false }, { "barStyle", "markers" }, { "barPosition", "above" },
    { "vertical", true }, { "barFree", true }, { "manaTextOn", false }, { "showIcons", false },
    { "iconsCombat", true }, { "onlyCombat", true }, { "fadeAlpha", 0.5 }, { "fadeAlpha", 0 },
  }
  for _, c in ipairs(cases) do
    local ns = M.load(nil); M.tick()
    ok(tag(ns).shown, "not shown before " .. c[1])
    local old = ns.db[c[1]]
    ns.db[c[1]] = c[2]; M.tick()
    ok(not ns.TagFits() and not tag(ns).shown, "shown with " .. c[1])
    ns.db[c[1]] = old; M.tick()
    ok(tag(ns).shown, "gone for good after " .. c[1])
  end
  local ns = M.load(nil); M.tick()
  ns.db.textFree, ns.db.textPoints = true, { mana = { 100, 100 } }; M.tick()
  ok(not tag(ns).shown, "shown with the mana numbers dragged away")
  ns.db.textFree = false; M.tick()
  ok(tag(ns).shown)
  M.state.combat = true; M.tick()
  ok(not tag(ns).shown, "shown in combat")
  M.state.combat = false; M.state.maxMana = 0; M.tick()
  ok(not tag(ns).shown, "shown without mana")
  M.state.maxMana = 1000
  for _, kind in ipairs({ "party", "raid", "pvp", "arena", "scenario" }) do
    M.state.instance = kind; M.tick()
    ok(not tag(ns).shown, "shown in " .. kind)
  end
  M.state.instance = "none"; M.tick()
  ok(tag(ns).shown, "not back outside")
end)

test("intro: the note is at least 340 px wide, centred under the mana numbers", function()
  -- no line limit (it would cut the text)
  local limited = {}
  local mt = getmetatable(M.new("probe")).__index
  local oldML = mt.SetMaxLines
  mt.SetMaxLines = function(self) limited[self] = true end
  local ns = M.load(nil); M.tick()
  mt.SetMaxLines = oldML
  local b = bar(ns)
  ok(not limited[b.tag], "the note has a line limit")
  local p = b.tag.points[1]
  eq(p[1], "TOP"); eq(p[2], b.text); eq(p[3], "BOTTOM"); eq(p[4], 0)
  eq(b.text.points[1][2], b.manaBox); eq(b.manaBox.points[1][1], "TOP"); eq(b.manaBox.points[1][2], b)
  eq(b.manaBox.points[1][4], 0, "the mana numbers off the bar's centre")
  -- short and long bars (switched-off groups take icon slots away)
  local seen = {}
  for _, off in ipairs({ {}, { "rune" }, { "rune", "gem" } }) do
    ns = M.load(nil, { class = "MAGE" })
    for _, k in ipairs(off) do ns.db.enabled[k] = false end
    ns.Layout(true); M.tick()
    b = bar(ns)
    seen[b.w] = true
    eq(b.tag.w, math.max(b.w + 40, 340), "width with a bar of " .. b.w)
  end
  ns.db.barLength = 400; ns.Layout(true)
  eq(bar(ns).tag.w, 440, "a long bar")
  local n = 0
  for _ in pairs(seen) do n = n + 1 end
  ok(n >= 2, "only one bar length tried")
  -- an unreadable width
  ns = M.load(nil, { secretGeometry = true }); M.tick()
  eq(bar(ns).tag.w, 340, "secret width")
  ns = M.load(nil); M.tick()
  bar(ns).GetWidth = function() return nil end
  ns.db.barLength = 500; ns.Layout(true)
  eq(bar(ns).tag.w, 340, "no width")
  -- the first mana spell makes the auto bar longer: the note follows
  ns = M.load(nil, { class = "MAGE" })
  ns.db.iconSize = 80; ns.Layout(true); M.tick()
  b = bar(ns)
  local before = b.w
  eq(b.tag.w, math.max(before + 40, 340))
  spellApis({ 12051 })
  ns.Spells.Rebuild(); ns.Layout(); M.state.manaPct = 0.2; M.tick()
  ok(b.w > before, "the bar did not grow")
  eq(b.tag.w, b.w + 40, "the note kept the old width")
  noSpellApis()
end)

test("intro: a fight counts only when the note was shown at its start; the 3rd one ends it", function()
  local ns = M.load(nil); M.tick()
  local intro = ns.acct.intro
  fight(ns)
  eq(intro.tagFights, 1)
  ok(tag(ns).shown, "not back after the fight")
  ns.db.showBar = false; M.tick()
  fight(ns)
  eq(intro.tagFights, 1, "a fight without the note counted")
  ns.db.showBar = true; M.tick()
  fight(ns); eq(intro.tagFights, 2)
  fight(ns)
  eq(intro.tagFights, nil, "not ended after 3 fights"); eq(intro.tagSecs, nil)
  run(5)
  ok(not tag(ns).shown, "shown after its end")
end)

test("intro: the note ends on the settings, on unlock, after 10 minutes shown", function()
  local ns = M.load(nil); M.tick()
  ns.ToggleOptions(true); M.tick()
  ok(not tag(ns).shown and ns.acct.intro.tagSecs == nil, "not ended by the settings")
  for _, cmd in ipairs({ "unlock", "test" }) do
    ns = M.load(nil); M.tick()
    SlashCmdList.FULLMANAFOREVER(cmd)
    SlashCmdList.FULLMANAFOREVER("lock"); M.tick()
    ok(not tag(ns).shown and ns.acct.intro.tagSecs == nil, "not ended by /fmf " .. cmd)
  end
  -- time counts only while it is shown, saved every 10 s, kept over a /reload
  ns = M.load(nil); M.tick()
  ns.db.showBar = false
  run(1500)
  eq(ns.acct.intro.tagSecs, 0, "time counted while hidden")
  ns.db.showBar = true
  run(19)
  eq(ns.acct.intro.tagSecs, 0, "saved before 10 s")
  run(2)
  ok(ns.acct.intro.tagSecs >= 10 and ns.acct.intro.tagSecs < 11, "not saved after 10 s")
  run(60)
  local saved = ns.acct
  ns = M.load(saved); M.tick()
  ok(saved.intro.tagSecs >= 30, "time lost on /reload")
  ok(tag(ns).shown, "not shown after the /reload")
  run(1000)
  ok(saved.intro.tagSecs and saved.intro.tagSecs >= 500, "ended before 600 s")
  run(200)
  ok(saved.intro.tagSecs == nil and not tag(ns).shown, "not ended after 600 s")
end)

test("intro: account key, profiles do not restart it, /fmf intro does", function()
  local ns = M.load(nil)
  ok(ns.Profiles.ACCOUNT.intro, "intro not an account key")
  M.Fire("PLAYER_ENTERING_WORLD"); M.tick()
  fight(ns)
  local P = ns.Profiles
  P.Use("own"); M.tick()
  P.Reset(); M.tick()
  P.Use("shared"); M.tick()
  P.CopyFrom(P.SHARED)
  M.tick()
  local intro = ns.acct.intro
  eq(intro.line, nil, "the line came back"); eq(intro.tagFights, 1, "fights restarted")
  SlashCmdList.FULLMANAFOREVER("reset"); M.tick()
  eq(ns.acct.intro.tagFights, 1, "fights restarted by /fmf reset")
  ns.ToggleOptions(true); ns.ToggleOptions()
  SlashCmdList.FULLMANAFOREVER("intro")
  local fresh = ns.acct.intro
  eq(fresh.line, true); eq(fresh.noMana, true); eq(fresh.tagSecs, 0); eq(fresh.tagFights, 0); eq(fresh.page, true)
  M.tick()
  ok(tag(ns).shown, "the note not back after /fmf intro")
  ns = M.load(ns.acct)
  M.Fire("PLAYER_ENTERING_WORLD")
  eq(#introLines(ns), 1, "the line not back after /fmf intro")
end)

test("intro: every language has the texts", function()
  local en = M.load(nil).L
  for _, loc in ipairs({ "enUS", "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local L = M.load(nil, { locale = loc }).L
    for _, k in ipairs({ "firstRun", "introNoMana", "introTag", "introTagNone" }) do
      ok(type(L[k]) == "string" and L[k] ~= "", loc .. " lacks " .. k)
    end
    if loc == "deDE" or loc == "ruRU" then ok(L.introTag ~= en.introTag, loc .. " in English") end
  end
end)

-- 1.1.4 ------------------------------------------------------------------------------------

test("1.1.4: thousands separators in a spell's text: the whole amount counts, in every language's form", function()
  for _, num in ipairs({ "1,600", "1.600", "1 600", "1\194\160600", "1\226\128\175600", "1\226\128\153600", "1600" }) do
    local ns = M.load(nil, { class = "WARLOCK" })
    spellApis({ 1454 }, { desc = { [1454] = "Converts " .. num .. " Health into " .. num .. " Mana. 12 other" } })
    M.state.maxMana, M.state.maxHP, M.state.manaPct = 4000, 9000, 0.7
    M.Fire("SPELLS_CHANGED"); M.state.time = 102; M.tick()
    ok(not spellSlot(ns), "lit with 1200 missing: " .. num)
    M.state.manaPct = 0.59; M.tick()
    ok(spellSlot(ns), "not lit with 1640 missing: " .. num)
    _G.C_SpellBook, _G.C_Spell = nil, nil
  end
end)

-- time to full with a raise that ends; buffs: list of { id, end }
local function timerCase(opts)
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 2000, 0.5, 100
  local base, casting = 10, opts.normalCasting or 0
  _G.GetPowerRegen = function() return base, casting end
  _G.C_Spell = { GetSpellPowerCost = function(id) return id == 2050 and { { type = 0, cost = 60 } } or {} end }
  local auras = {}
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
  if not opts.unknown then M.tick() end -- the normal rate: 10/s
  base, casting, M.state.time = opts.base, opts.casting or 0, 101
  for i, a in ipairs(opts.auras or {}) do auras[i] = { spellId = a[1], name = "Buff", expirationTime = 101 + a[2] } end
  M.Fire("UNIT_AURA", "player")
  if opts.cast then M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", opts.cast) end
  if opts.ruleAgo then
    M.state.time = 101 - opts.ruleAgo; M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2050); M.state.time = 101
  end
  M.tick()
  local text = bar(ns).fullIn.text
  _G.C_UnitAuras, _G.GetPowerRegen, _G.C_Spell = nil, nil, nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
  return text, ns
end

test("1.1.4: time to full: Spirit Tap, Innervate, Evocation and Read Leyline end, then the normal regen", function()
  local function is(opts, secs, what)
    local text, ns = timerCase(opts)
    eq(text, ns.L.fullIn:format(secs), what)
  end
  is({ base = 20, auras = { { 15271, 15 } } }, 15 + (1000 - 300) / 10, "Spirit Tap")
  is({ base = 40, auras = { { 29166, 20 } } }, 20 + (1000 - 800) / 10, "Innervate")
  is({ base = 20, auras = { { 1259705, 30 } } }, 30 + (1000 - 600) / 10, "Read Leyline")
  is({ base = 100, cast = 12051 }, 8 + (1000 - 800) / 10, "Evocation by its known time")
  is({ base = 100, auras = { { 12051, 6 } }, cast = 12051 }, 6 + (1000 - 600) / 10, "Evocation by its buff")
  is({ base = 100, auras = { { 15271, 15 } } }, 10, "full before the raise ends")
  is({ base = 20, auras = { { 15271, 15 } }, unknown = true }, 50, "normal rate unknown: as before")
end)

test("1.1.4: time to full: a drink or raise and the five-second rule together", function()
  local function is(opts, secs, what)
    local text, ns = timerCase(opts)
    eq(text, ns.L.fullIn:format(secs), what)
  end
  -- 4 s of the rule left, a drink of 12 s: 4 s at nothing, 8 s at 50/s, the rest at 10/s
  is({ base = 50, auras = { { 430, 12 } }, ruleAgo = 1 }, 12 + (1000 - 400) / 10, "drink longer than the rule")
  is({ base = 50, casting = 5, auras = { { 430, 12 } }, ruleAgo = 1 }, 12 + (1000 - 420) / 10, "with a casting rate")
  -- the raise ends 2 s into the rule: then the casting rate from before it (4/s)
  is({ base = 20, casting = 10, normalCasting = 4, auras = { { 15271, 2 } }, ruleAgo = 1 }, 4 + (1000 - 28) / 10, "raise shorter than the rule")
  is({ base = 20, casting = 10, normalCasting = 0, auras = { { 15271, 2 } }, ruleAgo = 1 }, 4 + (1000 - 20) / 10, "nothing in the rest of the rule")
  is({ base = 20, casting = 8, auras = { { 15271, 2 } }, ruleAgo = 1 }, 4 + (1000 - 16) / 10, "casting rate only while raised")
  is({ base = 20, casting = 20, auras = {}, ruleAgo = 1 }, 50, "no raise: as before")
end)

test("1.1.4: time to full: runs down evenly under a strong raise, no jump when it ends or while two run", function()
  local ns = M.load({ fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.time = 8000, 100
  local base = 10
  _G.GetPowerRegen = function() return base, 0 end
  _G.C_Spell = { GetSpellPowerCost = function() return {} end }
  local auras = {}
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
  local mana = 1000
  local function show() M.state.manaPct = mana / 8000; M.tick(); return tonumber(bar(ns).fullIn.text:match("%d+")) end
  show()
  base, M.state.time = 160, 101
  auras[1] = { spellId = 12051, expirationTime = 109 }; auras[2] = { spellId = 29166, expirationTime = 121 }
  M.Fire("UNIT_AURA", "player")
  local last = show()
  for i = 1, 79 do
    M.state.time = 101 + i * 0.1; mana = mana + 16
    local v = show()
    ok(v <= last and last - v <= 2, ("%.1f s: %d after %d"):format(i * 0.1, v, last))
    last = v
  end
  -- Evocation ended, the game still says 160 and Innervate runs: no "for ever at 160"
  auras[2] = nil; M.Fire("UNIT_AURA", "player"); M.state.time = 108.9; M.tick()
  M.state.time = 109.2
  ok(show() > 500, "the raised rate counted as lasting for a moment: " .. show())
  -- a drink broken early: the buff is gone one moment before the new rate
  M.state.time = 200; M.Fire("UNIT_AURA", "player"); base = 10; M.tick()
  base, M.state.time = 50, 210; auras[1] = { spellId = 430, expirationTime = 230 }
  M.Fire("UNIT_AURA", "player"); M.tick()
  local readable, d1 = C_UnitAuras.GetAuraDataByIndex, show()
  C_UnitAuras.GetAuraDataByIndex = function() return M.secret({}) end
  M.Fire("UNIT_AURA", "player"); eq(show(), d1, "the drink forgotten while the buffs cannot be read")
  C_UnitAuras.GetAuraDataByIndex = readable
  M.state.time = 215; auras[1] = nil; M.Fire("UNIT_AURA", "player")
  local v = show(); base = 10; M.state.time = 215.6
  eq(v, show(), "the drink's rate counted as lasting when it was broken")
  _G.C_UnitAuras, _G.GetPowerRegen, _G.C_Spell = nil, nil, nil
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
end)

test("1.1.4: the estimate in a fight right after Innervate counts with the normal casting rate", function()
  local ns = M.load({ fullTimerCombat = true, fadeAlpha = 1 }, { bags = POT })
  M.state.maxMana, M.state.manaPct, M.state.time = 2000, 0.5, 100
  regenApis(10, 0); M.tick()
  local auras = { { spellId = 29166, expirationTime = 121 } }
  _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
  M.Fire("UNIT_AURA", "player"); regenApis(50, 50); M.state.time = 101; M.tick()
  M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 2050)
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED"); M.tick()
  eq(bar(ns).fullIn.text, ns.L.fullIn:format(105))
  _G.C_UnitAuras = nil; noRegenApis()
  M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
end)

test("1.1.4: Innervate is not learned as the normal regen", function()
  local text, ns = timerCase({ base = 40, auras = { { 29166, 20 } }, unknown = true })
  eq(text, ns.L.fullIn:format(25))
end)

test("1.1.4: 'In combat too' also works while everything is hidden out of combat", function()
  for _, set in ipairs({ { onlyCombat = true }, { showSolo = false } }) do
    local saved = { fullTimerCombat = true, fadeAlpha = 1 }
    for k, v in pairs(set) do saved[k] = v end
    local ns = M.load(saved, { bags = POT })
    M.state.maxMana, M.state.manaPct, M.state.time = 2000, 0.5, 100
    regenApis(20, 0)
    M.tick()
    ok(not bar(ns).fullIn.shown, "shown out of combat")
    M.state.combat, M.state.group, M.state.time = true, true, 110
    _G.GetPowerRegen = function() return M.secret(20), M.secret(0) end
    M.Fire("PLAYER_REGEN_DISABLED"); M.tick()
    ok(bar(ns).fullIn.shown, "no estimate in the fight")
    eq(bar(ns).fullIn.text, ns.L.fullIn:format(50))
    M.state.maxMana, M.state.manaPct, M.state.time = 1000, 1, nil
    noRegenApis()
  end
end)

test("1.1.4: two worn items: the strongest ready one that fits lights up", function()
  local ns = M.load()
  local worn = { [18371] = true, [11819] = true }
  C_Item.IsEquippedItem = function(id) return worn[id] or false end
  local gear
  for i, g in ipairs(ns.GROUPS) do if g.key == "gear" then gear = i end end
  local small
  for _, it in ipairs(ns.FullList(gear)) do if it.id == 11819 then small = it.max end end
  M.state.maxMana = 5000
  M.state.manaPct = 1 - (small + 50) / 5000; M.tick()
  local vis, l = slotVisible(ns, gear)
  ok(vis, "nothing lit although the smaller one fits"); eq(l.itemID, 11819)
  M.state.manaPct = 0.5; M.tick()
  vis, l = slotVisible(ns, gear)
  eq(vis and l.itemID, 18371)
  -- the big one on cooldown, nearly ready: the ready one stays
  M.state.cooldowns[18371] = { 0, 104 }; M.tick()
  vis, l = slotVisible(ns, gear)
  eq(vis and l.itemID, 11819, "a cooling item covers a ready one")
end)

test("1.1.4: other items: too little health for the stronger one leaves the weaker one lit", function()
  local ns = M.load(nil, { bags = { [275688] = 1, [11952] = 1 } })
  local herb
  for i, g in ipairs(ns.GROUPS) do if g.key == "herb" then herb = i end end
  M.state.maxMana, M.state.maxHP, M.state.manaPct, M.state.healthPct = 5000, 4000, 0.5, 0.1
  M.tick()
  local vis, l = slotVisible(ns, herb)
  eq(vis and l.itemID, 11952, "the herb hidden by the recycler's health check")
  M.state.healthPct = 1; M.tick()
  local b = buttons(ns)[herb]
  eq(b.layers[1].itemID, 275688)
  ok(b.layers[1].alpha == 1 and b.layers[1].gate.alpha == 1, "the stronger one not lit")
  ok((b.layers[1].gate.level or 0) > (b.layers[2].gate.level or 0), "the stronger one not on top")
  M.state.healthPct = 1
end)

test("1.1.4: a rune that can never light up takes no place and has no marker; the settings still name it", function()
  local ns = M.load(nil, { bags = { [3385] = 1, [12662] = 1 } })
  M.state.maxMana, M.state.maxHP, M.state.manaPct = 4000, 2000, 0.1
  for _, mode in ipairs({ "fit", "strongest" }) do
    ns.db.pickMode = mode; M.state.time = (M.state.time or 100) + 1; M.tick()
    ok(not buttons(ns)[2].outer.shown, "slot kept: " .. mode)
    ok(not bar(ns).ticks[2][1].front.shown, "marker kept: " .. mode)
    local item, _, _, _, _, hp = ns.GetStatus(2)
    eq(item and item.id, 12662); ok(hp >= 1)
  end
  M.state.maxHP = 5000; M.tick()
  ok(buttons(ns)[2].outer.shown, "rune missing with enough health")
end)

test("1.1.4: five kinds of potions: the smallest one still lights up", function()
  local ns = M.load(nil, { bags = { [13444] = 1, [13443] = 1, [6149] = 1, [3827] = 1, [3385] = 1 } })
  M.state.maxMana, M.state.manaPct = 5000, 1 - 400 / 5000; M.tick()
  local vis, l = slotVisible(ns, 1)
  eq(vis and l.itemID, 3385)
end)

test("1.1.4: 'Strongest only' takes the item with the most mana that is ready, the sleep potion last", function()
  local ns = M.load({ pickMode = "strongest", disabled = { [20002] = false } },
    { bags = { [17351] = 1, [13443] = 1, [20002] = 1 } })
  M.state.instance = "pvp"
  M.state.maxMana, M.state.manaPct = 5000, 0.1; M.tick()
  local vis, l = slotVisible(ns, 1)
  eq(vis and l.itemID, 13443, "not the strongest")
  M.state.cooldowns[13443] = { 90, 120 }; M.tick()
  vis, l = slotVisible(ns, 1)
  eq(vis and l.itemID, 17351, "a ready one hidden by a cooling one")
  -- a small own item does not beat a bigger potion
  M.state.cooldowns, M.state.time = {}, 300; ns.AddCustom(3385, 200, "potion"); M.state.bags[3385] = 1; M.tick()
  vis, l = slotVisible(ns, 1)
  eq(vis and l.itemID, 13443, "the small own item wins")
  M.state.instance, M.state.time = "none", nil
end)

test("1.1.4: equal amounts: the free item goes before the one that costs health", function()
  local ns = M.load(nil, { bags = { [13443] = 1, [20520] = 1 } })
  ns.AddCustom(20520, 1500, "potion")
  M.state.maxMana, M.state.maxHP, M.state.manaPct, M.state.healthPct = 5000, 5000, 0.3, 0.2
  for _, mode in ipairs({ "fit", "strongest" }) do
    ns.db.pickMode = mode; M.state.time = (M.state.time or 100) + 1; M.tick()
    local vis, l = slotVisible(ns, 1)
    eq(vis and l.itemID, 13443, mode)
  end
  M.state.time, M.state.healthPct = nil, 1
end)

test("1.1.4: two items nearly ready: one grey icon at a time, each flashes once when it is ready", function()
  local ns = M.load(nil, { bags = { [275688] = 1, [11952] = 1 } })
  local herb
  for i, g in ipairs(ns.GROUPS) do if g.key == "herb" then herb = i end end
  local b, flashes = buttons(ns)[herb], {}
  for _, l in ipairs(b.layers) do
    l.flashAG.Play = function() flashes[#flashes + 1] = l.itemID end
  end
  M.state.maxMana, M.state.maxHP, M.state.manaPct, M.state.time = 5000, 4000, 0.1, 1000
  M.state.cooldowns = { [275688] = { 884, 120 }, [11952] = { 882, 120 } } -- 4 s and 2 s left
  M.tick()
  local vis, l = slotVisible(ns, herb) -- an error when two are lit
  eq(vis and l.itemID, 275688)
  M.state.time = 1003; M.tick()
  vis, l = slotVisible(ns, herb)
  eq(vis and l.itemID, 11952); eq(table.concat(flashes, " "), "11952")
  M.state.time = 1005; M.tick(); M.tick()
  eq(table.concat(flashes, " "), "11952 275688")
  M.state.time, M.state.cooldowns = nil, {}
end)

test("1.1.4: 'Strongest only' with nothing ready: the one that is nearly ready counts down", function()
  local ns = M.load({ pickMode = "strongest" })
  C_Item.IsEquippedItem = function(id) return id == 18371 or id == 11819 end
  local gear
  for i, g in ipairs(ns.GROUPS) do if g.key == "gear" then gear = i end end
  M.state.maxMana, M.state.manaPct, M.state.time = 5000, 0.1, 1000
  M.state.cooldowns = { [18371] = { 940, 120 }, [11819] = { 884, 120 } }; M.tick()
  local vis, l = slotVisible(ns, gear)
  eq(vis and l.itemID, 11819)
  M.state.time, M.state.cooldowns = nil, {}
end)

test("1.1.4: a rune that can never light up does not stand in the way of an item that can", function()
  -- need exactly 100 %: 2375 of 2500 plus the 5 % reserve
  local ns = M.load({ pickMode = "strongest", runeMargin = 0 }, { bags = { [13443] = 1, [20520] = 1 } })
  ns.db.runeMargin = 0
  ns.AddCustom(20520, 1800, "potion")
  M.state.maxMana, M.state.maxHP, M.state.manaPct = 5000, 2500, 0.1; M.tick()
  local vis, l = slotVisible(ns, 1)
  eq(vis and l.itemID, 13443)
  ok(ns.NeverLights({ hpCost = 2500 }), "exactly the whole health")
end)

test("1.1.4: the first-day note does not ask for a potion that is carried but switched off", function()
  local ns = M.load(nil, { bags = { [12190] = 5 }, level = 10, minLevel = { [12190] = 35 } })
  eq(ns.CarriedAside(1), "off"); eq(ns.CarriedAside(2), nil)
end)

-- the status line of a group in the settings
local function statusOf(ns, i)
  local rows = M.upvalue(ns.RefreshOptions, "groupRows")
  ns.ToggleOptions(true)
  rows = M.upvalue(ns.RefreshOptions, "groupRows")
  for _, r in ipairs(rows) do if r.i == i then return r.st.text end end
end

test("1.1.4: status: an item bigger than the whole mana, switched-off and battleground items", function()
  local ns = M.load(nil, { bags = { [2455] = 3 } })
  M.state.maxMana = 150; M.tick()
  ok(statusOf(ns, 1):find(ns.L.stTooBig:format("Item2455", 3), 1, true), "too big: " .. statusOf(ns, 1))
  M.state.maxMana = 1000; ns.RefreshOptions()
  ok(statusOf(ns, 1):find("ff66ff66", 1, true), "fits: " .. statusOf(ns, 1))
  ns.SetItemEnabled(2455, false); ns.RefreshOptions()
  ok(statusOf(ns, 1):find(ns.L.stOff, 1, true), "switched off: " .. statusOf(ns, 1))
  M.state.bags = { [17352] = 5 }; ns.RefreshOptions()
  ok(statusOf(ns, 1):find(ns.L.stPvp, 1, true), "battlegrounds: " .. statusOf(ns, 1))
  M.state.bags = {}; ns.RefreshOptions()
  ok(statusOf(ns, 1):find(ns.L.stNone, 1, true), "nothing: " .. statusOf(ns, 1))
end)

test("1.1.4: \"Drink\" comes back a few seconds after one failed reading", function()
  local ns = M.load({ drinkHint = true, fadeAlpha = 1 }, { bags = POT })
  regenApis(10, 0)
  M.state.time, M.state.manaPct = 100, 0.2; M.tick()
  ok(bar(ns).drink.shown and bar(ns).drink.alpha == 1, "hint not shown")
  M.state.powerFails = true; M.state.time = 101; M.tick()
  ok(not bar(ns).drink.shown, "hint shown without a reading")
  M.state.powerFails = false; M.state.time = 107; M.tick(); M.tick()
  ok(bar(ns).drink.shown, "hint gone for good")
  M.state.time, M.state.manaPct = nil, 1
  noRegenApis()
end)

test("1.1.4: /fmf selftest: refuses without mana or while dead; every step has the bar, icons and texts on", function()
  local ns = M.load({ showBar = false, onlyCombat = true, showSolo = false }, { bags = POT })
  local function run() M.printed = {}; SlashCmdList.FULLMANAFOREVER("selftest"); return table.concat(M.printed, "\n") end
  M.state.dead = true
  local out = run()
  ok(out:find(ns.L.selfNoMana, 1, true) and not out:find("Self-test done", 1, true), out)
  M.state.dead = false; M.state.maxMana = 0
  out = run()
  ok(out:find(ns.L.selfNoMana, 1, true) and not out:find("Self-test done", 1, true), out)
  M.state.maxMana = 1000
  local b, seen = bar(ns), 0
  local real = b.costDark.SetShown
  b.costDark.SetShown = function(self, v) seen = seen + 1 return real(self, v) end
  out = run()
  ok(out:find("No errors", 1, true), out)
  ok(seen > 50, "the bar was hidden in most steps: " .. seen)
  eq(ns.db.showBar, false); eq(ns.db.onlyCombat, true); eq(ns.db.showSolo, false)
end)

test("1.1.4: /fmf selftest: the settings close; opened again, unlock or reset end it first", function()
  local ns = M.load(nil, { bags = POT })
  local realAfter, queue = C_Timer.After, nil
  C_Timer.After = function(_, f) queue = f end
  ns.ToggleOptions(true)
  local win = M.upvalue(ns.RefreshOptions, "win")
  for _, act in ipairs({ function() ns.ToggleOptions(true) end, function() SlashCmdList.FULLMANAFOREVER("reset size") end,
    function() SlashCmdList.FULLMANAFOREVER("unlock"); ns.db.locked = true end }) do
    SlashCmdList.FULLMANAFOREVER("selftest")
    ok(ns.db.selftestBackup, "not running"); ok(not win:IsShown(), "settings still open")
    act()
    eq(ns.db.selftestBackup, nil, "still running")
  end
  -- an own profile made during the run holds no test values
  SlashCmdList.FULLMANAFOREVER("selftest"); queue()
  ns.Profiles.Use("own")
  eq(ns.db.selftestBackup, nil, "the backup was copied")
  eq(ns.db.onlyCombat, false, "a test value was copied")
  C_Timer.After = realAfter
end)

test("1.1.4: /fmf reset with a word it does not know resets nothing", function()
  local ns = M.load({ textPoints = { regen = { 5, 5 } } })
  for _, w in ipairs({ "sizes", "profile", "help" }) do
    M.printed = {}; SlashCmdList.FULLMANAFOREVER("reset " .. w)
    ok(ns.db.textPoints.regen, "position reset by: " .. w)
    ok(table.concat(M.printed, "\n"):find("/fmf", 1, true), "no help")
  end
  SlashCmdList.FULLMANAFOREVER("reset"); eq(ns.db.textPoints.regen, nil)
end)

test("1.1.4: the fade value fits its field in every language", function()
  for _, loc in ipairs({ "enUS", "deDE", "ruRU", "esES", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local ns = M.load(nil, { locale = loc })
    local _, n = ns.L.cdShowOff:gsub("[%z\1-\127\194-\244][\128-\191]*", "")
    ok(n <= 9, loc .. ": " .. ns.L.cdShowOff)
  end
end)
