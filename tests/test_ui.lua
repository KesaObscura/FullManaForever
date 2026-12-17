local M, test, eq, ok = T.M, T.test, T.eq, T.ok

local function libReg(ns) return M.upvalue(ns.RebuildLibrary, "BuildContent") and M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rowReg") end

test("item list: rebuilding does not pile up widgets or frames", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  ns.RebuildLibrary()
  local frames = M.created
  for _ = 1, 10 do ns.RebuildLibrary() end
  eq(M.created, frames, "frames created by 10 rebuilds:")
end)

test("item list follows /fmf item and /fmf item clear", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  SlashCmdList.FULLMANAFOREVER("item 4242 300 potion")
  local rows = M.upvalue(ns.RebuildLibrary, "rows") or M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local found = false
  for _, r in ipairs(rows) do if r.it and r.it.id == 4242 and r.frame.shown then found = true end end
  ok(found, "added item not listed")
  SlashCmdList.FULLMANAFOREVER("item clear")
  for _, r in ipairs(rows) do ok(not (r.it and r.it.id == 4242 and r.frame.shown), "cleared item still listed") end
end)

test("item list scrollbar takes the mouse", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  local sbar = M.upvalue(ns.ToggleLibrary, "sbar") or M.upvalue(M.upvalue(ns.ToggleLibrary, "Build"), "sbar")
  ok(sbar and sbar.mouse, "slider has no mouse")
end)

test("options: choosing the current layout or language does not rebuild the window", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local win = FullManaForeverOptions
  local frames = M.created
  -- find the dropdowns by their list rows and pick the already active values
  local picked = 0
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.Select and w.entries then
      if w.entries[1].value == false then w.Select(ns.db.vertical); picked = picked + 1 end
      if w.entries[1].value == "auto" then w.Select(ns.acct.language); picked = picked + 1 end
    end
  end
  eq(picked, 2, "dropdowns found")
  eq(FullManaForeverOptions, win, "window rebuilt")
  eq(M.created, frames, "frames created")
end)

-- 1.1.0: only a language change builds the settings window anew
local function OptDD(ns, first)
  local found = {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.Select and w.entries and w.entries[1].value == first then found[#found + 1] = w end
  end
  return found
end
local function ShownOne(list)
  local n, shown = 0, nil
  for _, w in ipairs(list) do if w.shown then n = n + 1; shown = w end end
  return n == 1 and shown or nil
end

test("1.1.0: row and column switch in the open window without new frames; the lists follow the layout", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local win, frames = FullManaForeverOptions, M.created
  local lay = OptDD(ns, false)[1]
  ok(lay, "layout list missing")
  eq(#OptDD(ns, "normal"), 2, "grow lists")
  eq(#OptDD(ns, "below") + #OptDD(ns, "left"), 2, "bar position lists")
  for _, vertical in ipairs({ true, false, true }) do
    lay.Select(vertical)
    eq(ns.db.vertical, vertical)
    local grow = ShownOne(OptDD(ns, "normal"))
    ok(grow, "not exactly one grow list shown")
    eq(grow.text, vertical and ns.L.growDown or ns.L.growRight, "grow list of the other layout")
    local rows, cols = OptDD(ns, "below")[1], OptDD(ns, "left")[1]
    eq(rows.shown and true or false, not vertical, "bar position below/above shown")
    eq(cols.shown and true or false, vertical, "bar position left/right shown")
  end
  eq(FullManaForeverOptions, win, "window built anew")
  eq(M.created, frames, "frames created")
end)

test("1.1.0: a profile with the other layout switches the open window without new frames", function()
  local ns = M.load(nil)
  ns.Profiles.Use("own"); ns.db.vertical = true
  ns.Profiles.Use("shared"); ns.db.vertical = false
  ns.ToggleOptions(true)
  local win, frames = FullManaForeverOptions, M.created
  ns.Profiles.Use("own")
  eq(ns.db.vertical, true)
  eq(ShownOne(OptDD(ns, "normal")).text, ns.L.growDown, "grow list of the old profile's layout")
  ok(OptDD(ns, "left")[1].shown, "left/right list not shown for a column")
  ns.ToggleOptions() -- closed; a switch while closed shows on the next opening
  ns.Profiles.Use("shared")
  ns.ToggleOptions(true)
  eq(ShownOne(OptDD(ns, "normal")).text, ns.L.growRight, "closed window opened with the old layout")
  eq(FullManaForeverOptions, win, "window built anew")
  eq(M.created, frames, "frames created")
end)

test("1.1.0: locking in a fight and after it creates no frames", function()
  local ns = M.load({ locked = false })
  ns.ToggleOptions(true)
  local win, frames = FullManaForeverOptions, M.created
  M.state.combat = true
  SlashCmdList.FULLMANAFOREVER("lock")
  M.state.combat = false
  M.Fire("PLAYER_REGEN_ENABLED")
  SlashCmdList.FULLMANAFOREVER("unlock")
  eq(FullManaForeverOptions, win, "window built anew")
  eq(M.created, frames, "frames created")
end)

-- 1.1.0: an open dropdown list closes on everything that should close it
local function OpenDD(dd)
  dd.scripts.OnClick(dd)
  return dd.list
end

test("1.1.0: an open list closes on a click elsewhere, not on a click into it or its dropdown", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local style, grow = OptDD(ns, "full")[1], OptDD(ns, "normal")[1]
  local list = OpenDD(style)
  ok(list.shown, "list did not open")
  list.mouseOver = true; M.Fire("GLOBAL_MOUSE_DOWN", "LeftButton"); list.mouseOver = nil
  ok(list.shown, "closed by a click into the list")
  style.mouseOver = true; M.Fire("GLOBAL_MOUSE_DOWN", "LeftButton"); style.mouseOver = nil
  ok(list.shown, "closed by the mouse going down on its own dropdown")
  M.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
  ok(not list.shown, "still open after a click elsewhere")
  -- a second list replaces the first; picking a row closes it
  OpenDD(style)
  local other = OpenDD(grow)
  ok(not list.shown and other.shown, "two lists open")
  grow.Select("reverse")
  ok(not other.shown, "list open after picking")
  eq(ns.db.iconGrow, "reverse")
  OpenDD(style); OpenDD(style)
  ok(not list.shown, "a second click on the dropdown did not close its list")
end)

test("1.1.0: a list closes when its dropdown greys out; a greyed dropdown does not open", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local style = OptDD(ns, "full")[1]
  local list = OpenDD(style)
  ns.db.showBar = false
  ns.RefreshOptions()
  ok(not style:IsEnabled(), "style not greyed without the bar")
  ok(not list.shown, "list still open on a greyed dropdown")
  OpenDD(style)
  ok(not list.shown, "a greyed dropdown opened its list")
end)

test("1.1.0: a list closes when the item list, the profiles, a question or the settings close or open", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local style = OptDD(ns, "full")[1]
  local cases = {
    { "item list", function() ns.ToggleLibrary(true) end, function() ns.ToggleLibrary() end },
    { "profiles", function() ns.ToggleProfiles(true) end, function() ns.ToggleProfiles() end },
    { "question", function() ns.Confirm("?", M.noop) end, M.noop },
    { "settings closed", function() ns.ToggleOptions() end, function() ns.ToggleOptions(true) end },
  }
  for _, c in ipairs(cases) do
    local list = OpenDD(style)
    ok(list.shown, c[1] .. ": list did not open")
    c[2]()
    ok(not list.shown, c[1] .. ": list still open")
    c[3]()
  end
end)

test("1.1.0: without the game's click event a click anywhere in the window closes the list", function()
  local ns = M.load(nil, { unknownEvents = { GLOBAL_MOUSE_DOWN = true } })
  ns.ToggleOptions(true)
  local style = OptDD(ns, "full")[1]
  local list = OpenDD(style)
  local catcher = M.upvalue(M.upvalue(style.scripts.OnClick, "ShowCatcher"), "catcher")
  ok(catcher and catcher.shown and catcher.mouse, "no click catcher over the window")
  eq(catcher.parent, FullManaForeverOptions, "catcher not over the settings")
  ok(catcher:GetFrameLevel() > style:GetFrameLevel(), "catcher under the window's controls")
  ok(catcher:GetFrameLevel() < FullManaForeverOptions.shade:GetFrameLevel(), "catcher over the shade")
  catcher.scripts.OnMouseDown(catcher, "LeftButton")
  ok(not list.shown, "list still open after a click into the window")
  ok(not catcher.shown, "catcher stays after the list closed")
end)

-- 1.1.0: tabs
local function Tabs() return FullManaForeverOptions.tabs, FullManaForeverOptions.pages end
local function ShownPages()
  local n, which = 0, nil
  for k, pg in ipairs(FullManaForeverOptions.pages) do if pg.shown then n = n + 1; which = k end end
  return n, which
end

test("1.1.0: one tab shown at a time; the tab is kept over closing, /reload and a language change", function()
  local saved = {}
  local ns = M.load(saved)
  ns.ToggleOptions(true)
  local tabs = Tabs()
  eq(#tabs, 4, "tabs")
  local n, which = ShownPages()
  eq(n, 1, "pages shown"); eq(which, 1, "first tab not shown at first")
  ok(tabs[1].chosen and not tabs[2].chosen, "chosen tab not marked")
  tabs[3].scripts.OnClick(tabs[3])
  n, which = ShownPages()
  eq(n, 1); eq(which, 3, "click on the third tab")
  ok(tabs[3].chosen and not tabs[1].chosen, "chosen tab not marked after the click")
  ns.ToggleOptions(); ns.ToggleOptions(true)
  eq(select(2, ShownPages()), 3, "tab lost after closing")
  local frames = M.created
  local lang = OptDD(ns, "auto")[1]
  lang.Select("deDE")
  eq(select(2, ShownPages()), 3, "tab lost after a language change")
  ns = M.load(FullManaForeverDB)
  ns.ToggleOptions(true)
  eq(select(2, ShownPages()), 3, "tab lost after /reload")
  ns.acct.optTab = 9
  ns.ToggleOptions(); ns.ShowOptionsTab(ns.acct.optTab); ns.ToggleOptions(true)
  eq(select(2, ShownPages()), 1, "an unknown tab does not fall back to the first")
end)

test("1.1.0: a tab switch closes an open list and takes the focus of a text field", function()
  local ns = M.load({ oomChat = "party" })
  ns.ToggleOptions(true)
  local tabs = Tabs()
  local style = OptDD(ns, "full")[1]
  tabs[2].scripts.OnClick(tabs[2])
  local list = OpenDD(style)
  ok(list.shown, "list did not open")
  tabs[1].scripts.OnClick(tabs[1])
  ok(not list.shown, "list open after a tab switch")
  tabs[4].scripts.OnClick(tabs[4])
  local edit
  for _, f in ipairs(M.all) do
    if f.kind == "EditBox" and f.parent == FullManaForeverOptions.pages[4] and f.maxLetters == 255 then edit = f; break end
  end
  ok(edit, "warning text field not found")
  edit:SetFocus(); edit:SetText("  my words  ")
  tabs[1].scripts.OnClick(tabs[1])
  ok(not edit:HasFocus(), "text field keeps the focus on another tab")
  eq(ns.db.oomLowText or ns.db.oomOutText, "my words", "typed text not saved by the tab switch")
end)

test("1.1.0: the window is as high on every tab, in every language and class, under 700 px; the tabs fit", function()
  for _, lang in ipairs({ "enUS", "deDE", "ruRU", "esES", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    for _, class in ipairs({ "MAGE", "PRIEST", "DRUID", "WARLOCK", "PALADIN", "SHAMAN", "HUNTER" }) do
      local ns = M.load({ language = lang, locked = false }, { class = class })
      ns.ToggleOptions(true)
      local win = FullManaForeverOptions
      local tabs, pages = Tabs()
      local h = win:GetHeight()
      ok(h <= 700, lang .. " " .. class .. ": window " .. h .. " px high")
      for k, tab in ipairs(tabs) do
        tab.scripts.OnClick(tab)
        eq(win:GetHeight(), h, lang .. " " .. class .. ": height changes on tab " .. k)
      end
      -- the tab names fit the strip, each at most 18 letters
      local right = 16
      for _, tab in ipairs(tabs) do
        local letters = 0
        for _ in tab.text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do letters = letters + 1 end
        ok(letters <= 18, lang .. ": tab name too long: " .. tab.text)
        right = right + tab.w + 4
      end
      ok(right - 4 <= win:GetWidth() - 16, lang .. ": the tabs do not fit")
    end
  end
end)

test("1.1.2: no dark box sticks out around the item list and the profiles window", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  ns.ToggleLibrary(true)
  ns.ToggleProfiles(true)
  for _, name in ipairs({ "FullManaForeverOptions", "FullManaForeverItems", "FullManaForeverProfiles" }) do
    local win = _G[name]
    ok(win, name .. " missing")
    for _, o in ipairs(M.all) do
      if o.kind == "Texture" and o.parent == win and o ~= win.skinPortrait then
        for _, p in ipairs(o.points) do
          local x, y = p[#p - 1], p[#p]
          local out = type(x) == "number" and type(y) == "number" and (p[2] == nil or type(p[2]) == "number")
            and ((p[1] == "TOPLEFT" and (x < -6 or y > 6)) or (p[1] == "BOTTOMRIGHT" and (x > 6 or y < -6)))
          ok(not out,
            name .. ": a texture reaches out of the window at " .. tostring(p[1]))
        end
      end
    end
  end
end)

test("1.1.0: window size 100-150 % for the settings and the item list, kept for all characters", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local size
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.label.text == ns.L.optWinSize .. ":" then size = w end
  end
  ok(size, "window size setting not found")
  eq(size.label.parent, FullManaForeverOptions.pages[4], "not on the Show & warn tab")
  eq(size.value.text, "100%", "default not 100 %")
  ok(not size.minus:IsEnabled(), "below 100 % possible")
  for _ = 1, 10 do size.plus.scripts.OnClick(size.plus) end
  eq(ns.acct.optScale, 1.5, "not capped at 150 %")
  ok(not size.plus:IsEnabled(), "above 150 % possible")
  eq(FullManaForeverOptions:GetScale(), 1.5, "settings not scaled")
  ns.ToggleLibrary(true)
  eq(FullManaForeverItems:GetScale(), 1.5, "item list not scaled")
  ns.ToggleLibrary()
  size.minus.scripts.OnClick(size.minus)
  eq(ns.acct.optScale, 1.4)
  -- an account setting: not in the profiles, kept after a switch
  ns.Profiles.Use("own")
  eq(ns.WinScale(), 1.4, "window size changed with the profile")
  ok(ns.db.optScale == nil, "window size stored in the profile")
  -- a small screen still gets the whole window
  local h = FullManaForeverOptions:GetHeight()
  UIParent.h = h
  ns.ApplyWinScale()
  ok(FullManaForeverOptions:GetScale() * h <= h * 0.95 + 0.001, "window larger than the screen")
end)

test("1.1.0: the window size offers only what the screen holds; the window keeps its top left corner", function()
  local ns = M.load(nil)
  UIParent.h = 690 -- a small screen: the settings fill most of it already
  ns.ToggleOptions(true)
  local size
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.label.text == ns.L.optWinSize .. ":" then size = w end
  end
  eq(ns.MaxWinScale(), 1, "more than 100 % offered on a small screen")
  ns.RefreshOptions()
  ok(not size.plus:IsEnabled(), "+ usable although nothing would grow")
  ns.acct.optScale = 1.5 -- saved on a bigger screen
  ns.ApplyWinScale(); ns.RefreshOptions()
  eq(size.value.text, "100%", "shows a size the screen cannot hold")
  ok(FullManaForeverOptions:GetScale() * FullManaForeverOptions:GetHeight() <= 690 * 0.95 + 0.01, "settings taller than the screen")
  ns.ToggleLibrary(true)
  ok(FullManaForeverItems:GetScale() * FullManaForeverItems:GetHeight() <= 690 * 0.95 + 0.01, "item list taller than the screen")
  ns.ToggleLibrary()
  -- a low UI scale: the whole range
  UIParent.h = 1300
  ns.acct.optScale = 1
  ns.ApplyWinScale(); ns.RefreshOptions()
  eq(ns.MaxWinScale(), 1.5)
  M.left, M.top = 500, 600
  size.plus.scripts.OnClick(size.plus)
  eq(ns.acct.optScale, 1.1)
  local p = FullManaForeverOptions.points[#FullManaForeverOptions.points]
  eq(p[1], "TOPLEFT"); eq(p[3], "BOTTOMLEFT")
  ok(math.abs(p[4] * 1.1 - 500) < 0.01 and math.abs(p[5] * 1.1 - 600) < 0.01, "top left corner moved on the screen")
  eq(ns.acct.optPoint[1], p[4], "new place not kept")
  UIParent.h = nil
end)

test("1.1.0: at 150 % the settings open where they were left, also after /reload and a language change", function()
  UIParent.h = 2000
  local saved = { optScale = 1.5, optPoint = { 600, 900 } }
  for round = 1, 3 do
    local ns = M.load(saved)
    M.left, M.top = 600, 900 -- the game reads the saved corner back at once
    ns.ToggleOptions(true)
    eq(FullManaForeverOptions:GetScale(), 1.5, "round " .. round .. ": size")
    eq(saved.optPoint[1], 600, "round " .. round .. ": place moved"); eq(saved.optPoint[2], 900)
    local p = FullManaForeverOptions.points[#FullManaForeverOptions.points]
    eq(p[4], 600, "round " .. round .. ": opened elsewhere"); eq(p[5], 900)
    OptDD(ns, "auto")[1].Select(round == 2 and "deDE" or "enUS")
    eq(saved.optPoint[1], 600, "round " .. round .. ": place moved by the language change")
  end
  UIParent.h = nil
end)

test("1.1.0: every list of the settings has the same width; the sound list ends where the others end", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local style, sound = OptDD(ns, "full")[1], OptDD(ns, "drop")[1]
  ok(style and sound, "lists not found")
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.Select and w.entries and w.entries[1].value ~= "shared" then eq(w.w, style.w, "width of the list " .. tostring(w.entries[1].text)) end
  end
  -- style: right edge at the page's right edge minus the padding; sound: label at 16 + 30, list from there
  local p = sound.points[1]
  -- its label sits under the potion switch (16), indented like a status line (+30)
  eq(16 + 30 + p[4] + sound.w, FullManaForeverOptions:GetWidth() - 16, "sound list does not end with the others")
end)

test("1.1.0: a saved tab that is not a tab opens the first one", function()
  for _, bad in ipairs({ 0, 7, "x", -1 }) do
    local ns = M.load({ optTab = bad })
    ns.ToggleOptions(true)
    eq(select(2, ShownPages()), 1, "tab " .. tostring(bad))
  end
end)

test("options: a failing widget build leaves the registry usable", function()
  local ns = M.load(nil)
  local ui = ns.UI
  ok(ui.WithRegistry, "no WithRegistry helper")
  local mine = {}
  local okRun = pcall(ui.WithRegistry, mine, function() error("boom") end)
  ok(not okRun, "error swallowed")
  ns.ToggleOptions(true)
  eq(#mine, 0, "options widgets went into the item list registry")
end)

test("options: settings button does not touch Blizzard panels in combat", function()
  local ns = M.load(nil)
  M.state.combat = true
  _G.SettingsPanel = M.new("Frame")
  _G.Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = M.noop }
  ns.InitOptions()
  local btn = M.upvalue(ns.InitOptions, "panelButton")
  btn.scripts.OnClick(btn)
  eq(M.calls.HideUIPanel, nil, "HideUIPanel called in combat")
end)

test("options window stays on top of the item list when clicked", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  ok(FullManaForeverOptions.toplevel, "not toplevel")
end)

-- 0.6.9 options layout -------------------------------------------------------
local function steppers(ns)
  local out = {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label then out[w.label.text] = w end
  end
  return out
end

test("options: stepper buttons and dropdowns line up in fixed columns", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local xs, n = {}, 0
  for name, s in pairs(steppers(ns)) do
    local p = s.minus.points[1]
    xs[s.x + p[4]] = name
    n = n + 1
  end
  ok(n >= 5, "steppers found: " .. n)
  local cols = 0
  for _ in pairs(xs) do cols = cols + 1 end
  eq(cols, 1, "different -/+ columns")
  local widths = {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    -- the profile switch sits in the title row, not in a column
    -- the profile switch (title row) and the sound choice (under a group) are not in the column
    if w.entries and w.entries[1].value ~= "shared" and w.entries[1].value ~= "drop" then widths[w.w] = true end
  end
  local nw = 0
  for _ in pairs(widths) do nw = nw + 1 end
  eq(nw, 1, "dropdown widths differ")
end)

test("options: bar length leaves auto at the auto length and returns to auto below an icon", function()
  local ns = M.load({ iconSize = 44, iconGap = 6 })
  ns.ToggleOptions(true)
  local s = steppers(ns)[ns.L.optBarLen .. ":"]
  ok(s, "bar length stepper")
  eq(ns.db.barLength, 0)
  ok(not s.minus:IsEnabled(), "minus active at auto")
  s.plus.scripts.OnClick(s.plus)
  -- priest: 4 groups -> 4*44 + 3*6 = 194, rounded up to the 10 step
  eq(ns.db.barLength, 200, "first step from auto")
  -- steps of 10: 60 -> 50 still holds an icon (44), 50 -> 40 does not
  s.minus.scripts.OnClick(s.minus)
  eq(ns.db.barLength, 190, "step of 10")
  ns.db.barLength = 60
  s.minus.scripts.OnClick(s.minus)
  eq(ns.db.barLength, 50, "60 - 10")
  s.minus.scripts.OnClick(s.minus)
  eq(ns.db.barLength, 0, "below the icon size")
end)

test("options: -/+ are greyed out at the limits", function()
  local ns = M.load({ iconSize = 96 })
  ns.ToggleOptions(true)
  local s = steppers(ns)[ns.L.optSize .. ":"]
  ok(not s.plus:IsEnabled(), "plus active at max")
  ok(s.plus.alpha < 0.5, "inactive plus is not faded")
  eq(s.minus.alpha, 1, "active minus is faded")
  ok(s.minus:IsEnabled(), "minus inactive below max")
end)

test("options: every group keeps two lines, so the rows never jump (0.9.5)", function()
  local ns = M.load(nil, { bags = { [3385] = 2 } })
  ns.ToggleOptions(true)
  local rows = M.upvalue(ns.RefreshOptions, "groupRows")
  ok(#rows >= 4, "group rows")
  local potion, rune = rows[1], rows[2]
  eq(potion.st.points[1][2], potion.cb, "potion status not below its checkbox")
  eq(rune.st.points[1][2], rune.cb, "empty rune status not below its checkbox")
  eq(rune.extras, nil, "health setting still under the runes")
  local y = rows[3].cb.points[1][5]
  ns.db.enabled.rune = false; ns.RefreshOptions()
  eq(rows[3].cb.points[1][5], y, "rows moved when a group was switched off")
  -- the potion sound switch sits under the potion row, the runes under it
  eq(potion.extras[1].points[1][5], -38, "sound switch after a full group")
  eq(potion.extras[2].points[1][2], potion.extras[1], "sound choice not under the sound switch")
  eq(rune.cb.points[1][2], potion.extras[2], "runes not under the sound choice")
end)

test("options: settings explain themselves on hover", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local tips = 0
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.kind == "CheckButton" and w.scripts.OnEnter then
      GameTooltip.lines = nil
      w.scripts.OnEnter(w)
      ok(GameTooltip.lines and #GameTooltip.lines[1] > 10, "empty tooltip")
      tips = tips + 1
    end
  end
  ok(tips >= 6, "checkboxes with tooltips: " .. tips)
end)

test("item list: on its own it keeps its place; with the settings open it moves over them", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  local lib = FullManaForeverItems
  lib:ClearAllPoints()
  lib:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 123, 456)
  ns.ToggleLibrary(); ns.ToggleLibrary(true)
  eq(lib.points[1][1], "TOPLEFT", "item list moved without the settings")
  ns.ToggleOptions(true)
  eq(lib.points[1][1], "CENTER"); eq(lib.points[1][2], FullManaForeverOptions, "not over the settings")
  ok(FullManaForeverOptions.shade.shown, "settings not dimmed")
  -- a language change (the settings rebuild themselves): the list stays open over the new window
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "auto" then w.Select("deDE") end
  end
  ok(FullManaForeverItems ~= lib, "window not rebuilt")
  ok(FullManaForeverItems.shown, "window closed by the language change")
  eq(FullManaForeverItems.points[1][2], FullManaForeverOptions, "list not over the new settings")
end)

test("item list: the owned column cannot run into the amount column", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  local rows = M.upvalue(ns.RebuildLibrary, "rows") or M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local r = rows[1]
  eq(#r.owned.points, 2, "owned text is not boxed between two anchors")
  local amountEnd = r.amount.points[1][4] + r.amount.w
  ok(r.owned.points[1][4] >= amountEnd, "owned column starts inside the amount column")
end)

test("options: empty gear group says nothing is equipped", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  for _, r in ipairs(M.upvalue(ns.RefreshOptions, "groupRows")) do
    if ns.GROUPS[r.i].equipped then
      ok(r.st.text:find(ns.L.stNoneGear, 1, true), "gear status: " .. tostring(r.st.text))
    end
  end
end)

test("item list: rows are as wide as the visible list, nothing sticks out", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  local scroll = M.upvalue(ns.ToggleLibrary, "scroll") or M.upvalue(M.upvalue(ns.ToggleLibrary, "Build"), "scroll")
  local content = M.upvalue(ns.RebuildLibrary, "content")
  scroll:SetWidth(480)
  scroll.scripts.OnSizeChanged(scroll)
  eq(content.w, 480, "list width")
  local rows = M.upvalue(ns.RebuildLibrary, "rows") or M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local p = rows[1].frame.points[2]
  eq(p[1], "RIGHT"); eq(p[2], content, "row not tied to the list's right edge")
end)

test("item list keeps its scroll position when the language changes", function()
  local ns = M.load(nil)
  ns.ToggleLibrary(true)
  local function scrollOf() return M.upvalue(ns.RebuildLibrary, "scroll") end
  scrollOf():SetVerticalScroll(120)
  ns.ToggleOptions(true)
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "auto" then w.Select("ruRU") end
  end
  eq(scrollOf():GetVerticalScroll(), 120, "scroll after the language change")
end)

test("item list says which level an item needs", function()
  local ns = M.load(nil, { level = 16, minLevel = { [3827] = 22 }, bags = { [3827] = 2 } })
  ns.ToggleLibrary(true)
  local rows = M.upvalue(ns.RebuildLibrary, "rows") or M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local found
  for _, r in ipairs(rows) do
    if r.it and r.it.id == 3827 then found = r.owned.text end
  end
  ok(found and found:find(ns.L.libLevel:format(22), 1, true), "level text: " .. tostring(found))
end)

test("text with letters keeps the game's font family (no boxes for other alphabets)", function()
  local ns = M.load(nil)
  local regen = M.upvalue(ns.PositionBar, "bar").regen
  eq(regen.font, nil, "the regen text was switched to a single font file")
end)

test("options: text size of the mana numbers, the rule's seconds and the regen can be changed", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local b = M.upvalue(ns.PositionBar, "bar")
  eq(b.manaBox.scale, 1); eq(b.fsrBox.scale, 1.3, "seconds 130 % by default (0.9.1)"); eq(b.regenBox.scale, 1)
  local sizes = {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.title == ns.L.optTextSize then sizes[#sizes + 1] = w end
  end
  eq(#sizes, 3, "size steppers")
  sizes[1].plus.scripts.OnClick(sizes[1].plus)
  sizes[2].plus.scripts.OnClick(sizes[2].plus)
  sizes[3].minus.scripts.OnClick(sizes[3].minus)
  eq(ns.db.manaScale, 1.1); eq(ns.db.fsrScale, 1.4); eq(ns.db.regenScale, 0.9)
  eq(b.manaBox.scale, 1.1, "mana numbers not resized")
  eq(b.fsrBox.scale, 1.4, "seconds not resized")
  eq(b.regenBox.scale, 0.9, "regen not resized")
  eq(sizes[1].value.text, "110%")
  ns.ResetSize()
  eq(ns.db.manaScale, 1, "reset size kept the mana text size")
end)

test("options: + on a bar shorter than an icon grows it instead of going to auto", function()
  local ns = M.load({ iconSize = 96, barLength = 60 })
  ns.ToggleOptions(true)
  local s = steppers(ns)[ns.L.optBarLen .. ":"]
  s.plus.scripts.OnClick(s.plus)
  eq(ns.db.barLength, 100, "+ from 60 with 96 px icons")
end)

test("options: an unknown saved colour or mana text still shows a choice", function()
  local ns = M.load({ barColor = "gone", manaText = "gone" })
  ns.ToggleOptions(true)
  local texts = {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries then texts[w.entries[1].value] = w.text end
    if w.entries and w.entries[2] and w.entries[2].value == "number" then texts.mana = w.text end
  end
  eq(texts.blue, ns.L.col_blue, "colour dropdown")
  eq(texts.mana, ns.L.mtNumber, "mana text dropdown")
end)

test("item list: equipped gear is recognised the same way as by the icons", function()
  local ns = M.load(nil)
  _G.C_Item.IsEquippedItem = nil
  _G.IsEquippedItem = function() return true end
  ns.ToggleLibrary(true)
  ns.RebuildLibrary()
  local rows = M.upvalue(ns.RebuildLibrary, "rows") or M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local found
  for _, r in ipairs(rows) do
    if r.group and r.group.equipped and r.frame.shown then found = r.owned.text end
  end
  _G.IsEquippedItem = nil
  eq(found, "|cff66ff66" .. ns.L.libEquipped .. "|r", "gear text")
end)

test("options: switching a group off shortens the auto bar at once", function()
  local ns = M.load({ vertical = true, iconSize = 48, iconGap = 6 })
  ns.ToggleOptions(true)
  local bar = M.upvalue(ns.PositionBar, "bar")
  M.tick(); local h1 = bar.h
  local cb
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.label and w.label.text == ns.L.grp_rune and w.GetChecked then cb = w end
  end
  ok(cb, "rune checkbox")
  cb:SetChecked(false); cb.scripts.OnClick(cb)
  eq(ns.db.enabled.rune, false)
  eq(bar.h, h1 - 48 - 6, "bar length after switching runes off")
end)

test("options: regen settings stay when the bar is off; the free regen text can be switched on", function()
  local ns = M.load({ showBar = false, locked = false })
  ns.ToggleOptions(true)
  local regenCb, freeCb
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.label and w.label.text == ns.L.optRegen and w.GetChecked then regenCb = w end
    if w.label and w.label.text == ns.L.optTextFree and w.GetChecked then freeCb = w end
  end
  ok(regenCb and regenCb.shown, "regen checkbox hidden with the bar off")
  ok(freeCb and freeCb.shown, "free regen checkbox missing")
  SlashCmdList.FULLMANAFOREVER("unlock")
  local box = M.upvalue(ns.PositionBar, "bar").regenBox
  ok(not box.mouse, "regen text draggable before the switch")
  freeCb:SetChecked(true); freeCb.scripts.OnClick(freeCb)
  eq(ns.db.textFree, true)
  ok(box.mouse, "regen text not draggable after the switch")
end)

test("options: 'Move texts freely' sits under unlock and only works while unlocked; resets side by side on Layout", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local unlockCb, freeCb, reset, resetSize
  local function find()
    unlockCb, freeCb = nil, nil
    for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
      if w.label and w.label.text == ns.L.optUnlock then unlockCb = w end
      if w.label and w.label.text == ns.L.optTextFree then freeCb = w end
    end
  end
  find()
  ok(unlockCb, "unlock switch missing")
  ok(freeCb and not freeCb:IsEnabled(), "free text switch missing or not greyed while locked")
  local win, frames = _G.FullManaForeverOptions, M.created
  unlockCb:SetChecked(true); unlockCb.scripts.OnClick(unlockCb)
  eq(ns.db.locked, false)
  ok(freeCb:IsEnabled(), "free text switch greyed out while unlocked")
  eq(freeCb.parent, FullManaForeverOptions.pages[3], "free text switch not on the Layout tab")
  eq(unlockCb.parent, FullManaForeverOptions, "unlock not in the header")
  unlockCb:SetChecked(false); unlockCb.scripts.OnClick(unlockCb)
  ok(not freeCb:IsEnabled(), "free text switch not greyed after locking")
  eq(_G.FullManaForeverOptions, win, "window built anew by the lock")
  eq(M.created, frames, "frames created by unlocking and locking")
  for _, f in ipairs(M.all) do
    if f.kind == "Button" and f.text == ns.L.optReset then reset = f end
    if f.kind == "Button" and f.text == ns.L.optResetSize then resetSize = f end
  end
  ok(reset and resetSize, "reset buttons not found")
  -- equal halves side by side, together as wide as the column; the switches above them
  eq(reset.w, resetSize.w, "reset buttons differ in width")
  eq(resetSize.points[1][1], "LEFT"); eq(resetSize.points[1][2], reset, "reset size not beside reset position")
  eq(resetSize.points[1][4], 8, "gap between the reset buttons")
  -- 1.1.0: on the Layout tab, together as wide as the page's content
  eq(reset.parent, FullManaForeverOptions.pages[3], "reset not on the Layout tab")
  eq(reset.w + 8 + resetSize.w, FullManaForeverOptions:GetWidth() - 32, "reset buttons do not fill the row")
end)


test("1.1.0: every section on its tab, in its order", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local L, at = ns.L, {}
  local pages = FullManaForeverOptions.pages
  local page = {}
  for k, pg in ipairs(pages) do page[pg] = k end
  for _, f in ipairs(M.all) do
    local t0 = f.text or (f.label and f.label.text)
    if t0 and f.points and f.points[1] then
      for _, k in ipairs({ "optDisplay", "optAppearance", "optBarHdr", "optTextsHdr", "optVisibility",
        "optShowIcons", "optLayout", "optBar", "optManaText", "optLang", "optItems", "optOomHdr", "optShowNews",
        "optAccount", "optReset", "optBarPos" }) do
        local t = L[k]
        local p = page[f.parent] or (f.label and page[f.label.parent])
        if p and (t0 == t or t0 == t .. ":") and at[k] == nil then at[k] = { p, f.points[1][5] } end
      end
    end
  end
  local want = { optShowIcons = 1, optItems = 1, optBarHdr = 2, optBar = 2, optTextsHdr = 2, optManaText = 2,
    optDisplay = 3, optReset = 3, optAppearance = 3, optLayout = 3, optBarPos = 3,
    optVisibility = 4, optOomHdr = 4, optShowNews = 4, optAccount = 4, optLang = 4 }
  for k, p in pairs(want) do
    ok(at[k], k .. " not found")
    eq(at[k][1], p, k .. " on the wrong tab")
  end
  local function above(a, b) ok(at[a][2] > at[b][2], a .. " not above " .. b) end
  above("optShowIcons", "optItems")
  above("optBarHdr", "optBar"); above("optBar", "optTextsHdr"); above("optTextsHdr", "optManaText")
  above("optDisplay", "optReset"); above("optReset", "optAppearance"); above("optAppearance", "optLayout")
  above("optLayout", "optBarPos")
  above("optVisibility", "optShowNews"); above("optShowNews", "optOomHdr"); above("optOomHdr", "optAccount")
  above("optAccount", "optLang")
end)

test("options: settings of a switched-off part stay in place, greyed out", function()
  local ns = M.load({ showBar = false, manaTextOn = false, fsr = false })
  ns.ToggleOptions(true)
  local barDD, manaDD, sizes = nil, nil, {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1] and w.entries[1].value == "below" then barDD = w end
    if w.entries and w.entries[2] and w.entries[2].value == "number" then manaDD = w end
    if w.minus and w.label and w.title == ns.L.optTextSize then sizes[#sizes + 1] = w end
  end
  ok(barDD and barDD.shown, "bar position hidden instead of greyed out")
  ok(not barDD:IsEnabled(), "bar position usable with the bar off")
  eq(manaDD.text, ns.L.mtOff, "mana text list does not say off")
  ok(not sizes[1].plus:IsEnabled() and not sizes[1].minus:IsEnabled(), "mana size usable while off")
  ok(not sizes[2].plus:IsEnabled(), "rule size usable while off")
  ok(sizes[3].plus:IsEnabled(), "regen size greyed out although the regen is on")
  eq(sizes[1].label.color[1], 0.6, "label of a switched-off size not grey")
  ns.db.showBar, ns.db.manaTextOn = true, true
  ns.RefreshOptions()
  ok(barDD:IsEnabled(), "settings stay grey after switching on")
  ok(sizes[1].plus:IsEnabled(), "mana size stays grey after switching on")
  eq(sizes[1].label.color[1], 1, "label stays grey after switching on")
end)


test("every control in the settings and the item list has a tooltip, also while greyed out", function()
  local ns = M.load({ custom = { { id = 12345, max = 500, group = "potion" } } })
  ns.ToggleOptions(true)
  ns.ToggleLibrary(true)
  local roots = { [_G.FullManaForeverOptions] = true, [_G.FullManaForeverItems] = true }
  local clickable = { Button = true, CheckButton = true, EditBox = true }
  local seen = 0
  for _, f in ipairs(M.all) do
    if clickable[f.kind] then
      local p, inList, inWin = f.parent, false, false
      while p do
        if p.ddList then inList = true end
        if roots[p] then inWin = true end
        p = p.parent
      end
      if inWin and not inList then
        seen = seen + 1
        local name = f.text or (f.label and f.label.text) or f.kind
        ok(f.scripts.OnEnter, "no tooltip on " .. tostring(name))
        if f.kind ~= "EditBox" then ok(f.motionWhileDisabled, "no tooltip while greyed out: " .. tostring(name)) end
      end
    end
  end
  ok(seen > 30, "too few controls found: " .. seen)
end)


test("0.9.11: with the game's textures the windows build in the game's look, every control keeps its tooltip", function()
  local flat = M.load(nil)
  flat.ToggleOptions(true)
  local before = _G.FullManaForeverOptions:GetHeight()
  _G.C_Texture = { GetAtlasInfo = function(n) return { width = 20, height = 20, file = n } end }
  _G.NineSliceUtil = { ApplyLayoutByName = function() end }
  local ns = M.load({ custom = { { id = 12345, max = 500, group = "potion" } } })
  ns.ToggleOptions(true)
  ns.ToggleLibrary(true)
  ns.ToggleProfiles(true)
  ok(_G.FullManaForeverOptions.skinMetal, "no metal frame on the settings")
  ok(_G.FullManaForeverItems.skinMetal, "no metal frame on the item list")
  ok(_G.FullManaForeverProfiles.skinMetal, "no metal frame on the profiles window")
  local roots = { [_G.FullManaForeverOptions] = true, [_G.FullManaForeverItems] = true }
  local seen = 0
  for _, f in ipairs(M.all) do
    if f.kind == "Button" or f.kind == "CheckButton" then
      local p, inList, inWin = f.parent, false, false
      while p do
        if p.ddList then inList = true end
        if roots[p] then inWin = true end
        p = p.parent
      end
      if inWin and not inList then
        seen = seen + 1
        ok(f.scripts.OnEnter, "no tooltip on " .. tostring(f.text or (f.label and f.label.text) or f.kind))
      end
    end
  end
  ok(seen > 30, "too few controls found: " .. seen)
  -- the icons get the action button frame
  local found = false
  for _, f in ipairs(M.all) do if f.frameTex then found = true break end end
  ok(found, "icons without the action button frame")
  -- the game's own window frame: its title band inside, the logo in the round corner, the
  -- content below the band
  local win = _G.FullManaForeverOptions
  eq(win.skinTop, ns.Skin.TOP, "no title band inside the window")
  ok(win.skinPortrait and _G.FullManaForeverItems.skinPortrait, "no logo in the corner")
  -- the flat look keeps a line of 30 px under its title for the profile row; the game's frame its band
  eq(win:GetHeight(), before + ns.Skin.TOP - 30, "window height does not follow the band")
  _G.NineSliceUtil, _G.C_Texture = nil, nil
end)

test("options: the health threshold is greyed out only while runes, spells and other items are all off (0.9.3)", function()
  local ns = M.load({ enabled = { rune = false, spell = false, herb = false } })
  ns.ToggleOptions(true)
  local margin, spellThr
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label and w.label.text == ns.L.optMargin .. ":" then margin = w end
    if w.minus and w.label and w.label.text == ns.L.optSpellThr then spellThr = w end
  end
  ok(margin, "health threshold not found")
  eq(spellThr, nil, "common spell threshold still in the settings")
  ok(not margin.plus:IsEnabled(), "health threshold usable with all health users off")
  ns.db.enabled.spell = true            -- Life Tap
  ns.RefreshOptions()
  ok(margin.plus:IsEnabled(), "health threshold grey with spells on (Life Tap)")
  ns.db.enabled.spell = false; ns.db.enabled.herb = true   -- Power Recycler
  ns.RefreshOptions()
  ok(margin.plus:IsEnabled(), "health threshold grey with other items on (Power Recycler)")
  ns.db.enabled.herb = false; ns.db.enabled.rune = true
  ns.RefreshOptions()
  ok(margin.plus:IsEnabled(), "health threshold stays grey after switching runes on")
end)


test("options: 'Texts in their own place' is the first switch of the Layout tab in every language", function()
  for _, lang in ipairs({ "enUS", "deDE", "ruRU", "esES", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local ns = M.load({ language = lang, locked = false })
    ns.ToggleOptions(true)
    local freeCb, top
    for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
      if w.label and w.label.text == ns.L.optTextFree then freeCb = w end
    end
    eq(freeCb.parent, FullManaForeverOptions.pages[3], lang .. ": not on the Layout tab")
    for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
      if w.GetChecked and w.parent == freeCb.parent and w.points[1][5] > freeCb.points[1][5] then top = w end
    end
    ok(not top, lang .. ": a switch above it on the Layout tab")
  end
end)

test("options: switching the potion sound on plays it once; whole seconds greyed out with the rule off", function()
  local ns = M.load({ fsr = false })
  ns.ToggleOptions(true)
  local snd, whole
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.label and w.label.text == ns.L.optPotionSound then snd = w end
    if w.entries and w.entries[2] and w.entries[2].value == "whole" then whole = w end
  end
  ok(snd and whole, "switches not found")
  snd:SetChecked(true); snd.scripts.OnClick(snd)
  eq(ns.db.potionSound, true); eq(#M.sounds, 1, "no sound to try it")
  local kind
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.entries and w.entries[1].value == "drop" then kind = w end
  end
  ok(kind and kind:IsEnabled(), "sound choice missing or greyed out with the sound on")
  kind.Select("glass")
  eq(ns.db.potionSoundKind, "glass"); eq(#M.sounds, 2, "picked sound not played")
  ok(M.sounds[2]:find("glass%-notes%.ogg"), "wrong file: " .. M.sounds[2])
  snd:SetChecked(false); snd.scripts.OnClick(snd)
  eq(#M.sounds, 2, "sound when switched off")
  ok(not kind:IsEnabled(), "sound choice usable with the sound off")
  ok(not whole:IsEnabled(), "whole seconds usable with the rule off")
end)

test("item list: notes after a long (localized) name are never cut; the name gives way", function()
  local ns = M.load(nil, { locale = "deDE" })
  local real = C_Item.GetItemNameByID
  C_Item.GetItemNameByID = function(id)
    if id == 12190 then return "Großer Trank des traumlosen Schlafs mit sehr langem Namen" end
    return real(id)
  end
  ns.ToggleLibrary(true)
  local rows = M.upvalue(M.upvalue(ns.ToggleLibrary, "RefreshRows"), "rows")
  local row
  for _, r in ipairs(rows) do if r.it and r.it.id == 12190 then row = r end end
  C_Item.GetItemNameByID = real
  ok(row, "Dreamless Sleep not listed")
  ok(row.tag.text:find(ns.L.libSleep, 1, true), "sleep note missing: " .. tostring(row.tag.text))
  local nameW = M.upvalue(M.upvalue(ns.ToggleLibrary, "RefreshRows"), "NAME_W")
    or 290
  ok(row.name.w + 4 + row.tag:GetStringWidth() <= nameW + 1, "name and note wider than the name column")
end)

test("item list: Forever's copies of Minor/Lesser Mana Potion are one row with the original", function()
  local ns = M.load(nil, { bags = { [287968] = 2, [2455] = 1 }, level = 3 })
  ns.ToggleLibrary(true)
  local rows = M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local minor, copy = 0, false
  for _, r in ipairs(rows) do
    if r.frame.shown and r.it then
      if r.it.id == 2455 then minor = minor + 1; eq(r.owned.text, "|cff66ff66x3|r", "copies not counted") end
      if r.it.id == 287968 or r.it.id == 287969 then copy = true end
    end
  end
  eq(minor, 1, "Minor Mana Potion rows")
  ok(not copy, "copy listed as its own row")
  ns.SetItemEnabled(2455, false)
  local copyIt
  for _, it in ipairs(ns.FullList(1)) do if it.id == 287968 then copyIt = it end end
  ok(not ns.IsItemEnabled(copyIt), "switching the original off left the copy on")
end)

test("addon menu at the minimap: tooltip with name, version and both clicks; right-click opens the item list", function()
  local ns = M.load(nil)
  GameTooltip.lines = {}
  FullManaForever_OnCompartmentEnter("FullManaForever", UIParent)
  local t = table.concat(GameTooltip.lines, "\n")
  ok(t:find("Full Mana Forever|v" .. ns.VERSION, 1, true), "name and version: " .. t)
  ok(t:find(ns.L.cmpLeft .. "|" .. ns.L.cmpSettings, 1, true), "left-click line")
  ok(t:find(ns.L.cmpRight .. "|" .. ns.L.libTitle, 1, true), "right-click line")
  FullManaForever_OnCompartmentLeave()
  local toc = io.open("FullManaForever.toc"):read("*a")
  ok(toc:find("AddonCompartmentFuncOnEnter: FullManaForever_OnCompartmentEnter", 1, true), "TOC OnEnter")
  ok(toc:find("AddonCompartmentFuncOnLeave: FullManaForever_OnCompartmentLeave", 1, true), "TOC OnLeave")
  local opened = false
  local real = ns.ToggleLibrary
  ns.ToggleLibrary = function() opened = true end
  FullManaForever_OnCompartmentClick("FullManaForever", "RightButton")
  ns.ToggleLibrary = real
  ok(opened, "right-click did not open the item list")
end)

test("0.9.6: a click on a stepper's value lets you type it (exact, within limits; percent in %)", function()
  local ns = M.load({ iconSize = 48 })
  ns.ToggleOptions(true)
  local st = steppers(ns)
  local function typeIn(s, text)
    s.valueBtn.scripts.OnClick(s.valueBtn)
    ok(s.edit.shown, "no input field")
    s.edit:SetText(text)
    s.edit.scripts.OnEnterPressed(s.edit)
    ok(not s.edit.shown, "input field stays open")
  end
  local len = st[ns.L.optBarLen .. ":"]
  typeIn(len, "233"); eq(ns.db.barLength, 233, "exact bar length")
  typeIn(len, "5"); eq(ns.db.barLength, 48, "bar shorter than one icon")
  typeIn(len, "0"); eq(ns.db.barLength, 0, "0 is auto")
  typeIn(len, "9999"); eq(ns.db.barLength, 800, "above the maximum")
  local thick = st[ns.L.optBarThick .. ":"]
  typeIn(thick, "13"); eq(ns.db.barThickness, 13)
  typeIn(thick, "abc"); eq(ns.db.barThickness, 13, "text changed the value")
  local fade = st[ns.L.optFade .. ":"]
  typeIn(fade, "35"); eq(ns.db.fadeAlpha, 0.35, "percent not divided by 100")
  -- Esc keeps the old value
  thick.valueBtn.scripts.OnClick(thick.valueBtn)
  eq(thick.edit.text, "13", "field does not start with the current value")
  thick.edit:SetText("30"); thick.edit.scripts.OnEscapePressed(thick.edit)
  eq(ns.db.barThickness, 13, "Esc applied the value")
  -- a greyed-out stepper cannot be typed into either
  ns.db.showBar = false; ns.RefreshOptions()
  ok(not thick.valueBtn:IsEnabled(), "typing into a greyed-out setting")
end)


test("0.9.19: the rule's and the regen's text size sit on the row of their own switch", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local rows = {}
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.label and (w.label.text == ns.L.optFsr or w.label.text == ns.L.optRegen) and w.GetChecked then
      rows[w.label.text] = w.points[1][5]
    end
  end
  local inline = 0
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.title == ns.L.optTextSize and w.label.text == "" then
      local y = w.label.points[#w.label.points][5]
      eq(w.label.h, 24, "inline size not as high as its switch")
      ok(y == rows[ns.L.optFsr] or y == rows[ns.L.optRegen], "size stepper not on a switch row: " .. tostring(y))
      inline = inline + 1
    end
  end
  eq(inline, 2, "inline size steppers")
end)

test("1.0.2: a text field under each warning: saves the cleaned text, shows the addon's text while empty, no typing while the warning is off", function()
  local ns = M.load({ oomChat = "party" })
  ns.ToggleOptions(true)
  local boxes = {}
  for _, f in ipairs(M.all) do
    if f.kind == "EditBox" and f.maxLetters == 255 then boxes[#boxes + 1] = f end
  end
  eq(#boxes, 2, "two warning text fields")
  local low = boxes[1]
  local hint
  for _, f in ipairs(M.all) do if f.parent == low and f.text == ns.L.lowMsg then hint = f end end
  ok(hint, "no grey default text in the field")
  ok(hint.shown ~= false, "default text hidden while the field is empty")
  ok(low.scripts.OnEnter, "no tooltip on the text field")
  -- typing: Enter saves the cleaned text and the default text goes away
  low:SetFocus(); low:SetText("Mana | low\n")
  ns.RefreshOptions(); eq(low:GetText(), "Mana | low\n", "a refresh overwrote the typing")
  low.scripts.OnEnterPressed(low)
  eq(ns.db.oomLowText, "Mana low"); eq(low:GetText(), "Mana low"); ok(not low:HasFocus())
  ok(hint.shown == false, "default text over the own text")
  -- emptied and left: back to the addon's text
  low:SetFocus(); low:SetText(""); low:ClearFocus()
  eq(ns.db.oomLowText, "", "emptied"); ok(hint.shown ~= false, "default text not back")
  -- Escape puts the saved text back
  ns.db.oomLowText = "kept"; low:SetFocus(); low:SetText("typo"); low.scripts.OnEscapePressed(low)
  eq(low:GetText(), "kept"); eq(ns.db.oomLowText, "kept")
  -- typing, then another profile: the typing is dropped, nothing lands in the new profile
  low:SetFocus(); low:SetText("for Shared")
  ns.Profiles.Use("own")
  ok(not low:HasFocus(), "field kept the focus across a profile switch")
  eq(ns.db.oomLowText, "kept", "typing saved into the other profile")
  eq(low:GetText(), "kept")
  ns.Profiles.Use("shared")
  eq(ns.db.oomLowText, "kept", "typing saved after all")
  -- the same after a reset of the profile in use
  low:SetFocus(); low:SetText("before the reset")
  ns.Profiles.Reset()
  ok(not low:HasFocus(), "field kept the focus across a reset")
  eq(ns.db.oomLowText, "", "typing saved into the reset profile")
  -- warning switched off: focus is given up at once, the field is greyed
  ns.db.oomLow = false; ns.RefreshOptions()
  low:SetFocus()
  ok(not low:HasFocus(), "typing into a field of a switched-off warning")
  eq(low.alpha, 0.5, "field not greyed")
  ns.db.oomChat = "off"; ns.db.oomLow = true
end)

-- seen in game, 16 Dec (1.1.0 test build, after /fmf selftest): sizes and text widths of the frame
-- on the screen read back as secret numbers; a language change then stopped half way
test("1.1.0: secret sizes of the frame on the screen: language change, unlock, drag and selftest still work", function()
  local ns = M.load({ locked = false, barFree = true }, { secretGeometry = true })
  M.state.manaPct = 0.8; M.tick()
  ns.ToggleOptions(true)
  OptDD(ns, "auto")[1].Select("deDE")
  eq(ns.L.btnLock, "Sperren", "language not switched")
  local a = FullManaForeverAnchor
  eq(a.lockBtn.text, ns.L.btnLock, "lock button keeps the old language")
  ok(a.lockBtn.w and a.lockBtn.w >= 60, "lock button width lost")
  -- a dropped frame keeps the place the game gave it, also over /reload
  a.scripts.OnDragStart(a)
  a:ClearAllPoints(); a:SetPoint("CENTER", UIParent, "CENTER", 120, -40)
  a.scripts.OnDragStop(a)
  eq(ns.db.point[1], "CENTER"); eq(ns.db.point[4], 120); eq(ns.db.point[5], -40)
  -- the text boxes: a drag with a secret place keeps the old place, without an error
  local boxes = 0
  for _, o in ipairs(M.all) do
    if o.scripts and o.scripts.OnDragStop and o.parent == UIParent and o.kind == "Frame" and o.h == 16 and not o.name then
      boxes = boxes + 1
      o.secretGeo = true
      local before = ns.db.textPoints and next(ns.db.textPoints)
      o.scripts.OnDragStop(o)
      eq(ns.db.textPoints and next(ns.db.textPoints), before, "text box place saved from a secret")
      o.secretGeo = nil
    end
  end
  ok(boxes > 0, "no text box found")
  ns.FreeBar(false); ns.FreeBar(true)
  M.tick()
  M.printed = {}
  SlashCmdList.FULLMANAFOREVER("selftest")
  local all = table.concat(M.printed, "\n")
  ok(all:find("No errors", 1, true) or all:find("Keine Fehler", 1, true), "selftest errors: " .. all)
end)

-- 1.1.2: "Default: X" and, on a greyed row, "Needs: ..." in the tooltips of the settings ---------
local function settingFrames()
  local win, out = _G.FullManaForeverOptions, {}
  for _, f in ipairs(M.all) do
    if f.scripts.OnEnter and f.tipInfo then
      local p, inWin = f.parent, false
      while p do if p == win then inWin = true end p = p.parent end
      if inWin then out[#out + 1] = f end
    end
  end
  return out
end
local function hover(f)
  GameTooltip.lines, GameTooltip.text = nil, nil
  f.scripts.OnEnter(f)
  return GameTooltip.lines or {}
end
local function lineWith(lines, prefix)
  for _, l in ipairs(lines) do
    if l:sub(1, #prefix) == prefix then return l:sub(#prefix + 1) end
  end
end
local function needsPrefix(ns) return (ns.L.tipNeeds:gsub("%%s", "")) end
local function defaultPrefix(ns) return (ns.L.tipDefault:gsub("%%s", "")) end

test("1.1.2: every greyed row of the settings says what it needs; a usable row says nothing of it", function()
  local ns = M.load({ showIcons = false, showBar = false, regenText = false, fsr = false, manaTextOn = false,
    onlyCombat = true, oomChat = "off", potionSound = false, drinkHint = false, fullTimer = false,
    enabled = { potion = false, rune = false, gem = false, herb = false, gear = false, spell = false } })
  ns.ToggleOptions(true)
  local np, greyed = needsPrefix(ns), 0
  for _, tab in ipairs({ 1, 2, 3, 4 }) do
    ns.ShowOptionsTab(tab)
    for _, f in ipairs(settingFrames()) do
      local info = f.tipInfo
      local lines = hover(f)
      local n = lineWith(lines, np)
      if info.active and not info.active() then
        greyed = greyed + 1
        ok(n and n ~= "", "greyed row without a Needs line: " .. tostring(GameTooltip.text))
      else
        ok(not n, "Needs line on a usable row: " .. tostring(GameTooltip.text))
      end
    end
  end
  ok(greyed > 40, "too few greyed controls: " .. greyed)
  -- every control that is greyed in this state carries its needs (none greyed without them)
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    local off = (w.IsEnabled and not w:IsEnabled()) or (w.minus and w.label.color and w.label.color[1] == 0.6)
    if off and not w.noDefault then
      ok(w.tipInfo and w.tipInfo.active and not w.tipInfo.active(), "greyed without Needs: " ..
        tostring(w.text or (w.label and w.label.text)))
    end
  end
  -- the names as labelled, only the missing ones
  local L = ns.L
  local function needsOf(text)
    for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
      if (w.label and (w.label.text == text or w.label.text == text .. ":")) then return w.tipInfo.needs() end
    end
  end
  eq(needsOf(L.optCdShow), L.optShowIcons)
  eq(needsOf(L.optFullTimerCombat), L.optRegen .. ", " .. L.optFullTimer)
  eq(needsOf(L.optDrinkAt), L.optRegen .. ", " .. L.optDrinkHint)
  eq(needsOf(L.optBarFree), L.optUnlock .. ", " .. L.optBar)
  ns.db.regenText = true; ns.RefreshOptions()
  eq(needsOf(L.optFullTimerCombat), L.optFullTimer, "a met condition still named")
end)

test("1.1.2: every setting's tooltip names its default as the control shows it; buttons have none", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local L, dp = ns.L, defaultPrefix(ns)
  local n = 0
  local function shown(w)
    if w.getText then return w.text end
    if w.fmt then return w.value.text end
    if w.get then return w:GetChecked() and L.valOn or L.valOff end
  end
  -- fresh settings are the defaults: each Default line is what its control shows now
  local widgets = M.upvalue(ns.RefreshOptions, "widgets")
  for _, w in ipairs(widgets) do
    if w.tipInfo and w.tipInfo.default then
      n = n + 1
      eq(w.tipInfo.default(), shown(w), "default of " .. tostring(w.title or w.text or (w.label and w.label.text)))
    end
  end
  ok(n > 40, "too few defaults: " .. n)
  -- the three text sizes: 100 %, 130 %, 100 %
  local sizes = {}
  for _, w in ipairs(widgets) do if w.title == L.optTextSize then sizes[#sizes + 1] = w.tipInfo.default() end end
  eq(table.concat(sizes, " "), "100% 130% 100%")
  -- changed settings: the Default line stays the default, on every part of the control
  for _, w in ipairs(widgets) do
    if w.minus and w.label.text == L.optCdShow .. ":" then
      ns.db.cdShow = 30; ns.RefreshOptions()
      eq(w.value.text, "30 s")
      for _, f in ipairs({ w.minus, w.plus, w.valueBtn }) do eq(lineWith(hover(f), dp), "5 s") end
    end
  end
  ns.db.showIcons = false; ns.db.barStyle = "markers"; ns.db.vertical = true; ns.RefreshOptions()
  for _, f in ipairs(settingFrames()) do
    local t = GameTooltip.text
    local d = lineWith(hover(f), dp)
    if f.tipInfo.default then ok(d, "no Default line: " .. tostring(GameTooltip.text)) end
  end
  -- the defaults of each row, in the profile's defaults table
  local D = ns.DEFAULTS
  eq(D.cdShow, 5); eq(D.fsrScale, 1.3); eq(D.manaScale, 1); eq(D.regenScale, 1)
  -- buttons: no Default line
  for _, f in ipairs(M.all) do
    if f.kind == "Button" and f.text == L.optReset and f.scripts.OnEnter then
      ok(not lineWith(hover(f), dp), "a button has a default")
    end
  end
end)

test("1.1.2: 'Show icons early' is greyed while 'Show icons' is off", function()
  local ns = M.load({ showIcons = false })
  ns.ToggleOptions(true)
  local cd
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label.text == ns.L.optCdShow .. ":" then cd = w end
  end
  ok(cd, "stepper not found")
  ok(not cd.plus:IsEnabled() and not cd.minus:IsEnabled(), "usable while Show icons is off")
  eq(cd.label.color[1], 0.6, "label not grey")
  ns.db.showIcons = true; ns.RefreshOptions()
  ok(cd.plus:IsEnabled(), "still greyed with Show icons on")
end)

test("1.1.2: tooltips fill item and spell names from the game when they open", function()
  local ns = M.load(nil, { class = "WARLOCK" })
  local asked = {}
  C_Item.RequestLoadItemDataByID = function(id) asked[id] = true end
  ns.ToggleOptions(true)
  ok(asked[275688] and asked[12662], "item names not asked for when the settings open")
  local margin
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.minus and w.label.text == ns.L.optMargin .. ":" then margin = w end
  end
  local text = table.concat(hover(margin.minus), "\n")
  ok(text:find("Item275688", 1, true), "item name not from the game: " .. text)
  ok(text:find("Life Tap", 1, true), "English fallback missing: " .. text)
  -- the game knows the spell later: the next opening of the tooltip has it
  _G.C_Spell = { GetSpellName = function(id) if id == 1454 then return "Aderlass" end end }
  text = table.concat(hover(margin.minus), "\n")
  ok(text:find("Aderlass", 1, true) and not text:find("{", 1, true), "name not filled at opening: " .. text)
  _G.C_Spell = nil
end)

test("1.1.2: the item list names the defaults: a switch off for items that wait for a tick, a spell's own threshold", function()
  local ns = M.load(nil, { class = "MAGE" })
  _G.C_Spell = { GetSpellName = function(id) return "Spell" .. id end }
  ns.ToggleLibrary(true)
  local rows = M.upvalue(ns.RebuildLibrary, "rows") or M.upvalue(M.upvalue(ns.RebuildLibrary, "BuildContent"), "rows")
  local dp = defaultPrefix(ns)
  local seenOff, seenOn, seenSpell = false, false, false
  for _, r in ipairs(rows) do
    if r.frame.shown and r.it then
      local d = lineWith(hover(r.cb), dp)
      if r.it.defaultOff then eq(d, ns.L.valOff, "defaultOff item"); seenOff = true
      else eq(d, ns.L.valOn); seenOn = true end
    elseif r.frame.shown and r.sp and r.sp.key == "evocation" then
      eq(lineWith(hover(r.minus), dp), ns.L.libSpellThr:format(35))
      seenSpell = true
    end
  end
  _G.C_Spell = nil
  ok(seenOff and seenOn and seenSpell, "rows not found")
end)

test("1.1.2: a Default line whose value cannot be worked out is left out, never shown as Off", function()
  local ns = M.load(nil)
  ns.ToggleOptions(true)
  local cb, st, dd
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.tipInfo and w.tipInfo.default then
      if w.getText and not dd then dd = w
      elseif w.fmt and not st then st = w
      elseif not w.getText and not w.fmt and w.get and not cb then cb = w end
    end
  end
  ok(cb and st and dd, "controls not found")
  for _, w in ipairs({ cb, st, dd }) do
    local f = function() error("broken") end
    if w.getText then w.getText = f else w.get = f end
    eq(w.tipInfo.default(), nil, "a broken getter still gives a Default line")
    ok(not lineWith(hover(w.minus or w), defaultPrefix(ns)), "Default line shown for a broken getter")
  end
  -- "not Off" for a list where every value but Off counts
  ns.db.oomChat = "off"; ns.RefreshOptions()
  local L = ns.L
  for _, w in ipairs(M.upvalue(ns.RefreshOptions, "widgets")) do
    if w.label and w.label.text == L.optOomLow then eq(w.tipInfo.needs(), L.tipNotOff:format(L.optOom)) end
  end
end)

test("1.1.2: labels get the language's colon (French: a no-break space before it); a label ending in = gets none", function()
  local ns = M.load(nil, { locale = "frFR" })
  ns.ToggleOptions(true)
  local L = ns.L
  eq(L.colon, "\194\160:", "French colon")
  local labels, checked = {}, 0
  for _, f in ipairs(M.all) do
    if f.kind == "FontString" and type(f.text) == "string" then labels[f.text] = true end
  end
  for _, key in ipairs({ "optStrategy", "optLayout", "optGrow", "optBarPos", "optLang", "optOutCombat", "optCdShow", "optFade", "profLabel" }) do
    ok(labels[L[key] .. L.colon], "no French colon after " .. key .. ": " .. L[key])
    ok(not labels[L[key] .. ":"], "plain colon after " .. key)
    checked = checked + 1
  end
  -- every label the settings build with a colon uses the language's one
  for text in pairs(labels) do
    if text:sub(-1) == ":" and not text:find("|", 1, true) then
      ok(text:sub(-3) == "\194\160:" or text == ":", "label with a plain colon: " .. text)
    end
  end
  -- a stepper label that ends in "=" gets no colon (any language)
  local mk = M.upvalue(M.upvalue(ns.ToggleOptions, "Build"), "Stepper")
  ok(mk, "Stepper not found")
  local s = mk(_G.FullManaForeverOptions, 20, "Mana <=", function() return 1 end, function() end,
    { step = 1, lo = 0, hi = 2, fmt = tostring })
  eq(s.label.text, "Mana <=")
  -- the days in the profiles window: one day, more days
  local seen = M.upvalue(M.upvalue(ns.ToggleProfiles, "BuildProfiles"), "SeenText")
  M.state.now = 1000000
  eq(seen(1000000 - 86400), L.seenDay:format(1))
  eq(seen(1000000 - 3 * 86400), L.seenDays:format(3))
end)
