local M, test, eq, ok = T.M, T.test, T.eq, T.ok
local function buttons(ns) return M.upvalue(ns.Layout, "buttons") end
local function click(b) b.scripts.OnClick(b) end

test("profiles: settings of before 0.8.3 become Shared, account things stay outside", function()
  local saved = { dbVersion = 8, iconSize = 60, language = "ruRU", debug = true,
    custom = { { id = 12345, max = 500, group = "potion" } }, disabled = { [3385] = true } }
  local ns = M.load(saved, { class = "PRIEST", level = 20 })
  local shared = saved.profiles.Shared
  eq(shared.iconSize, 60, "size not moved into Shared")
  eq(saved.iconSize, nil, "size left in the account part")
  eq(shared.disabled[3385], true, "switched-off items are per profile")
  eq(saved.language, "ruRU"); eq(saved.debug, true); eq(#saved.custom, 1, "own items moved")
  eq(shared.language, nil, "language copied into the profile")
  eq(ns.db, shared, "character does not use Shared")
  local me = saved.chars["Kesa-Forever"]
  eq(me.profile, "Shared"); eq(me.class, "PRIEST"); eq(me.level, 20); eq(me.seen, 1000000)
end)

test("profiles: an own profile starts as a copy of Shared and is kept when switching back", function()
  local saved = { dbVersion = 8, iconSize = 60 }
  local ns = M.load(saved)
  local P = ns.Profiles
  P.Use("own")
  eq(P.IsOwn(), true)
  eq(ns.db.iconSize, 60, "own profile is no copy of Shared")
  ok(ns.db ~= saved.profiles.Shared, "own profile is Shared itself")
  ns.db.iconSize = 80
  ns.SetItemEnabled(3385, false)
  P.Use("shared")
  eq(ns.db.iconSize, 60, "Shared changed with the own profile")
  ok(ns.IsItemEnabled({ id = 3385 }), "switched-off item leaks into Shared")
  P.Use("own")
  eq(ns.db.iconSize, 80, "own profile lost when switching back")
  ok(not ns.IsItemEnabled({ id = 3385 }), "own switched-off item lost")
  -- after a reload the character is still on its own profile
  ns = M.load(saved)
  eq(ns.db.iconSize, 80, "own profile not used after a reload")
end)

test("profiles: a switch is applied at once (sizes, position, layout)", function()
  local saved = { dbVersion = 8, iconSize = 44 }
  local ns = M.load(saved)
  local b = buttons(ns)[1]
  eq(b.outer.w, 44)
  ns.Profiles.Use("own")
  ns.db.iconSize = 64
  ns.db.point = { "TOPLEFT", "UIParent", "BOTTOMLEFT", 300, 500 }
  ns.Profiles.Use("shared")
  ns.Profiles.Use("own")
  eq(b.outer.w, 64, "icons keep the old size after a switch")
  local anchor = _G.FullManaForeverAnchor
  eq(anchor.points[1][4], 300, "frame not moved to the profile's position")
  eq(anchor.points[1][5], 500)
end)

test("profiles: another character copies, the copy can be undone; reset and delete", function()
  local saved = { dbVersion = 8, iconSize = 60 }
  local ns = M.load(saved, { class = "MAGE", level = 30 })
  ns.Profiles.Use("own")
  ns.db.iconSize = 80
  -- an alt logs in: it starts on Shared and sees Kesa
  ns = M.load(saved, { name = "Alt", class = "DRUID", level = 12, now = 1000000 + 3 * 86400 })
  local P = ns.Profiles
  eq(P.IsOwn(), false, "a new character does not start on Shared")
  eq(ns.db.iconSize, 60)
  local others = P.Others()
  eq(#others, 1); eq(others[1].name, "Kesa"); eq(others[1].class, "MAGE"); eq(others[1].level, 30)
  ok(P.CopyFrom("Kesa-Forever"))
  eq(P.IsOwn(), true); eq(ns.db.iconSize, 80, "not copied")
  ns.db.iconSize = 90
  eq(saved.profiles["Kesa-Forever"].iconSize, 80, "the copy is shared with the original")
  ok(P.Undo())
  eq(P.IsOwn(), false, "undo did not go back to Shared"); eq(ns.db.iconSize, 60)
  eq(saved.profiles["Alt-Forever"], nil, "undo kept the copied profile")
  eq(P.Undo(), false, "a second undo")
  -- reset of the own profile leaves Shared alone
  P.Use("own"); ns.db.iconSize = 70
  P.Reset()
  eq(ns.db.iconSize, 48, "reset did not bring the default back")
  eq(saved.profiles.Shared.iconSize, 60, "reset changed Shared")
  P.Undo()
  eq(ns.db.iconSize, 70, "reset not undone")
  -- delete Kesa's profile: Kesa disappears from the list, undo brings it back
  ok(P.Delete("Kesa-Forever"))
  eq(#P.Others(), 0)
  eq(P.Delete("Alt-Forever"), false, "own profile in use deleted")
  P.Undo()
  eq(#P.Others(), 1, "delete not undone")
end)

test("profiles: /fmf profile switches, copies by name and undoes", function()
  local saved = { dbVersion = 8 }
  local ns = M.load(saved)
  SlashCmdList.FULLMANAFOREVER("profile own")
  ns.db.iconSize = 80
  ns = M.load(saved, { name = "Alt" })
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("profile")
  local out = table.concat(M.printed, "\n")
  ok(out:find(ns.L.profShared, 1, true) and out:find("Kesa", 1, true), "status line: " .. out)
  SlashCmdList.FULLMANAFOREVER("profile copy KESA")
  eq(ns.db.iconSize, 80, "copy by name")
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("profile copy nobody")
  ok(table.concat(M.printed):find("nobody", 1, true), "unknown name not reported")
  SlashCmdList.FULLMANAFOREVER("profile undo")
  eq(ns.Profiles.IsOwn(), false)
  SlashCmdList.FULLMANAFOREVER("profile own")
  eq(ns.Profiles.IsOwn(), true)
  SlashCmdList.FULLMANAFOREVER("profile shared")
  eq(ns.Profiles.IsOwn(), false)
end)

test("profiles: the settings window switches the profile and shows its values", function()
  local saved = { dbVersion = 8, iconSize = 60 }
  local ns = M.load(saved)
  ns.Profiles.Use("own")
  ns.db.iconSize = 80
  ns.Profiles.Use("shared")
  ns.ToggleOptions(true)
  local function find()
    local prof, size
    for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
      if w.entries and w.entries[1].value == "shared" then prof = w end
      if w.minus and w.label and w.label.text == ns.L.optSize .. ":" then size = w end
    end
    return prof, size
  end
  local prof, size = find()
  eq(prof.text, ns.L.profShared); eq(size.value.text, "60")
  prof.Select("own")
  ok(_G.FullManaForeverOptions:IsShown(), "window closed by the switch")
  prof, size = find()
  eq(prof.text, ns.L.profOwn); eq(size.value.text, "80", "window shows the old profile")
end)

test("profiles window: lists other characters, copy and delete ask first, undo", function()
  local saved = { dbVersion = 8 }
  local ns = M.load(saved, { class = "MAGE", level = 30 })
  ns.Profiles.Use("own"); ns.db.iconSize = 80
  ns = M.load(saved, { name = "Alt", now = 1000000 + 2 * 86400 })
  _G.RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" } }
  ns.ToggleProfiles(true)
  local pwin = _G.FullManaForeverProfiles
  -- find the row of Kesa by its text
  local row
  for _, f in ipairs(M.all) do
    if f.kind == "FontString" and type(f.text) == "string" and f.text:find("Kesa", 1, true) then row = f.parent end
  end
  ok(row, "Kesa not listed")
  ok(row.name.text:find("ff3fc7eb", 1, true), "no class colour: " .. row.name.text)
  ok(row.info.text:find("30", 1, true) and row.info.text:find(ns.L.seenDays:format(2), 1, true), "info: " .. row.info.text)
  click(row.copy)
  ok(pwin.confirm.shown, "copy without asking")
  eq(ns.Profiles.IsOwn(), false, "copied before the answer")
  click(pwin.no)
  eq(ns.Profiles.IsOwn(), false)
  click(row.copy); click(pwin.yes)
  eq(ns.Profiles.IsOwn(), true); eq(ns.db.iconSize, 80)
  -- now Shared can be copied too (first row, no delete), Kesa is the second
  local rowsList = M.upvalue(M.upvalue(ns.ToggleProfiles, "RefreshProfiles"), "rows")
  ok(rowsList[1].name.text:find(ns.L.profShared, 1, true) and not rowsList[1].del.shown, "no Shared row first")
  local kesa = rowsList[2]
  ok(kesa.name.text:find("Kesa", 1, true), "Kesa not second")
  click(kesa.del); click(pwin.yes)
  eq(#ns.Profiles.Others(), 0, "not deleted")
  ok(not kesa.shown, "deleted character still listed")
end)

test("profiles window: every button has a tooltip", function()
  local saved = { dbVersion = 8 }
  local ns = M.load(saved)
  ns.Profiles.Use("own")
  ns = M.load(saved, { name = "Alt" })
  ns.ToggleProfiles(true)
  local pwin = _G.FullManaForeverProfiles
  local n = 0
  for _, f in ipairs(M.all) do
    if f.kind == "Button" then
      local p, inWin = f.parent, false
      while p do if p == pwin then inWin = true end p = p.parent end
      if inWin then
        n = n + 1
        -- "Yes" gets the tooltip of the question it answers when it is asked
        if f ~= pwin.yes then ok(f.scripts.OnEnter, "no tooltip on " .. tostring(f.text)) end
      end
    end
  end
  ok(n >= 6, "buttons found: " .. n)
end)

test("windows: opening a window again brings it to the front; a copy keeps the profiles window on top", function()
  local saved = { dbVersion = 8 }
  local ns = M.load(saved)
  ns.Profiles.Use("own")
  ns = M.load(saved, { name = "Alt" })
  ns.ToggleOptions(true)
  ns.ToggleProfiles(true)
  ns.ToggleLibrary(true)
  local pwin, lib = _G.FullManaForeverProfiles, _G.FullManaForeverItems
  local p0, l0 = pwin.raised or 0, lib.raised or 0
  ns.ToggleProfiles(true); ns.ToggleLibrary(true)
  ok((pwin.raised or 0) > p0, "profiles window not raised when opened again")
  ok((lib.raised or 0) > l0, "item list not raised when opened again")
  local rows = M.upvalue(M.upvalue(ns.ToggleProfiles, "RefreshProfiles"), "rows")
  local p1 = pwin.raised
  rows[1].copy.scripts.OnClick(rows[1].copy); pwin.yes.scripts.OnClick(pwin.yes)
  eq(ns.Profiles.IsOwn(), true)
  ok(pwin.raised > p1, "profiles window left behind the rebuilt settings window")
end)

test("Esc closes the profiles window, then the settings, even when the game closes none of them", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  ns.ToggleProfiles(true)
  ok(M.hooks.CloseSpecialWindows, "no Esc hook")
  M.hooks.CloseSpecialWindows() -- the game itself closed nothing
  ok(not _G.FullManaForeverProfiles:IsShown(), "profiles window stays open on Esc")
  ok(_G.FullManaForeverOptions:IsShown(), "first Esc closed the settings too")
  M.state.time = 101
  M.hooks.CloseSpecialWindows()
  ok(not _G.FullManaForeverOptions:IsShown(), "settings window stays open on the second Esc")
end)

test("Esc: a window that dropped out of the game's Esc list, or whose name points elsewhere, is put back when it opens", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  ns.ToggleLibrary(true)
  local lib = _G.FullManaForeverItems
  ns.ToggleLibrary()
  _G.FullManaForeverItems = {} -- an old frame under the name
  for i = #UISpecialFrames, 1, -1 do
    if UISpecialFrames[i] == "FullManaForeverItems" then table.remove(UISpecialFrames, i) end
  end
  ns.ToggleLibrary(true)
  eq(_G.FullManaForeverItems, lib, "name not put back on the open list")
  local listed = false
  for _, n in ipairs(UISpecialFrames) do if n == "FullManaForeverItems" then listed = true end end
  ok(listed, "list not back in the game's Esc list")
end)

test("popups: over the settings, settings dimmed; Esc closes one window per press", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local win = FullManaForeverOptions
  ok(not win.shade.shown, "dimmed without a popup")
  ns.ToggleProfiles(true)
  local pwin = FullManaForeverProfiles
  ok(win.shade.shown, "settings not dimmed under the profiles window")
  eq(pwin.points[1][2], win, "profiles window not centred on the settings")
  -- Esc as the game does it: every listed window is hidden, then the hook runs
  local function Esc()
    for _, name in ipairs(UISpecialFrames) do
      local f = _G[name]
      if f and f:IsShown() then f:Hide() end
    end
    M.hooks.CloseSpecialWindows()
  end
  Esc()
  ok(not pwin:IsShown(), "profiles window still open")
  ok(win:IsShown(), "first Esc closed the settings too")
  ok(not win.shade.shown, "settings still dimmed")
  M.state.time = 101 -- the next key press comes later
  Esc()
  ok(not win:IsShown(), "second Esc did not close the settings")
  -- the item list on its own: a normal window, nothing dimmed
  ns.ToggleLibrary(true)
  ok(FullManaForeverItems:IsShown())
  ok(not win.shade.shown)
end)

test("profiles: undo of a delete brings the profile back and keeps later changes", function()
  local saved = { dbVersion = 8 }
  local ns = M.load(saved, { class = "MAGE", level = 30 })
  ns.Profiles.Use("own"); ns.db.iconSize = 80
  ns = M.load(saved, { name = "Alt" })
  local P = ns.Profiles
  ok(P.Delete("Kesa-Forever"))
  ns.db.iconSize = 99 -- a change after the delete
  ok(P.Undo())
  eq(#P.Others(), 1, "delete not undone")
  eq(saved.profiles["Kesa-Forever"].iconSize, 80, "deleted profile not restored")
  eq(ns.db.iconSize, 99, "undo took back a later change")
  eq(saved.chars["Kesa-Forever"].class, "MAGE", "character not restored")
end)

test("profiles: a switch with the settings closed builds nothing and does not show them", function()
  local saved = { dbVersion = 8, iconSize = 60 }
  local ns = M.load(saved)
  ns.ToggleOptions(true); ns.ToggleOptions() -- built once, closed
  local win = _G.FullManaForeverOptions
  local shownOnce = false
  win:HookScript("OnShow", function() shownOnce = true end)
  local frames = M.created
  for _ = 1, 5 do ns.Profiles.Use("own"); ns.Profiles.Use("shared") end
  eq(M.created, frames, "frames built for a closed window")
  ok(not shownOnce, "closed settings shown during a switch")
  ns.Profiles.Use("own"); ns.db.iconSize = 80
  ns.ToggleOptions(true)
  local size
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.label.text == ns.L.optSize .. ":" then size = w end
  end
  eq(size.value.text, "80", "settings opened with the old profile")
end)

test("profiles window follows a language change", function()
  local ns = M.load({ dbVersion = 8 })
  ns.ToggleOptions(true)
  ns.ToggleProfiles(true); ns.ToggleProfiles()
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "auto" then w.Select("deDE") end
  end
  ns.ToggleProfiles(true)
  local found
  for _, f in ipairs(M.all) do
    if f.kind == "FontString" and f.text == "Profile" and f.parent == _G.FullManaForeverProfiles then found = true end
  end
  ok(found, "profiles window still in English")
end)

test("profiles: Forever surnames are part of the key; old keys move over with their profile", function()
  -- before 0.8.6 the key was the first name only
  local saved = { dbVersion = 9, profiles = { Shared = {}, ["Kesa-Forever"] = { iconSize = 80 } },
    chars = { ["Kesa-Forever"] = { profile = "Kesa-Forever", class = "PRIEST" } } }
  local ns = M.load(saved, { surname = "Stone" })
  local P = ns.Profiles
  eq(P.Me(), "Kesa Stone-Forever")
  eq(saved.chars["Kesa-Forever"], nil, "old key left behind")
  eq(saved.chars["Kesa Stone-Forever"].profile, "Kesa Stone-Forever", "own profile not kept")
  eq(ns.db.iconSize, 80, "own settings lost by the new key")
  eq(P.MyName(), "Kesa Stone")
  -- another character with the same first name gets its own record
  ns = M.load(saved, { surname = "Moon", class = "MAGE" })
  P = ns.Profiles
  eq(P.Me(), "Kesa Moon-Forever")
  eq(P.IsOwn(), false, "second Kesa took the first one's profile")
  local others = P.Others()
  eq(#others, 1); eq(others[1].name, "Kesa Stone"); eq(others[1].class, "PRIEST")
  eq(P.Find("kesa stone").key, "Kesa Stone-Forever", "full name not found")
  eq(P.Find("kesa").key, "Kesa Stone-Forever", "only Kesa with a profile not found by first name")
  SlashCmdList.FULLMANAFOREVER("profile copy Kesa Stone")
  eq(ns.db.iconSize, 80, "/fmf profile copy with a surname")
  -- two with the same first name: the first name alone is not enough
  saved.profiles["Kesa Reed-Forever"] = {}
  saved.chars["Kesa Reed-Forever"] = { profile = "Kesa Reed-Forever" }
  eq(P.Find("kesa"), nil, "ambiguous first name picked one")
end)

test("Esc after a language change: the item list closes first, then the settings", function()
  local ns = M.load(nil)
  M.keepOldNames = true -- as in game: rebuilt windows do not take over their names by themselves
  ns.ToggleOptions(true)
  ns.ToggleLibrary(true); ns.ToggleLibrary() -- the list was open once before the change
  ns.ToggleProfiles(true); ns.ToggleProfiles()
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "auto" then w.Select("deDE") end
  end
  ns.ToggleLibrary(true)
  local found
  local function Esc() -- the game: hide every listed frame that is shown, then the hook
    found = false
    for _, name in ipairs(UISpecialFrames) do
      local f = _G[name]
      if f and f:IsShown() then f:Hide(); found = true end
    end
    M.hooks.CloseSpecialWindows()
  end
  local win, lib = M.upvalue(ns.ToggleOptions, "win"), M.upvalue(ns.ToggleLibrary, "lib")
  Esc()
  M.keepOldNames = nil
  ok(found, "the game found none of our windows: it would open its menu")
  ok(not lib:IsShown(), "item list still open after Esc")
  ok(win:IsShown(), "first Esc closed the settings")
  M.state.time = 101
  Esc()
  ok(found, "second Esc: the game did not find the settings (its menu would open at once)")
  ok(not win:IsShown(), "second Esc did not close the settings")
end)

test("1.0.2: a profile switch during /fmf selftest puts the first profile back and leaves the other alone", function()
  local ns = M.load({ dbVersion = 8, iconSize = 40 })
  local P = ns.Profiles
  P.Use("own"); ns.db.iconSize = 77; P.Use("shared")
  local queue, realAfter = {}, C_Timer.After
  C_Timer.After = function(_, fn) queue[#queue + 1] = fn end
  SlashCmdList.FULLMANAFOREVER("selftest")
  for _ = 1, 5 do local q = queue; queue = {}; for _, fn in ipairs(q) do fn() end end
  P.Use("own")
  for _ = 1, 500 do
    local q = queue; queue = {}
    for _, fn in ipairs(q) do fn() end
    if #queue == 0 then break end
  end
  C_Timer.After = realAfter
  eq(ns.db.iconSize, 77, "own profile overwritten by the self-test")
  eq(ns.db.selftestBackup, nil)
  P.Use("shared")
  eq(ns.db.iconSize, 40, "Shared not put back"); eq(ns.db.selftestBackup, nil, "backup left in Shared")
end)

-- seen in game, 16 Dec: GetRealmName() answers "" (since about 20 Nov); characters must keep
-- their record and own profile instead of starting again under the realm "?"
test("1.1.0: an empty realm name: a known character keeps its record and own profile", function()
  local R = "TESTREALM1PvP"
  local saved = { dbVersion = 10,
    profiles = { Shared = { iconSize = 48 }, ["Alda Brook-" .. R] = { iconSize = 70 },
      ["Mira Moss-" .. R] = { iconSize = 88 }, ["Mira Moss-?"] = { iconSize = 60 } },
    chars = {
      ["Alda Brook-" .. R] = { profile = "Alda Brook-" .. R, name = "Alda Brook", realm = R, class = "MAGE", level = 9 },
      ["Alda Brook-?"] = { profile = "Shared", name = "Alda Brook", realm = "?", class = "MAGE", level = 10 },
      ["Mira Moss-" .. R] = { profile = "Shared", name = "Mira Moss", realm = R, class = "PRIEST" },
      ["Mira Moss-?"] = { profile = "Shared", name = "Mira Moss", realm = "?", class = "PRIEST" },
    } }
  -- Alda: back on the own profile, the record made meanwhile is merged, the level is current
  local ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "", class = "MAGE", level = 11 })
  local P = ns.Profiles
  eq(P.Me(), "Alda Brook-" .. R, "old record not adopted")
  eq(P.IsOwn(), true, "own profile not back")
  eq(ns.db.iconSize, 70, "own settings not back")
  eq(saved.chars["Alda Brook-?"], nil, "record of the unknown realm left behind")
  eq(saved.chars["Alda Brook-" .. R].level, 11)
  eq(P.MyRealm(), R)
  -- Mira: stays on Shared, both own tables are kept
  ns = M.load(saved, { name = "Mira", surname = "Moss", realm = "", class = "PRIEST" })
  P = ns.Profiles
  eq(P.Me(), "Mira Moss-" .. R); eq(P.IsOwn(), false)
  eq(saved.chars["Mira Moss-?"], nil)
  ok(saved.profiles["Mira Moss-" .. R] and saved.profiles["Mira Moss-?old"], "a profile was deleted")
  eq(saved.profiles["Mira Moss-?"], nil, "a table left where another Mira Moss would find it")
  saved.profiles["Mira Moss-?"], saved.profiles["Mira Moss-?old"] = saved.profiles["Mira Moss-?old"], nil
  -- an own profile chosen meanwhile, while the old record was on Shared, is kept
  saved.chars["Mira Moss-?"] = { profile = "Mira Moss-?", name = "Mira Moss", realm = "?", class = "PRIEST" }
  ns = M.load(saved, { name = "Mira", surname = "Moss", realm = "", class = "PRIEST" })
  eq(ns.Profiles.IsOwn(), true, "the choice made meanwhile is lost")
  eq(ns.db.iconSize, 60, "the settings made meanwhile are lost")
  eq(saved.profiles["Mira Moss-?old"].iconSize, 88, "the older own settings are not kept")
  -- both records on their own profile: the one used meanwhile stays, the older one is kept
  saved.chars["Mira Moss-?"] = { profile = "Mira Moss-?", name = "Mira Moss", realm = "?", class = "PRIEST" }
  saved.profiles["Mira Moss-?"] = { iconSize = 64 }
  ns = M.load(saved, { name = "Mira", surname = "Moss", realm = "", class = "PRIEST" })
  eq(ns.db.iconSize, 64, "the settings of the last weeks are lost")
  eq(saved.profiles["Mira Moss-?old+"].iconSize, 60, "the older own settings are not kept")
  -- a new character, or another class with the same name: a record of its own under "?"
  ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "", class = "WARRIOR" })
  eq(ns.Profiles.Me(), "Alda Brook-?", "a warrior took the mage's record")
  ns.Profiles.Use("own"); ns.db.iconSize = 77
  -- the mage again: the warrior's record and own profile stay untouched
  ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "", class = "MAGE" })
  eq(ns.Profiles.Me(), "Alda Brook-" .. R); eq(ns.db.iconSize, 70, "the mage got the warrior's settings")
  eq(saved.chars["Alda Brook-?"].class, "WARRIOR", "the warrior's record was merged into the mage")
  eq(saved.profiles["Alda Brook-?"].iconSize, 77, "the warrior's own settings are lost")
  ns = M.load(saved, { name = "Nova", surname = "Lark", realm = "" })
  eq(ns.Profiles.Me(), "Nova Lark-?")
  -- two known records with that name on different realms: unclear, nothing is merged
  saved.chars["Nova Lark-A"] = { profile = "Shared", name = "Nova Lark", realm = "A", class = "PRIEST" }
  saved.chars["Nova Lark-B"] = { profile = "Shared", name = "Nova Lark", realm = "B", class = "PRIEST" }
  ns = M.load(saved, { name = "Nova", surname = "Lark", realm = "" })
  eq(ns.Profiles.Me(), "Nova Lark-?", "picked one of two")
  ok(saved.chars["Nova Lark-A"] and saved.chars["Nova Lark-B"])
end)

test("1.1.4: the realm name comes back: the record and own profile of the unknown realm move along", function()
  local function save()
    return { dbVersion = 10,
      profiles = { Shared = { iconSize = 48 }, ["Alda Brook-?"] = { iconSize = 77 } },
      chars = { ["Alda Brook-?"] = { profile = "Alda Brook-?", name = "Alda Brook", realm = "?", class = "MAGE", level = 9 } } }
  end
  local saved = save()
  local ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "Thunder", class = "MAGE", level = 11 })
  eq(ns.Profiles.Me(), "Alda Brook-Thunder"); eq(ns.Profiles.IsOwn(), true, "own profile out of use")
  eq(ns.db.iconSize, 77); eq(ns.Profiles.MyRealm(), "Thunder")
  eq(saved.chars["Alda Brook-?"], nil); eq(saved.profiles["Alda Brook-?"], nil)
  eq(#ns.Profiles.Others(), 0, "listed as another character")
  -- and back again
  ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "", class = "MAGE" })
  eq(ns.db.iconSize, 77); eq(ns.Profiles.Me(), "Alda Brook-Thunder")
  -- another class with that name leaves it alone
  saved = save()
  ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "Thunder", class = "WARRIOR" })
  eq(ns.db.iconSize, 48); eq(saved.profiles["Alda Brook-?"].iconSize, 77)
  -- a character already known on this realm keeps its own record
  saved = save()
  saved.chars["Alda Brook-Thunder"] = { profile = "Shared", name = "Alda Brook", realm = "Thunder", class = "MAGE" }
  ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "Thunder", class = "MAGE" })
  eq(ns.Profiles.IsOwn(), false); ok(saved.chars["Alda Brook-?"])
  -- the class not known yet at the login: the settings are in use, nothing is made anew
  saved = save()
  local ns2 = {}
  M.reset({ name = "Alda", surname = "Brook", realm = "Thunder", class = "MAGE" })
  _G.UnitClass = function() return nil end
  for line in io.lines(M.ROOT .. "FullManaForever.toc") do
    if line:match("%.lua%s*$") then assert(loadfile(M.ROOT .. line:gsub("%s+$", "")))("FullManaForever", ns2) end
  end
  _G.FullManaForeverDB = saved
  M.Fire("ADDON_LOADED", "FullManaForever"); M.Fire("PLAYER_LOGIN")
  eq(ns2.db.iconSize, 77); eq(saved.chars["Alda Brook-Thunder"], nil, "an empty record")
  eq(saved.chars["Alda Brook-?"].realm, "?")
  ns = M.load(saved, { name = "Alda", surname = "Brook", realm = "Thunder", class = "MAGE" })
  eq(ns.db.iconSize, 77); eq(ns.Profiles.Me(), "Alda Brook-Thunder")
end)

test("1.1.4: a first-name record from before 0.8.6 is still taken after a login without a realm", function()
  local saved = { dbVersion = 10, profiles = { Shared = { iconSize = 48 }, ["Ann-A"] = { iconSize = 77 } },
    chars = { ["Ann-A"] = { profile = "Ann-A", class = "MAGE" } } }
  M.load(saved, { name = "Ann", surname = "Bo", realm = "", class = "MAGE" })
  local ns = M.load(saved, { name = "Ann", surname = "Bo", realm = "A", class = "MAGE" })
  eq(ns.db.iconSize, 77); eq(ns.Profiles.Me(), "Ann Bo-A"); eq(saved.chars["Ann Bo-?"], nil)
end)

test("1.1.4: an own table without a record is kept beside the one that moves in, never replaced", function()
  local saved = { dbVersion = 10, profiles = { Shared = {}, ["Ann Bo-?"] = { iconSize = 77 },
      ["Ann Bo-A"] = { iconSize = 60 }, ["Ann Bo-A+old"] = { iconSize = 52 } },
    chars = { ["Ann Bo-?"] = { profile = "Ann Bo-?", name = "Ann Bo", class = "MAGE" } } }
  local ns = M.load(saved, { name = "Ann", surname = "Bo", realm = "A", class = "MAGE" })
  eq(ns.db.iconSize, 77); eq(saved.profiles["Ann Bo-A+old"].iconSize, 52); eq(saved.profiles["Ann Bo-A+old+"].iconSize, 60)
end)

test("1.1.4: a cut-off self-test is put right in every profile, also when another character logs in", function()
  local saved = { dbVersion = 10, profiles = { Shared = { iconSize = 24, selftestBackup = { iconSize = 48 } },
      ["Cid Low-A"] = { iconSize = 60 } },
    chars = { ["Cid Low-A"] = { profile = "Cid Low-A", name = "Cid Low", class = "MAGE" } } }
  local ns = M.load(saved, { name = "Cid", surname = "Low", realm = "A", class = "MAGE" })
  eq(ns.db.iconSize, 60); eq(saved.profiles.Shared.iconSize, 48); eq(saved.profiles.Shared.selftestBackup, nil)
end)

test("1.1.4: copy, reset and undo of a profile end a running self-test first; death ends it too", function()
  local ns = M.load({ iconSize = 40, showBar = true })
  local P = ns.Profiles
  local real, queue = C_Timer.After, nil
  C_Timer.After = function(_, f) queue = f end
  local function start() SlashCmdList.FULLMANAFOREVER("selftest"); for _ = 1, 8 do queue() end; ok(ns.db.selftestBackup) end
  start(); P.CopyFrom("Shared")
  eq(ns.db.selftestBackup, nil, "copied"); eq(ns.db.showBar, true)
  start(); P.Reset(); P.Undo()
  eq(ns.db.selftestBackup, nil, "in the undo step"); eq(ns.db.showBar, true); eq(ns.db.iconSize, 40)
  start(); M.printed = {}; M.state.dead = true; queue()
  eq(ns.db.selftestBackup, nil)
  ok(table.concat(M.printed):find(ns.L.selfNoMana, 1, true), "death not told")
  M.state.dead = false; C_Timer.After = real
end)

test("1.1.4: a fight that locks the frame keeps no place of a self-test, also after a reload in it", function()
  local saved = { dbVersion = 10, profiles = { Shared = { locked = false, barFree = true, selftestBackup = { barFree = "__nil" } } }, chars = {} }
  local realReset = M.reset
  M.reset = function(o) realReset(o); M.state.combat = true end
  local ns = M.load(saved); M.reset = realReset
  eq(ns.db.barFree and true or false, false); eq(ns.db.barPoint, nil, "after a reload"); eq(ns.db.locked, true)
  -- the fight starts during the test
  ns = M.load({ locked = false })
  local real, queue = C_Timer.After, nil
  C_Timer.After = function(_, f) queue = f end
  SlashCmdList.FULLMANAFOREVER("selftest")
  for _ = 1, 200 do if ns.db.barFree then break end queue() end
  ok(ns.db.barFree, "no such step")
  M.state.combat = true; M.Fire("PLAYER_REGEN_DISABLED")
  eq(ns.db.barPoint, nil, "a place nobody set"); eq(ns.db.selftestBackup, nil)
  C_Timer.After = real
end)

test("1.1.4: with the class unknown and no realm nothing is merged on a guess", function()
  local saved = { dbVersion = 10, profiles = { Shared = {}, ["Ann Bo-?"] = { iconSize = 77 } },
    chars = { ["Ann Bo-?"] = { profile = "Ann Bo-?", name = "Ann Bo", class = "MAGE" },
      ["Ann Bo-B"] = { profile = "Shared", name = "Ann Bo", realm = "B", class = "WARLOCK" } } }
  local realReset = M.reset
  M.reset = function(o) realReset(o); _G.UnitClass = function() return nil end end
  local ns = M.load(saved, { name = "Ann", surname = "Bo", realm = "" }); M.reset = realReset
  eq(ns.db.iconSize, 77); ok(saved.profiles["Ann Bo-?"] and saved.chars["Ann Bo-?"])
end)
