local M, test, eq, ok = T.M, T.test, T.eq, T.ok

local function loadStrings()
  M.reset()
  local ns = {}
  assert(loadfile(M.ROOT .. "Locale.lua"))("FullManaForever", ns)
  local strings = M.upvalue(ns.SetLanguage, "strings") or M.upvalue(M.upvalue(ns.SetLanguage, "Resolve"), "strings")
  return ns, strings
end

-- every format specifier, also with flags (% d, %-5s) and other letters (%i, %x); "%%" is a
-- plain percent sign and is skipped (0.9.2: the old pattern only saw %s %d %f)
local function placeholders(str)
  local out = {}
  for p in str:gsub("%%%%", ""):gmatch("%%[-+ #0]*%d*%.?%d*%a") do out[#out + 1] = p end
  return table.concat(out, " ")
end

test("every language has exactly the English keys and placeholders", function()
  local _, strings = loadStrings()
  local en = strings.enUS
  for lang, t in pairs(strings) do
    if lang ~= "esMX" then
      for k, v in pairs(en) do
        ok(rawget(t, k), lang .. " misses " .. k)
        eq(placeholders(rawget(t, k)), placeholders(v), lang .. "." .. k .. " placeholders")
      end
      for k in pairs(t) do ok(en[k], lang .. " has extra key " .. k) end
    else
      -- esMX keeps only its own words (the rest falls back to esES): those must still match
      for k, v in pairs(t) do
        ok(en[k], "esMX has extra key " .. k)
        if en[k] then eq(placeholders(v), placeholders(en[k]), "esMX." .. k .. " placeholders") end
      end
    end
  end
end)

test("every key used in the code exists, and every key is used", function()
  local _, strings = loadStrings()
  local en = strings.enUS
  local code = ""
  for _, f in ipairs({ "Core.lua", "Options.lua", "Library.lua", "Regen.lua", "Diag.lua" }) do
    local h = assert(io.open(M.ROOT .. f)); code = code .. h:read("*a"); h:close()
  end
  for k in code:gmatch("L%.([%a_][%w_]*)") do ok(en[k], "missing key " .. k) end
  -- keys built at runtime
  local dynamic = { grp_ = true, col_ = true, strat = true, show = true, tipGrp_ = true }
  for k in pairs(en) do
    local used = code:find("L%." .. k .. "[^%w_]") or code:find('"' .. k .. '"')
    if not used then
      for prefix in pairs(dynamic) do if k:sub(1, #prefix) == prefix then used = true end end
    end
    ok(used, "unused key " .. k)
  end
end)

-- 1.1.2: item and spell names in the tooltips are {tokens}, filled with the game's names
local function tokens(str)
  local t = {}
  for k in str:gmatch("{(%w+)}") do t[#t + 1] = k end
  table.sort(t)
  return table.concat(t, " ")
end

test("1.1.2: every language has the same {name} tokens per key, and every token is known", function()
  local ns, strings = loadStrings()
  local en = strings.enUS
  for lang, t in pairs(strings) do
    for k, v in pairs(t) do
      if en[k] then eq(tokens(v), tokens(en[k]), lang .. "." .. k .. " tokens") end
      for key in v:gmatch("{(%w+)}") do ok(ns.NAMES[key], lang .. "." .. k .. ": unknown token {" .. key .. "}") end
    end
  end
  -- no English name of a token is left written out in an English text the player still sees
  for k, v in pairs(en) do
    if not k:match("^news") then
      for key, n in pairs(ns.NAMES) do ok(not v:find(n.en, 1, true), "enUS." .. k .. " writes out " .. n.en .. " instead of {" .. key .. "}") end
    end
  end
  local used = {}
  for _, v in pairs(en) do for key in v:gmatch("{(%w+)}") do used[key] = true end end
  for key in pairs(ns.NAMES) do ok(used[key], "token {" .. key .. "} used nowhere") end
end)

test("1.1.2: names come from the game by ID, English only when the game gives none or a secret", function()
  local ns = loadStrings()
  local secret = setmetatable({}, {})
  _G.issecretvalue = function(v) return v == secret end
  _G.C_Spell = { GetSpellName = function(id) if id == 1454 then return "Aderlass" elseif id == 12051 then return secret end end }
  _G.C_Item = { GetItemNameByID = function(id) if id == 275688 then return "Energierecycler" end end }
  eq(ns.FillNames("{lifetap}, {evocation}, {recycler}, {darkrune}, {nope}"),
    "Aderlass, Evocation, Energierecycler, Dark Rune, {nope}")
  _G.C_Spell = { GetSpellName = function() error("API changed") end }
  eq(ns.FillNames("{lifetap}"), "Life Tap", "an error in the game's call is not caught")
  local asked = {}
  _G.C_Item = { RequestLoadItemDataByID = function(id) asked[id] = true end }
  _G.C_Spell = { RequestLoadSpellData = function(id) asked[id] = true end }
  ns.RequestNames()
  for _, n in pairs(ns.NAMES) do ok(asked[n.item or n.spell], "not asked for " .. n.en) end
  _G.C_Spell, _G.C_Item, _G.issecretvalue = nil, nil, nil
end)
