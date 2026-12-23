local M, test, eq, ok = T.M, T.test, T.eq, T.ok

-- what a release must not lose: saved settings, one lit potion per slot, the health check

local function buttons(ns) return M.upvalue(ns.Layout, "buttons") end
local function bar(ns) return M.upvalue(ns.PositionBar, "bar") end
local function read(path)
  local h = assert(io.open(M.ROOT .. path, "rb"))
  local s = h:read("*a"); h:close()
  return s
end
local function litLayers(b)
  local lit = {}
  if b.outer.shown then
    for _, l in ipairs(b.layers) do if l.shown and l.alpha == 1 and l.gate.alpha == 1 then lit[#lit + 1] = l end end
  end
  return lit
end
local function slash(s) SlashCmdList.FULLMANAFOREVER(s) end

test("release: TOC, code and changelog have one version; saved variables, menu and sounds exist", function()
  local ns = M.load()
  local toc = read("FullManaForever.toc")
  eq(toc:match("## Version: (%S+)"), ns.VERSION, "TOC version")
  eq(read("CHANGELOG.md"):match("%*%*Full Mana Forever (%d[%d%.]*)%*%*"), ns.VERSION, "newest changelog entry")
  eq(toc:match("## SavedVariables: ([^\r\n]+)"), "FullManaForeverDB, FullManaForeverLog")
  eq(toc:match("## OptionalDeps: ([^\r\n]+)"), "AlmanacForever")
  local n = 0
  for f in toc:gmatch("## AddonCompartmentFunc%w*: (%S+)") do n = n + 1; eq(type(_G[f]), "function", f) end
  ok(n > 0, "no menu function in the TOC")
  for _, k in ipairs({ "drop", "crystal", "glass" }) do
    ns.db.potionSoundKind = k
    M.sounds = {}
    ns.PlayPotionSound()
    local p = M.sounds[1]:match("^Interface\\AddOns\\FullManaForever\\(.+)$")
    ok(p, "path of " .. k)
    read((p:gsub("\\", "/")))
  end
end)

test("release: another addon's loading does not start the settings before ours are read", function()
  M.reset()
  FullManaForeverDB = nil
  local ns = {}
  for line in io.lines(M.ROOT .. "FullManaForever.toc") do
    if line:match("%.lua%s*$") then assert(loadfile(M.ROOT .. line:gsub("%s+$", "")))("FullManaForever", ns) end
  end
  M.Fire("ADDON_LOADED", "OtherAddon")
  eq(FullManaForeverDB, nil)
end)

test("release: no health answer keeps the rune dark", function()
  local ns = M.load(nil, { bags = { [20520] = 1 } })
  M.state.maxHP, M.state.maxMana, M.state.manaPct = 5000, 4000, 0.1
  M.tick()
  eq(buttons(ns)[2].layers[1].gate.alpha, 1)
  _G.UnitHealthPercent = function() error("API changed") end
  M.tick()
  eq(buttons(ns)[2].layers[1].gate.alpha, 0, "rune lit without a health check")
end)

test("release: only the strongest potion that fits is lit, never two (random bags, 2-100 % mana)", function()
  math.randomseed(5)
  for run = 1, 60 do
    local ns = M.load(nil, { bags = {} })
    local pool, amounts, seen = {}, {}, {}
    M.state.maxMana = math.random(300, 9000)
    for _, it in ipairs(ns.GROUPS[1].items) do
      if not it.pvp and not it.defaultOff and not it.same and math.random() < 0.5 then
        M.state.bags[it.id] = 1
        pool[#pool + 1] = it
        if not seen[it.max] then seen[it.max] = true; amounts[#amounts + 1] = it.max end
      end
    end
    table.sort(amounts, function(a, b) return a > b end)
    if run % 2 == 0 then C_CurveUtil.CreateCurve = function() error("no numeric curves") end end
    for pct = 2, 100, 2 do
      M.state.manaPct = pct / 100
      M.tick()
      local miss = M.state.maxMana * (1 - pct / 100)
      local want, edge
      for _, it in ipairs(pool) do
        if it.max <= miss and (not want or it.max > want.max) then want = it end
        if math.abs(it.max - miss) < 1 then edge = true end -- rounding decides here
      end
      local fifth = want and amounts[5] and want.max <= amounts[5] -- the slot holds four strengths
      if not edge and not fifth then
        local lit = litLayers(buttons(ns)[1])
        local where = ("run %d, %d %% of %d"):format(run, pct, M.state.maxMana)
        eq(#lit, want and 1 or 0, "icons lit, " .. where)
        if want then
          local got
          for _, it in ipairs(ns.GROUPS[1].items) do if it.id == lit[1].itemID then got = it end end
          eq(got.max, want.max, "wrong potion, " .. where)
        end
      end
    end
  end
end)

test("texts: no '|' that the chat would take for a colour code", function()
  for _, loc in ipairs({ "enUS", "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local L = M.load(nil, { locale = loc }).L
    for k in pairs(M.load(nil).L) do
      local v = L[k]
      if type(v) == "string" then
        local s = v:gsub("|c%x%x%x%x%x%x%x%x(.-)|r", "%1"):gsub("||", "")
        ok(not s:find("|[%w]"), loc .. " " .. k .. ": " .. v)
      end
    end
  end
end)

test("unlocking in a fight, or a profile with an unlocked frame: locked again at the next update", function()
  local ns = M.load(nil, { bags = { [3385] = 2 } })
  M.state.manaPct = 1
  M.state.combat = true
  M.Fire("PLAYER_REGEN_DISABLED"); M.tick()
  M.chat = M.chat or {}
  slash("unlock")
  eq(ns.db.locked, false)
  M.tick()
  eq(ns.db.locked, true, "still unlocked in the fight")
  M.tick()
  eq(#litLayers(buttons(ns)[1]), 0, "potion lit at full mana")
  -- an own profile saved unlocked, switched to in the fight
  M.state.combat = false
  ns.Profiles.Use("own"); slash("unlock"); ns.Profiles.Use("shared"); M.tick()
  M.state.combat = true
  ns.Profiles.Use("own"); M.tick()
  eq(ns.db.locked, true, "unlocked profile stays unlocked in the fight")
  -- out of a fight it stays as the player left it
  M.state.combat = false
  slash("unlock"); M.tick()
  eq(ns.db.locked, false)
  eq(#M.warnings(), 0, table.concat(M.warnings(), "|"))
end)

test("a frame, bar or text being dragged when the fight or /fmf lock locks it is dropped where it is", function()
  for _, how in ipairs({ "fight", "lock" }) do
    for _, what in ipairs({ "manaBox", "fsrBox", "regenBox", "bar", "anchor" }) do
      local ns = M.load({ profiles = { Shared = { textFree = true, barFree = what == "bar" } } })
      slash("unlock"); M.tick()
      local f = what == "bar" and bar(ns) or what == "anchor" and FullManaForeverAnchor or bar(ns)[what]
      local moving, mouse = false, true
      f.StartMoving = function() moving = true end
      f.StopMovingOrSizing = function() ok(mouse, "stopped after the mouse was switched off"); moving = false end
      f.EnableMouse = function(_, on) mouse = on end
      f.scripts.OnDragStart(f)
      ok(moving)
      f.GetCenter = function() return 321, 123 end
      if how == "fight" then M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED") else slash("lock") end
      eq(moving, false, what .. " sticks to the cursor, " .. how)
      eq(ns.dragged, nil)
      if what:find("Box") then
        local key = what:gsub("Box", "")
        eq(ns.db.textPoints[key][1], 321 * (ns.Plain(f:GetScale()) or 1), "place not saved: " .. what)
        local n = 0
        for _ in pairs(ns.db.textPoints) do n = n + 1 end
        eq(n, 1, "a text nobody dragged got its own place")
      end
      M.tick()
      eq(#M.warnings(), 0, table.concat(M.warnings(), "|"))
      M.state.combat = false
    end
  end
end)

test("a profile switch or a bar put back in mid-drag lets go too, the place stays in the old profile", function()
  local ns = M.load({ profiles = { Shared = { textFree = true } } })
  ns.Profiles.Use("own"); ns.db.textFree = false; ns.Profiles.Use("shared")
  slash("unlock"); M.tick()
  local f, moving = bar(ns).manaBox, false
  f.StartMoving = function() moving = true end
  f.StopMovingOrSizing = function() moving = false end
  f.GetCenter = function() return 321, 123 end
  f.scripts.OnDragStart(f)
  ns.Profiles.Use("own")
  eq(moving, false, "sticks after a profile switch"); eq(ns.dragged, nil)
  eq(next(ns.db.textPoints or {}), nil, "place saved in the new profile")
  eq(FullManaForeverDB.profiles.Shared.textPoints.mana[1], 321)
  for _, how in ipairs({ "lock", "release" }) do
    ns = M.load({ profiles = { Shared = { barFree = true } } })
    slash("unlock"); M.tick()
    local b = bar(ns)
    b.StartMoving = function() moving = true end
    b.StopMovingOrSizing = function() moving = false end
    b.scripts.OnDragStart(b)
    ns.db.barFree = false
    if how == "lock" then slash("lock") else b.scripts.OnDragStop(b) end
    eq(moving, false, "bar sticks, " .. how); eq(ns.dragged, nil)
  end
  -- the other way: the whole frame dragged by its bar, then the bar gets its own place
  ns = M.load(nil)
  slash("unlock"); M.tick()
  FullManaForeverAnchor.StartMoving = function() moving = true end
  FullManaForeverAnchor.StopMovingOrSizing = function() moving = false end
  local b = bar(ns)
  b.scripts.OnDragStart(b); ok(moving)
  ns.db.barFree = true
  b.scripts.OnDragStop(b)
  eq(moving, false, "frame sticks"); eq(ns.dragged, nil); eq(ns.db.barPoint, nil)
end)

test("/fmf scale ends with the next loading, also one saved by an older version", function()
  local ns = M.load({ scale100 = true }, { bags = { [3385] = 2 } })
  eq(ns.acct.scale100, nil, "old value kept")
  M.state.manaPct = 1; M.tick()
  eq(#litLayers(buttons(ns)[1]), 0, "potion lit at full mana")
  slash("scale")
  eq(ns.scale100, true)
  eq(ns.acct.scale100, nil, "saved")
  ns = M.load(ns.acct, { bags = { [3385] = 2 } })
  M.state.manaPct = 1; M.tick()
  eq(#litLayers(buttons(ns)[1]), 0, "potion lit at full mana after a reload")
end)

test("intro: /fmf and unlocking on a warrior leave the note for a character with mana", function()
  local ns = M.load(nil)
  M.state.maxMana = 0
  ns.ToggleOptions(true)
  slash("unlock"); slash("lock"); M.tick()
  eq(ns.acct.intro.tagSecs, 0, "the warrior used up the note")
  slash("unlock"); M.tick() -- and logs out like this
  ns = M.load(ns.acct); M.tick()
  eq(ns.acct.intro.tagSecs, 0, "the unlocked frame of the warrior ended the note")
  ns.db.locked = true; ns.ApplyLock(); M.tick()
  ok(bar(ns).tag.shown, "no note for the priest")
  ns.ToggleOptions(true); M.tick()
  eq(ns.acct.intro.tagSecs, nil, "the settings did not end the note")
end)

test("/fmf intro says 'now' only when the note can show", function()
  local ns = M.load(nil)
  local said
  ns.Print = function(s) said = s end
  M.tick(); slash("intro")
  ok(said:find("shows now", 1, true), said)
  ns.db.locked = false; slash("intro")
  ok(not said:find("shows now", 1, true), said)
  ns.db.locked = true; ns.db.showSolo = false; M.tick(); slash("intro")
  ok(not said:find("shows now", 1, true), "hidden bar: " .. said)
end)
