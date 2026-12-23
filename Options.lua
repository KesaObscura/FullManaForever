-- Full Mana Forever - options window.
-- Built without Blizzard templates on purpose: templates change between client
-- versions, and Forever is a moving target. Everything here is plain frames.

local _, ns = ...
local L = ns.L
local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local win, panelButton
local widgets = {}        -- options widgets that need Refresh()
local groupRows = {}      -- consumable groups in the window: { cb, st, i, placed }
local groupTail           -- { frame, dx }: what follows the last group (rune margin)
local registry = widgets  -- where the widget helpers register (see WithRegistry)
local openList            -- the dropdown list that is open right now (only one at a time)
local edits = {}          -- text fields of the settings: a tab switch takes their focus
-- windows that open over the settings (item list, profiles): one at a time, the settings dimmed
local popups = {}         -- [key] = frame

-- Esc closes the windows the game finds by name in UISpecialFrames. In game a frame created
-- with a name an older frame already has does not take over that name, so after a language
-- change (all windows built anew) Esc looked at the old, hidden frames. Each window sets its
-- name to itself when it is built and again when it opens, and is put on the list.
local function EscListed(frame, name)
  if not frame then return end
  if _G[name] ~= frame then _G[name] = frame end
  if not UISpecialFrames then return end
  for _, n in ipairs(UISpecialFrames) do if n == name then return end end
  table.insert(UISpecialFrames, name)
end
local popupClosedAt, winHiddenAt -- GetTime() of the last close: Esc closes one window per press
local UpdateShade, OnSettingsShown

local W, PAD = 520, 16
-- fixed columns inside a settings column: every dropdown has the same width and left
-- edge, stepper values start where dropdown texts start, -/+ buttons right after them
local DD_W = 230
local VALUE_X = W - PAD - DD_W + 10
-- a stepper reads "◄ [ 48 ] ►" (0.9.11): arrow, the number in a field, arrow
local MINUS_X, FIELD_X, FIELD_W = VALUE_X, VALUE_X + 26, 52
local PLUS_X = FIELD_X + FIELD_W + 4
local Skin = ns.Skin
local GOLD, WHITE, GREY = Skin.GOLD, Skin.WHITE, Skin.GREY

------------------------------------------------------------------------
-- widget helpers
------------------------------------------------------------------------
-- labels in gold, values in white, like the game's own settings (0.9.11)
local function Label(parent, text, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  fs:SetJustifyH("LEFT")
  fs:SetText(text or "")
  return fs
end

local function FitWidth(b, minW)
  local fs = b:GetFontString()
  if fs and fs.GetStringWidth then
    local need = math.ceil(fs:GetStringWidth() or 0) + 20
    b:SetWidth(math.max(minW, need))
  end
end

-- tooltip on hover: title in white, explanation wrapped below. Also on greyed-out
-- buttons: the tooltip says what the setting does even while it cannot be used
-- tooltips of the settings and the item list sit beside the window, level with the control,
-- on the side with more room, so they never cover what they explain
function ns.PlaceTip(owner)
  local win = owner
  while win.GetParent and win:GetParent() and win:GetParent() ~= UIParent do win = win:GetParent() end
  local l, r, top = win.GetRight and win:GetLeft(), win.GetRight and win:GetRight(), owner:GetTop()
  local ui = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
  local sw = UIParent.GetWidth and UIParent:GetWidth()
  if not (l and r and top and ui and sw) or win == owner then
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    return
  end
  local ws, os = win:GetEffectiveScale() / ui, owner:GetEffectiveScale() / ui
  l, r, top = l * ws, r * ws, top * os
  if math.max(sw - r, l) < 200 then GameTooltip:SetOwner(owner, "ANCHOR_RIGHT") return end
  GameTooltip:SetOwner(owner, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  if sw - r >= l then
    GameTooltip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r + 4, top)
  else
    GameTooltip:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l - 4, top)
  end
end

-- a control's tooltip lines under its text (info, shared by every part of the control):
-- default() = its default value as the control shows it; while active() is false (the control
-- is greyed) needs() names what it needs, as labelled
local function TipExtra(info)
  if type(info) ~= "table" then return end
  if info.default then
    local ok, d = pcall(info.default)
    if ok and d ~= nil and d ~= "" then GameTooltip:AddLine(L.tipDefault:format(d), 0.6, 0.6, 0.6, true) end
  end
  if info.active and info.needs and not info.active() then
    local n = type(info.needs) == "function" and info.needs() or info.needs
    if n and n ~= "" then GameTooltip:AddLine(L.tipNeeds:format(n), 1, 0.45, 0.3, true) end
  end
end

local function Tip(frame, title, text, info)
  if not text then return end
  if frame.SetMotionScriptsWhileDisabled then frame:SetMotionScriptsWhileDisabled(true) end
  frame.tipInfo = info or frame.tipInfo
  frame:SetScript("OnEnter", function(self)
    ns.PlaceTip(self)
    GameTooltip:SetText(title, 1, 1, 1)
    GameTooltip:AddLine(ns.FillNames(text), 0.82, 0.82, 0.82, true)
    TipExtra(self.tipInfo)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- a mouse area over a text, so the text itself can carry a tooltip
local function TipArea(parent, fs, title, text, info)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(fs)
  f:EnableMouse(true)
  Tip(f, title, text, info)
  if info then fs.tipInfo = info end
  return f
end

-- the same tooltip on a setting's label and on its control (dropdown, ...)
local function TipBoth(parent, label, widget, title, text)
  widget.tipInfo = widget.tipInfo or {}
  TipArea(parent, label, title, text, widget.tipInfo)
  Tip(widget, title, text, widget.tipInfo)
end

-- what a greyed control needs: { label, on() } pairs, each label exactly as the settings show it
local function AllOn(reqs)
  return function()
    for _, r in ipairs(reqs) do if not r[2]() then return false end end
    return true
  end
end
local function Missing(reqs)
  return function()
    local t = {}
    for _, r in ipairs(reqs) do if not r[2]() then t[#t + 1] = r[1] end end
    return table.concat(t, ", ")
  end
end
local function SetNeeds(info, reqs)
  info.active, info.needs = AllOn(reqs), Missing(reqs)
  return info.active
end

-- a flat button: dropdown bodies and list rows
local function PlainButton(parent, text, w, h)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 22)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.12)
  b:SetNormalFontObject("GameFontHighlightSmall")
  b:SetHighlightFontObject("GameFontHighlightSmall")
  b:SetDisabledFontObject("GameFontDisableSmall")
  b:SetText(text)
  FitWidth(b, w)
  return b
end

-- an action button: the red button of the game's dialogs
local function Button(parent, text, w, h)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 22)
  Skin.RedButton(b)
  b:SetNormalFontObject("GameFontNormalSmall")
  b:SetHighlightFontObject("GameFontHighlightSmall")
  b:SetDisabledFontObject("GameFontDisableSmall")
  b:SetText(text)
  FitWidth(b, w)
  return b
end

-- a small square button with ◄ or ►; "-" / "+" when the client lacks the textures
local function ArrowButton(parent, dir, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size or 22, size or 22)
  if not Skin.Arrow(b, dir) then
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.16, 0.15, 0.13, 0.95)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.2)
    b:SetNormalFontObject("GameFontHighlightSmall")
    b:SetText(dir < 0 and "-" or "+")
  end
  return b
end

-- the close button of a window: the game's red one, else "X"
local function CloseButton(parent)
  return Skin.Close(parent) or PlainButton(parent, "X", 22)
end

local function Check(parent, text, get, set, tip, enabledIf)
  local cb = CreateFrame("CheckButton", nil, parent)
  cb:SetSize(24, 24)
  if not Skin.Check(cb) then
    cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    -- a greyed-out box shows a grey tick, not the bright one
    cb:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
  end
  cb.label = Label(parent, text)
  cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
  -- the label is part of the button: it toggles the box and shows the tooltip
  cb:SetHitRectInsets(0, -math.ceil((cb.label:GetStringWidth() or 0) + 4), 0, 0)
  cb.get, cb.tipInfo = get, {}
  if type(enabledIf) == "table" then enabledIf = SetNeeds(cb.tipInfo, enabledIf) end
  Tip(cb, text, tip, cb.tipInfo)
  cb:SetScript("OnClick", function(self)
    set(self:GetChecked() and true or false)
    ns.RefreshOptions()
  end)
  cb.Refresh = function()
    cb:SetChecked(get() and true or false)
    if enabledIf then
      local on = enabledIf() and true or false
      cb:SetEnabled(on)
      cb:SetAlpha(on and 1 or 0.6)
      local c = on and GOLD or GREY
      cb.label:SetTextColor(c[1], c[2], c[3])
    end
  end
  registry[#registry + 1] = cb
  return cb
end

local function Edit(parent, w)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(w, 20)
  e:SetAutoFocus(false)
  e:SetFontObject("ChatFontNormal")
  e:SetNumeric(true)
  e:SetMaxLetters(7)
  e:SetTextInsets(5, 5, 0, 0)
  Skin.Field(e) -- the same field as the steppers' numbers (0.9.11)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  return e
end

-- "Label:      value [-] [+]" with the value and the buttons in fixed columns.
-- x = where the label starts (the caller places it there). o: step, lo, hi, fmt, tip,
-- next(v, dir) for steppers that do not simply add a step (bar length).
local function Stepper(parent, x, text, get, set, o)
  local s = { x = x, title = o.title or text, get = get, fmt = o.fmt, tipInfo = {} }
  -- "Spells at mana <=" ends in a sign already: no colon after it (L.colon: " :" in French)
  s.label = Label(parent, (text == "" or text:sub(-1) == "=") and text or (text .. L.colon))
  -- "◄ [value] ►": the value sits in a field, so it reads as something you can type into
  s.field = CreateFrame("Frame", nil, parent)
  s.field:SetSize(FIELD_W, 20)
  s.field:SetPoint("LEFT", s.label, "LEFT", FIELD_X - x, 0)
  Skin.Field(s.field)
  s.value = Label(s.field, "", "GameFontHighlight")
  s.value:SetPoint("CENTER", s.field, "CENTER", 0, 0)
  s.minus = ArrowButton(parent, -1)
  s.plus = ArrowButton(parent, 1)
  s.minus:SetPoint("LEFT", s.label, "LEFT", MINUS_X - x, 0)
  s.plus:SetPoint("LEFT", s.label, "LEFT", PLUS_X - x, 0)
  if o.tip then
    local title = o.title or text
    TipArea(parent, s.label, title, o.tip, s.tipInfo)
    Tip(s.minus, title, o.tip, s.tipInfo)
    Tip(s.plus, title, o.tip, s.tipInfo)
  end
  local function step(v, dir)
    if o.next then return o.next(v, dir) end
    local hi = type(o.hi) == "function" and o.hi() or o.hi
    return tonumber(("%.2f"):format(math.min(hi, math.max(o.lo, v + dir * o.step))))
  end
  local function change(dir)
    local v = get()
    local nv = step(v, dir)
    if nv ~= v then set(nv) end
    ns.RefreshOptions()
  end
  s.minus:SetScript("OnClick", function() change(-1) end)
  s.plus:SetScript("OnClick", function() change(1) end)
  -- a click on the value lets you type it (0.9.6: a bar length matched to a unit frame took up
  -- to 80 clicks). o.scale: 100 for percent values; o.input(n) for steppers with own rules;
  -- otherwise the typed number is kept within lo..hi, exact (not rounded to the step: sizes
  -- typed to match another addon's frame)
  s.valueBtn = CreateFrame("Button", nil, parent)
  s.valueBtn:SetAllPoints(s.field)
  -- the title is the setting's name also where the stepper has no label of its own
  Tip(s.valueBtn, o.title or text, (o.tip and (o.tip .. "\n\n") or "") .. L.tipTypeValue, s.tipInfo)
  s.edit = CreateFrame("EditBox", nil, parent)
  s.edit:SetSize(FIELD_W, 20)
  s.edit:SetPoint("LEFT", s.field, "LEFT", 0, 0)
  s.edit:SetAutoFocus(false)
  s.edit:SetFontObject("ChatFontNormal")
  s.edit:SetMaxLetters(6)
  s.edit:SetTextInsets(4, 4, 0, 0)
  local ebg = s.edit:CreateTexture(nil, "BACKGROUND")
  ebg:SetAllPoints()
  ebg:SetColorTexture(0, 0, 0, 0.8)
  s.edit:Hide()
  edits[#edits + 1] = s.edit
  Tip(s.edit, o.title or text, L.tipTypeValue, s.tipInfo)
  local function closeEdit()
    s.edit:ClearFocus(); s.edit:Hide(); s.value:Show()
  end
  local function typed(n)
    if o.input then return o.input(n) end
    local v = math.floor(n + 0.5) / (o.scale or 1)
    local hi = type(o.hi) == "function" and o.hi() or o.hi
    return tonumber(("%.2f"):format(math.min(hi, math.max(o.lo, v))))
  end
  s.edit:SetScript("OnEnterPressed", function(self)
    local n = tonumber(((self:GetText() or ""):gsub(",", "."):gsub("[^%d%.%-]", "")))
    closeEdit()
    if n then
      local v = typed(n)
      if v ~= nil and v ~= get() then set(v) end
    end
    ns.RefreshOptions()
  end)
  s.edit:SetScript("OnEscapePressed", closeEdit)
  s.edit:SetScript("OnEditFocusLost", closeEdit)
  s.valueBtn:SetScript("OnClick", function()
    local v = get() or 0
    s.edit:SetText(tostring(math.floor(v * (o.scale or 1) + 0.5)))
    s.value:Hide(); s.edit:Show(); s.edit:SetFocus(); s.edit:HighlightText()
  end)
  local buttons = { { s.minus, -1 }, { s.plus, 1 } } -- made once, not on every refresh
  s.Refresh = function()
    local v = get()
    s.value:SetText(o.fmt(v))
    -- a button that would not change anything is greyed out
    for _, b in ipairs(buttons) do
      local on = step(v, b[2]) ~= v
      b[1]:SetEnabled(on)
      b[1]:SetAlpha(on and 1 or 0.35)
    end
  end
  registry[#registry + 1] = s
  return s
end

-- One list is open at a time. It closes on a click anywhere else, when its dropdown is greyed
-- or hidden, when a window opens over the settings and when the settings close.
local function CloseList()
  local l = openList
  openList = nil
  if l then l:Hide() end
end
ns.CloseList = CloseList
-- a click anywhere: the game tells every frame that asks (not every client has this)
local mouseWatch = CreateFrame("Frame")
local globalMouse = pcall(mouseWatch.RegisterEvent, mouseWatch, "GLOBAL_MOUSE_DOWN")
mouseWatch:SetScript("OnEvent", function()
  local l = openList
  if l and not (l:IsMouseOver() or (l.dd and l.dd:IsMouseOver())) then CloseList() end
end)
-- without it: a click anywhere in the window the list belongs to closes the list
local catcher
local function ShowCatcher(dd)
  if globalMouse then return end
  local top = dd
  while top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
  if not catcher then
    catcher = CreateFrame("Frame")
    catcher:EnableMouse(true)
    catcher:SetScript("OnMouseDown", CloseList)
  end
  catcher:SetParent(top)
  catcher:SetFrameStrata(top:GetFrameStrata())
  catcher:SetFrameLevel((top:GetFrameLevel() or 1) + 45)
  catcher:ClearAllPoints()
  catcher:SetAllPoints(top)
  catcher:Show()
end
local function HideCatcher()
  if catcher then catcher:Hide() end
end

-- Blizzard-style dropdown: a button that opens a list below it.
-- dd.Select(value) is what a click on a list row does (also used by the tests).
local function Dropdown(parent, width, entries, getText, onPick)
  local dd = PlainButton(parent, " ", width)
  dd:SetWidth(width)
  Skin.Field(dd)
  dd.entries = entries
  dd.getText, dd.tipInfo = getText, {}
  local fs = dd:GetFontString()
  if fs then
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", 10, 0)
    fs:SetPoint("RIGHT", -24, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
  end
  if not Skin.DropArrow(dd) then
    local arrow = dd:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    arrow:SetSize(12, 12)
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetRotation(-math.pi / 2)
  end

  local list = CreateFrame("Frame", nil, dd)
  list.ddList = true -- its rows are the choices; the dropdown itself carries the tooltip
  list:SetFrameStrata("FULLSCREEN_DIALOG")
  list:SetPoint("TOPRIGHT", dd, "BOTTOMRIGHT", 0, -2)
  list:SetClampedToScreen(true) -- near the bottom of the screen the list moves up
  list:EnableMouse(true)
  local lbg = list:CreateTexture(nil, "BACKGROUND")
  lbg:SetAllPoints()
  lbg:SetColorTexture(Skin.BG[1], Skin.BG[2], Skin.BG[3], 0.98)
  Skin.Edge(list, Skin.EDGE, 1)
  list:Hide()
  list.dd = dd
  dd.list = list
  list:SetScript("OnHide", function()
    if openList == list then openList = nil end
    if not openList then HideCatcher() end
  end)

  function dd.Select(value)
    CloseList()
    onPick(value)
  end

  local rows, maxW = {}, width
  for i, e in ipairs(entries) do
    local r = PlainButton(list, e.text, width, 20)
    local rfs = r:GetFontString()
    if rfs then
      rfs:ClearAllPoints()
      rfs:SetPoint("LEFT", 10, 0)
    end
    r:SetPoint("TOPLEFT", list, "TOPLEFT", 2, -2 - (i - 1) * 21)
    r:SetScript("OnClick", function() dd.Select(e.value) end)
    maxW = math.max(maxW, r:GetWidth())
    rows[i] = r
  end
  for _, r in ipairs(rows) do r:SetWidth(maxW) end
  list:SetSize(maxW + 4, #entries * 21 + 3)

  dd:SetScript("OnClick", function()
    if list:IsShown() then CloseList() return end
    CloseList()
    if not dd:IsEnabled() then return end
    openList = list
    list:Show()
    ShowCatcher(dd)
  end)
  dd:SetScript("OnHide", function() list:Hide() end)
  dd.Refresh = function()
    local text = getText()
    if text ~= dd.text then
      dd.text = text
      dd:SetText(text)
    end
  end
  registry[#registry + 1] = dd
  return dd
end

-- a section header: white text with the game's divider under it (0.9.11)
local function Header(parent, text)
  local fs = Label(parent, text, _G.GameFontHighlightMedium and "GameFontHighlightMedium" or "GameFontHighlight")
  local line = Skin.Divider(parent)
  line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
  line:SetPoint("RIGHT", parent, "RIGHT", -PAD, 0)
  return fs
end

local function ItemName(id)
  local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not name and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  return name or L.itemFallback:format(id)
end

-- runs fn with the widget helpers registering into t; the options registry is restored
-- even if fn fails, so one bad build cannot break the options window
local function WithRegistry(t, fn)
  local prev = registry
  registry = t
  local ok, err = pcall(fn)
  registry = prev
  if not ok then error(err, 0) end
end

ns.UI = {
  Label = Label, Button = Button, PlainButton = PlainButton, ArrowButton = ArrowButton, CloseButton = CloseButton, Check = Check, Edit = Edit, Dropdown = Dropdown, Tip = Tip, TipBoth = TipBoth, TipExtra = TipExtra,
  ItemName = ItemName, WithRegistry = WithRegistry,
}

------------------------------------------------------------------------
-- window
------------------------------------------------------------------------
local Build

-- Every group takes two lines: its switch and the status under it ("Major Mana Potion x5: ...",
-- "none in bags"); rows do not jump when a group is switched off (0.9.5).
-- Each row hangs on the one above.
local GROUP_FULL = 42
local EXTRA_H = 30 -- a group's own setting (rune health, spell mana) on the row under it
local function PlaceGroups(force)
  local changed = force
  for _, r in ipairs(groupRows) do
    if not r.placed then changed = true end
  end
  if not changed then return end
  for k, r in ipairs(groupRows) do
    r.placed = true
    r.st:ClearAllPoints()
    r.st:SetPoint("TOPLEFT", r.cb, "TOPLEFT", 30, -20)
    r.st:SetWidth(W - 2 * PAD - 30)
    local below, bx, gap = r.cb, 0, GROUP_FULL
    -- the group's own settings sit right under it, indented like a status line, one per row
    for n, e in ipairs(r.extras or {}) do
      e:ClearAllPoints()
      if n == 1 then
        e:SetPoint("TOPLEFT", r.cb, "TOPLEFT", 30, -gap + 4)
      else
        e:SetPoint("TOPLEFT", below, "TOPLEFT", 0, -EXTRA_H)
      end
      below, bx, gap = e, -30, EXTRA_H
    end
    local nextRow = groupRows[k + 1]
    local f, dx = nextRow and nextRow.cb, 0
    if not nextRow and groupTail then f, dx = groupTail.frame, groupTail.dx end
    if f then
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", below, "TOPLEFT", dx + bx, -gap)
    end
  end
end

-- only a language change builds the window anew (every text changes)
local function Rebuild()
  local point
  if win then
    point = { win:GetPoint() }
    win:Hide()
  end
  win = nil
  wipe(widgets)
  wipe(edits)
  wipe(groupRows)
  groupTail = nil
  Build()
  if point and point[1] then
    win:ClearAllPoints()
    win:SetPoint(point[1], UIParent, point[3], point[4], point[5])
  end
  win:Show()
  ns.RefreshOptions()
end

Build = function()
  -- every getter and setter reads the profile in use now, so a profile switch only refreshes
  -- the window instead of building ~400 new frames that are never freed (0.9.2)
  -- AtDefaults(fn) runs fn with db reading the defaults: the tooltips' "Default:" line shows
  -- what the control would show there
  local src
  local db = setmetatable({}, {
    __index = function(_, k) return (src or ns.db)[k] end,
    __newindex = function(_, k, v) ns.db[k] = v end,
  })
  local function AtDefaults(fn)
    src = ns.DEFAULTS
    local ok, v = pcall(fn)
    src = nil
    return ok, v
  end
  win = CreateFrame("Frame", "FullManaForeverOptions", UIParent)
  -- its own place, kept for the account (0.9.1): the centre covered the icons while placing
  -- them. First time: at the right edge, away from the icons in the middle
  local op = ns.acct.optPoint
  if type(op) == "table" and type(op[1]) == "number" and type(op[2]) == "number" then
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", op[1], op[2])
  else
    win:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
  end
  win:SetFrameStrata("DIALOG")
  win:SetToplevel(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:SetClampedToScreen(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local l, t = self:GetLeft(), self:GetTop()
    if l and t then ns.acct.optPoint = { l, t } end
  end)
  win:Hide()
  -- in game a new frame does not take over a name an older one already has (the language
  -- change builds the windows anew): the name is set here, else Esc looks at the old frame
  EscListed(win, "FullManaForeverOptions")

  Skin.Window(win, 38, { portrait = Skin.LOGO })
  local T = Skin.Top(win) -- the content moves below a title band inside the window

  -- while the item list or the profiles window is open over the settings, the settings are
  -- dimmed and take no clicks: only one window can be used at a time
  local shade = CreateFrame("Frame", nil, win)
  shade:SetAllPoints()
  shade:SetFrameLevel((win:GetFrameLevel() or 1) + 50)
  shade:EnableMouse(true)
  local shadeTex = shade:CreateTexture(nil, "OVERLAY")
  shadeTex:SetAllPoints()
  shadeTex:SetColorTexture(0, 0, 0, 0.6)
  -- a small question over the settings before a reset (0.9.1)
  local ask = CreateFrame("Frame", nil, win)
  ask:SetAllPoints()
  ask:SetFrameLevel((win:GetFrameLevel() or 1) + 60)
  ask:EnableMouse(true) -- nothing behind it can be clicked meanwhile
  local askBg = ask:CreateTexture(nil, "BACKGROUND")
  askBg:SetAllPoints()
  askBg:SetColorTexture(0, 0, 0, 0.85)
  local askText = Label(ask, "", "GameFontHighlight")
  askText:SetPoint("CENTER", 0, 18)
  askText:SetWidth(360)
  askText:SetJustifyH("CENTER")
  local askYes = Button(ask, L.yes, 100)
  askYes:SetPoint("TOPRIGHT", askText, "BOTTOM", -6, -14)
  local askNo = Button(ask, L.no, 100)
  askNo:SetPoint("TOPLEFT", askText, "BOTTOM", 6, -14)
  askNo:SetScript("OnClick", function() ask:Hide() end)
  Tip(askNo, L.no, L.tipNo)
  Tip(askYes, L.yes, L.confirmReset)
  ask:Hide()
  function ns.Confirm(text, action)
    CloseList()
    askText:SetText(text)
    askYes:SetScript("OnClick", function()
      ask:Hide()
      action()
    end)
    Tip(askYes, L.yes, text)
    ask:Show()
  end
  shade:Hide()
  win.shade = shade
  win:SetScript("OnShow", function() OnSettingsShown() end)
  -- a reset question never waits for the next opening (0.9.2)
  win:SetScript("OnHide", function() CloseList(); ask:Hide(); winHiddenAt = GetTime(); UpdateShade() end)

  local title = Label(win, "Full Mana Forever  |cff888888v" .. ns.VersionText() .. "|r", "GameFontNormalLarge")
  Skin.PlaceTitle(title, win, PAD)
  local close = CloseButton(win)
  Skin.PlaceClose(close, win)
  close:SetScript("OnClick", function() win:Hide() end)
  Tip(close, L.optClose, L.tipClose)

  -- profile in use: Shared or this character's own; rare actions in "Profiles..."
  local P = ns.Profiles
  local profBtn = Button(win, L.optProfiles, 120)
  -- under the game's frame the title and the close button sit in its title band: the
  -- profile row is the first row below it (0.9.11)
  -- without the game's frame the profile row gets its own line under the title
  local HT = T > 0 and T or 30
  profBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -9 - HT)
  profBtn:SetScript("OnClick", function() ns.ToggleProfiles(true) end)
  Tip(profBtn, L.optProfiles, L.tipProfiles)
  local prof = Dropdown(win, 190, {
    { value = "shared", text = L.profShared }, { value = "own", text = L.profOwn },
  }, function() return P.IsOwn() and L.profOwn or L.profShared end,
  function(v)
    if (v == "own") == P.IsOwn() then return end -- rebuilding creates new frames: only on a change
    P.Use(v)
  end)
  prof:SetPoint("RIGHT", profBtn, "LEFT", -8, 0)
  prof.noDefault = true -- which profile is in use is no setting of the profile
  Tip(prof, L.profLabel, L.tipProfile)
  local profLabel = Label(win, L.profLabel .. L.colon)
  profLabel:SetPoint("RIGHT", prof, "LEFT", -8, 0)
  TipArea(win, profLabel, L.profLabel, L.tipProfile)
  if not P.Me() then prof:SetEnabled(false); prof:SetAlpha(0.5) end -- name not known yet

  -- the header stays on every tab: profile row, the unlock switch, the tabs
  local unlockCb = Check(win, L.optUnlock, function() return not db.locked end,
    function(v) db.locked = not v; ns.ApplyLock() end, L.tipUnlock)
  unlockCb:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -40 - HT)
  local TAB_Y, PAGE_TOP = -72 - HT, 102 + HT
  local tabNames = { L.optGroups, L.tabBar, L.tabLayout, L.tabShow }
  local tabs, pages = {}, {}
  win.tabs, win.pages = tabs, pages
  local tx = PAD
  for i, name in ipairs(tabNames) do
    local b = PlainButton(win, name, 60, 24)
    FitWidth(b, 60)
    Skin.Tab(b)
    b:SetPoint("TOPLEFT", win, "TOPLEFT", tx, TAB_Y)
    tx = tx + b:GetWidth() + 4
    b:SetScript("OnClick", function() ns.ShowOptionsTab(i) end)
    Tip(b, name, L.tipTab)
    tabs[i] = b
  end
  local tabLine = win:CreateTexture(nil, "ARTWORK")
  tabLine:SetColorTexture(Skin.EDGE[1], Skin.EDGE[2], Skin.EDGE[3], 0.8)
  tabLine:SetHeight(1)
  tabLine:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, TAB_Y - 24)
  tabLine:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, TAB_Y - 24)

  -- one page per tab, one column each; every page is built once and only shown or hidden
  local function Page(index)
    local pg = CreateFrame("Frame", nil, win)
    pg:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -PAGE_TOP)
    pg:SetSize(W, 10)
    pg:Hide()
    pages[index] = pg
    local c = { frame = pg, y = -8 }
    function c.Row(frame, x, dy)
      frame:SetPoint("TOPLEFT", pg, "TOPLEFT", x or PAD, c.y)
      c.y = c.y - (dy or 26)
    end
    function c.Right(frame)
      frame:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -PAD, c.y + 3)
    end
    return c
  end
  win.pageH = {}
  local function EndPage(c, index)
    win.pageH[index] = -c.y
  end

  -- settings that only matter while a switch is on stay in place but are greyed out and
  -- cannot be used while it is off. Registered after the widgets, so this runs after their
  -- own Refresh (a stepper greys its own buttons at the limits).
  -- reqs: { label, on() } pairs (see AllOn); a greyed control's tooltip names the missing ones
  local function ActiveIf(reqs, ...)
    local list = { ... }
    local cond = AllOn(reqs)
    for _, w in ipairs(list) do
      w.tipInfo = w.tipInfo or {}
      SetNeeds(w.tipInfo, reqs)
    end
    registry[#registry + 1] = { Refresh = function()
      local on = cond() and true or false
      for _, w in ipairs(list) do
        if w.minus then -- stepper: label, value and both buttons
          local lc, vc = on and GOLD or GREY, on and WHITE or GREY
          w.label:SetTextColor(lc[1], lc[2], lc[3])
          w.value:SetTextColor(vc[1], vc[2], vc[3])
          if not on then
            for _, b in ipairs({ w.minus, w.plus }) do b:SetEnabled(false); b:SetAlpha(0.35) end
          end
          if w.valueBtn then w.valueBtn:SetEnabled(on) end
        elseif w.SetEnabled then -- dropdown or button
          if not on and w.list and w.list:IsShown() then CloseList() end
          w:SetEnabled(on)
          w:SetAlpha(on and 1 or 0.5)
        else -- a label
          local lc = on and GOLD or GREY
          w:SetTextColor(lc[1], lc[2], lc[3])
        end
      end
    end }
  end

  local c, col
  -- "Label:   [list]" on one row; one list instead of a switch with sub-switches (0.9.5, three
  -- UI reviews: one decision, one control)
  local function LabeledDD(text, x, entries, getText, onPick, tip)
    local lab = Label(col, text .. L.colon)
    local dd = Dropdown(col, DD_W, entries, getText, onPick)
    c.Right(dd)
    c.Row(lab, x, 30)
    TipBoth(col, lab, dd, text, tip)
    return lab, dd
  end
  local function pct(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end

  ------------------------------------------------------------ 1 Consumables
  c = Page(1)
  col = c.frame
  -- one switch for all icons: off = only the bar and its texts (0.9.5; the groups keep their
  -- own switches)
  c.Row(Check(col, L.optShowIcons, function() return db.showIcons ~= false end,
    function(v) db.showIcons = v; ns.Layout(true) end, L.tipShowIcons), PAD, 28)
  local function IconsOn() return db.showIcons ~= false end
  local NEED_ICONS = { L.optShowIcons, IconsOn }
  local NEED_BAR = { L.optBar, function() return db.showBar end }
  local NEED_REGEN = { L.optRegen, function() return db.regenText end }
  local NEED_UNLOCK = { L.optUnlock, function() return not db.locked end }
  -- "Label: value / value": a choice that needs one of these values
  local function Values(label, ...) return label .. L.colon .. " " .. table.concat({ ... }, " / ") end
  -- one choice instead of two lists: how eagerly to drink
  local function Strategy()
    if db.pickMode == "strongest" then return "strong" end
    return db.thresholdMode == "avg" and "often" or "safe"
  end
  local stratText = { safe = L.stratSafe, often = L.stratOften, strong = L.stratStrong }
  local stratDesc = { safe = L.stratSafeDesc, often = L.stratOftenDesc, strong = L.stratStrongDesc }
  local stLabel = Label(col, L.optStrategy .. L.colon)
  local strat = Dropdown(col, DD_W, {
    { value = "safe", text = L.stratSafe }, { value = "often", text = L.stratOften },
    { value = "strong", text = L.stratStrong },
  }, function() return stratText[Strategy()] end,
  function(v)
    if v == "strong" then db.pickMode, db.thresholdMode = "strongest", "max"
    elseif v == "often" then db.pickMode, db.thresholdMode = "fit", "avg"
    else db.pickMode, db.thresholdMode = "fit", "max" end
    ns.InvalidateCurves(); ns.RefreshOptions()
  end)
  c.Right(strat)
  c.Row(stLabel, PAD + 4, 28)
  -- the tooltip lists all three choices; the line below the list explains the chosen one
  local stratTip = {}
  for _, k in ipairs({ "safe", "often", "strong" }) do
    stratTip[#stratTip + 1] = "|cffffd100" .. stratText[k] .. L.colon .. "|r " .. stratDesc[k]
  end
  TipBoth(col, stLabel, strat, L.optStrategy, table.concat(stratTip, "\n\n"))
  local desc = Label(col, "", "GameFontHighlightSmall")
  desc:SetTextColor(0.74, 0.78, 0.88)
  desc:SetWidth(W - 2 * PAD - 8)
  c.Row(desc, PAD + 4, 44)
  registry[#registry + 1] = { Refresh = function() desc:SetText(stratDesc[Strategy()]) end }
  -- health kept after runes, Life Tap and the Power Recycler: one setting for all three, so it
  -- sits with "When to light up", not under the runes (0.9.5)
  local margin = Stepper(col, PAD + 4, L.optMargin, function() return db.runeMargin end,
    function(v) db.runeMargin = v; ns.InvalidateCurves() end,
    { step = 0.05, lo = 0.10, hi = 0.80, tip = L.tipMargin, fmt = pct, scale = 100 })
  c.Row(margin.label, PAD + 4, 32)
  ActiveIf({ NEED_ICONS }, stLabel, strat)
  -- the groups whose items cost health, as this class has them
  local hpGroups = {}
  for _, g in ipairs(ns.GROUPS) do
    if (g.key == "rune" or g.key == "herb" or g.key == "spell") and ns.ForMyClass(g) then
      hpGroups[#hpGroups + 1] = L["grp_" .. g.key]
    end
  end
  ActiveIf({ NEED_ICONS, { table.concat(hpGroups, " / "),
    function() return db.enabled.rune or db.enabled.spell or db.enabled.herb end } }, margin)

  -- icons also show (grey, counting down) this many seconds before their cooldown ends
  local cdShow = Stepper(col, PAD + 4, L.optCdShow, function() return db.cdShow or 0 end,
    function(v) db.cdShow = v end, { step = 5, lo = 0, hi = 120, tip = L.tipCdShow,
      fmt = function(v) return v > 0 and L.cdShowSec:format(v) or L.cdShowOff end })
  c.Row(cdShow.label, PAD + 4, 32)
  ActiveIf({ NEED_ICONS }, cdShow)
  -- groups are chained (see PlaceGroups); the first one sits at a fixed spot. A group's own
  -- settings (the potion sound) sit right under it.
  -- each returns the frames to place, one per row
  local soundText = { drop = L.sndDrop, crystal = L.sndCrystal, glass = L.sndGlass }
  local NEED_POTIONS = { L.grp_potion, function() return db.enabled.potion end }
  local extras = {
    potion = function()
      local snd = Check(col, L.optPotionSound, function() return db.potionSound end,
        function(v) db.potionSound = v; if v and ns.PlayPotionSound then ns.PlayPotionSound() end end,
        L.tipPotionSound,
        { NEED_ICONS, NEED_POTIONS })
      -- three sounds of the addon's own: picking one plays it
      local kindLabel = Label(col, L.optSoundKind .. L.colon)
      local kind = Dropdown(col, DD_W, {
        { value = "drop", text = L.sndDrop }, { value = "crystal", text = L.sndCrystal },
        { value = "glass", text = L.sndGlass },
      }, function() return soundText[db.potionSoundKind or "drop"] or L.sndDrop end,
      function(v)
        db.potionSoundKind = v
        if ns.PlayPotionSound then ns.PlayPotionSound() end
        ns.RefreshOptions()
      end)
      -- as wide as every list of the settings, the same left and right edge
      kind:SetPoint("LEFT", kindLabel, "LEFT", W - PAD - DD_W - (PAD + 30), 0)
      TipBoth(col, kindLabel, kind, L.optSoundKind, L.tipSoundKind)
      ActiveIf({ NEED_ICONS, NEED_POTIONS, { L.optPotionSound, function() return db.potionSound end } },
        kindLabel, kind)
      return { snd, kindLabel }
    end,
  }
  local first = true
  for i, group in ipairs(ns.GROUPS) do
    if ns.ForMyClass(group) then
      local cb = Check(col, L["grp_" .. group.key], function() return db.enabled[group.key] end,
        function(v) db.enabled[group.key] = v; ns.Layout(true) end, -- auto bar length follows
        L["tipGrp_" .. group.key], { NEED_ICONS })
      if first then cb:SetPoint("TOPLEFT", col, "TOPLEFT", PAD, c.y); first = false end
      local st = Label(col, "", "GameFontHighlightSmall")
      if st.SetWordWrap then st:SetWordWrap(false) end -- one line; long texts end in "..."
      local row = { cb = cb, st = st, i = i }
      c.y = c.y - GROUP_FULL -- room for the worst case: every group with a status line
      if extras[group.key] then
        row.extras = extras[group.key]()
        c.y = c.y - EXTRA_H * #row.extras
      end
      groupRows[#groupRows + 1] = row
    end
  end
  local items = Button(col, L.optItems, 180, 24)
  items:SetScript("OnClick", function() ns.ToggleLibrary(true) end)
  Tip(items, L.optItems, L.tipItems)
  groupTail = { frame = items, dx = 0 }
  if #groupRows == 0 then items:SetPoint("TOPLEFT", col, "TOPLEFT", PAD, c.y) end
  c.y = c.y - 34  EndPage(c, 1)

  ------------------------------------------------------------ 2 Bar & texts
  c = Page(2)
  col = c.frame
  c.Row(Header(col, L.optBarHdr), PAD, 26)
  c.Row(Check(col, L.optBar, function() return db.showBar end, function(v) db.showBar = v end, L.tipBar))
  -- the style right under the bar switch: the colour below depends on it (0.9.0 "Only
  -- markers", a list since 0.9.5)
  -- "plain" is the full bar without its outline and shadow (0.9.13; keys barStyle + barBorder)
  local styleLabel, styleDD = LabeledDD(L.optBarStyle, PAD + 30, {
    { value = "full", text = L.bsFull }, { value = "plain", text = L.bsPlain },
    { value = "markers", text = L.bsMarkers },
  }, function()
    if db.barStyle == "markers" then return L.bsMarkers end
    return db.barBorder == false and L.bsPlain or L.bsFull
  end, function(v)
    if v == "markers" then db.barStyle = "markers" else db.barStyle, db.barBorder = "full", v ~= "plain" end
    ns.Layout(true); ns.RefreshOptions()
  end, L.tipBarMarkers)
  -- which marks the bar shows (0.9.18): fewer marks over a unit frame
  local markText = { all = L.marksAll, main = L.marksMain, potions = L.marksPotions, none = L.marksNone }
  local marksLabel, marksDD = LabeledDD(L.optMarks, PAD + 30, {
    { value = "all", text = markText.all }, { value = "main", text = markText.main },
    { value = "potions", text = markText.potions }, { value = "none", text = markText.none },
  }, function() return markText[db.barMarks or "all"] or markText.all end,
  function(v) db.barMarks = v; ns.Layout(true); ns.RefreshOptions() end, L.tipMarks)
  local colorEntries = {}
  for _, bc in ipairs(ns.BAR_COLORS) do
    colorEntries[#colorEntries + 1] = { value = bc.key, text = L["col_" .. bc.key] }
  end
  local colLabel = Label(col, L.optBarColor .. L.colon)
  local colDD = Dropdown(col, DD_W, colorEntries, function() return L["col_" .. (db.barColor or "blue")] or L.col_blue end,
    function(v) db.barColor = v; ns.Layout(true); ns.RefreshOptions() end)
  c.Right(colDD)
  c.Row(colLabel, PAD + 30, 30)
  TipBoth(col, colLabel, colDD, L.optBarColor, L.tipBarColor)

  -- the bar's own look only matters while it is on
  ActiveIf({ NEED_BAR }, styleLabel, styleDD)
  ActiveIf({ NEED_BAR, NEED_ICONS }, marksLabel, marksDD)
  -- "Markers only" draws no fill: its colour has nothing to colour (0.9.1)
  ActiveIf({ NEED_BAR, { Values(L.optBarStyle, L.bsFull, L.bsPlain), function() return db.barStyle ~= "markers" end } },
    colLabel, colDD)
  -- the three texts: each has its own switch and text size and also shows without the bar
  -- (the size on its own row below: long names would run into the value)
  -- inline: on the row of the text's own switch (0.9.19), the size steppers stay in the column
  local function SizeStepper(key, inline)
    local st = Stepper(col, PAD + 30, inline and "" or L.optTextSize, function() return db[key] or 1 end,
      function(v) db[key] = v; ns.Layout(true) end, { step = 0.1, lo = 0.6, hi = 2.0, fmt = pct,
        tip = L.tipTextSize, scale = 100, title = L.optTextSize })
    if inline then
      -- as high as the switch (24) and on its top line: the arrows sit on the switch's middle
      st.label:SetHeight(24)
      st.label:SetPoint("TOPLEFT", col, "TOPLEFT", PAD + 30, inline)
    else
      c.Row(st.label, PAD + 30, 28)
    end
    return st
  end
  -- mana numbers like the game's "Status Text": number, percentage or both
  -- one list: off or the format (0.9.5; keys manaTextOn + manaText stay)
  local mtText = { number = L.mtNumber, percent = L.mtPercent, both = L.mtBoth }
  c.Row(Header(col, L.optTextsHdr), PAD, 26)
  LabeledDD(L.optManaText, PAD + 4, {
    { value = "off", text = L.mtOff }, { value = "number", text = L.mtNumber },
    { value = "percent", text = L.mtPercent }, { value = "both", text = L.mtBoth },
  }, function()
    if not db.manaTextOn then return L.mtOff end
    return mtText[db.manaText or "number"] or L.mtNumber
  end, function(v)
    if v == "off" then db.manaTextOn = false else db.manaTextOn, db.manaText = true, v end
    ns.RefreshOptions()
  end, L.tipManaText)
  ActiveIf({ { L.tipNotOff:format(L.optManaText), function() return db.manaTextOn end } },
    SizeStepper("manaScale"))
  local fsrY = c.y
  c.Row(Check(col, L.optFsr, function() return db.fsr end,
    function(v) db.fsr = v; ns.Layout(true) end, L.tipFsr), PAD, 26)
  -- the seconds: off (the strip alone shows the rule, 0.9.0), whole or tenths; one list since
  -- 0.9.5 (keys fsrNum + fsrWhole stay)
  local secText = { off = L.fsOff, whole = "5, 4, 3", tenths = "4.3" }
  local function Sec()
    if db.fsrNum == false then return "off" end
    return db.fsrWhole and "whole" or "tenths"
  end
  local secLabel, secDD = LabeledDD(L.optFsrNum, PAD + 30, {
    { value = "off", text = secText.off }, { value = "whole", text = secText.whole },
    { value = "tenths", text = secText.tenths },
  }, function() return secText[Sec()] end, function(v)
    if v == "off" then db.fsrNum = false else db.fsrNum, db.fsrWhole = true, v == "whole" end
    ns.Layout(true); ns.RefreshOptions()
  end, L.tipFsrNum)
  local NEED_FSR = { L.optFsr, function() return db.fsr end }
  ActiveIf({ NEED_FSR }, secLabel, secDD)
  ActiveIf({ NEED_FSR, { L.tipNotOff:format(L.optFsrNum), function() return db.fsrNum ~= false end } },
    SizeStepper("fsrScale", fsrY))
  local regenY = c.y
  c.Row(Check(col, L.optRegen, function() return db.regenText end,
    function(v) db.regenText = v; ns.PlacePlus() end, L.tipRegen), PAD, 26)
  ActiveIf({ NEED_REGEN }, SizeStepper("regenScale", regenY))
  -- the blessing's and totem's "+" next to the regen in a fight; off: the plain number (0.9.15,
  -- asked for by a player)
  c.Row(Check(col, L.optRegenPlus, function() return db.regenPlus ~= false end,
    function(v)
      db.regenPlus = v
      if ns.BuffPlusShow then ns.BuffPlusShow(v and InCombatLockdown() and true or false) end
      ns.regenDirty = true
    end, L.tipRegenPlus, { NEED_REGEN }), PAD + 26, 26)
  -- time to full mana next to the regen, out of combat (0.9.7)
  c.Row(Check(col, L.optFullTimer, function() return db.fullTimer ~= false end,
    function(v) db.fullTimer = v; ns.PlacePlus(); ns.RefreshOptions() end, L.tipFullTimer, { NEED_REGEN }), PAD + 26, 26)
  -- also in a fight, as an estimate (0.9.15, off by default)
  c.Row(Check(col, L.optFullTimerCombat, function() return db.fullTimerCombat end,
    function(v) db.fullTimerCombat = v; ns.PlacePlus() end, L.tipFullTimerCombat,
    { NEED_REGEN, { L.optFullTimer, function() return db.fullTimer ~= false end } }), PAD + 52, 26)
  -- "Drink" under the regen between fights while the mana is low (0.9.17, off by default)
  c.Row(Check(col, L.optDrinkHint, function() return db.drinkHint end,
    function(v) db.drinkHint = v; ns.RefreshOptions() end, L.tipDrinkHint,
    { NEED_REGEN }), PAD + 26, 26)
  local drinkAt = Stepper(col, PAD + 52, L.optDrinkAt, function() return db.drinkAt or 0.5 end,
    function(v) db.drinkAt = v end,
    { step = 0.05, lo = 0.10, hi = 0.90, tip = L.tipDrinkAt, fmt = pct, scale = 100 })
  c.Row(drinkAt.label, PAD + 52, 30)
  ActiveIf({ NEED_REGEN, { L.optDrinkHint, function() return db.drinkHint end } }, drinkAt)  EndPage(c, 2)

  ------------------------------------------------------------ 3 Layout
  c = Page(3)
  col = c.frame
  c.Row(Header(col, L.optDisplay), PAD, 24)
  -- mana numbers, rule seconds and regen: each can be dragged on its own, only while unlocked.
  -- Both rows are always there and greyed while the frame is locked
  local freeCb = Check(col, L.optTextFree, function() return db.textFree end,
    function(v) db.textFree = v; ns.PositionBar(); ns.ApplyLock() end, L.tipTextFree,
    { NEED_UNLOCK })
  c.Row(freeCb, PAD)
  -- the bar apart from the icons, dragged on its own while unlocked
  c.Row(Check(col, L.optBarFree, function() return db.barFree end,
    function(v) ns.FreeBar(v) end, L.tipBarFree,
    { NEED_UNLOCK, NEED_BAR }), PAD)
  -- above unit frames of other addons (HIGH strata)
  c.Row(Check(col, L.optOnTop, function() return db.onTop end,
    function(v) db.onTop = v; ns.PositionBar() end, L.tipOnTop))
  -- placing the frame: unlock, then reset if it got lost; sizes back to the defaults
  local HALF = math.floor((W - 2 * PAD - 8) / 2)
  local reset = Button(col, L.optReset, HALF)
  reset:SetWidth(HALF)
  local resetSize = Button(col, L.optResetSize, HALF)
  resetSize:SetWidth(HALF)
  resetSize:SetPoint("LEFT", reset, "RIGHT", 8, 0)
  c.Row(reset, PAD, 34)
  reset:SetScript("OnClick", function() ns.Confirm(L.confirmReset, ns.ResetPosition) end)
  Tip(reset, L.optReset, L.tipReset)
  resetSize:SetScript("OnClick", function()
    ns.Confirm(L.confirmResetSize, function() ns.ResetSize(); ns.RefreshOptions() end)
  end)
  Tip(resetSize, L.optResetSize, L.tipResetSize)
  c.Row(Header(col, L.optAppearance), PAD, 26)
  local layLabel = Label(col, L.optLayout .. L.colon)
  local lay = Dropdown(col, DD_W, {
    { value = false, text = L.layoutH }, { value = true, text = L.layoutV },
  }, function() return db.vertical and L.layoutV or L.layoutH end,
  function(v)
    if v == db.vertical then return end
    db.vertical = v; ns.Layout(true); ns.RefreshOptions()
  end)
  c.Right(lay)
  c.Row(layLabel, PAD + 4, 30)
  TipBoth(col, layLabel, lay, L.optLayout, L.tipLayout)
  -- which way the icons grow: from the start or back from the far end (0.9.6, asked for in a
  -- comment: icons at the right end of the bar, more to the left)
  -- a row and a column name the directions differently: one list for each, at the same place,
  -- the one of the layout in use is shown
  local function ByLayout(row, column)
    registry[#registry + 1] = { Refresh = function()
      local v = db.vertical and true or false
      row:SetShown(not v)
      column:SetShown(v)
    end }
  end
  local function GrowDD(normal, reverse)
    local t = { normal = normal, reverse = reverse }
    return Dropdown(col, DD_W, {
      { value = "normal", text = normal }, { value = "reverse", text = reverse },
    }, function() return t[db.iconGrow == "reverse" and "reverse" or "normal"] end,
    function(v) db.iconGrow = v; ns.Layout(true); ns.RefreshOptions() end)
  end
  local growLabel = Label(col, L.optGrow .. L.colon)
  local growRow, growCol = GrowDD(L.growRight, L.growLeft), GrowDD(L.growDown, L.growUp)
  c.Right(growRow)
  c.Right(growCol)
  c.Row(growLabel, PAD + 4, 30)
  -- the label's Default line is the one of the list that shows
  TipArea(col, growLabel, L.optGrow, L.tipGrow,
    { default = function() return (db.vertical and growCol or growRow).tipInfo.default() end })
  Tip(growRow, L.optGrow, L.tipGrow)
  Tip(growCol, L.optGrow, L.tipGrow)
  ByLayout(growRow, growCol)

  local function num(v) return tostring(v) end
  local size = Stepper(col, PAD + 4, L.optSize, function() return db.iconSize end,
    function(v) db.iconSize = v; ns.Layout(true) end, { step = 4, lo = 24, hi = 96, fmt = num, tip = L.tipSize })
  c.Row(size.label, PAD + 4, 28)
  local gap = Stepper(col, PAD + 4, L.optGap, function() return db.iconGap end,
    function(v) db.iconGap = v; ns.Layout(true) end, { step = 2, lo = 0, hi = 24, fmt = num, tip = L.tipGap })
  c.Row(gap.label, PAD + 4, 30)
  c.Row(Header(col, L.optBarHdr), PAD, 26)
  local bpLabel = Label(col, L.optBarPos .. L.colon)
  local bpCol = Dropdown(col, DD_W, {
    { value = "left", text = L.barLeft }, { value = "right", text = L.barRight },
  }, function() return db.barSide == "right" and L.barRight or L.barLeft end,
  function(v) db.barSide = v; ns.Layout(true); ns.RefreshOptions() end)
  local bp = Dropdown(col, DD_W, {
    { value = "below", text = L.barBelow }, { value = "above", text = L.barAbove },
  }, function() return db.barPosition == "above" and L.barAbove or L.barBelow end,
  function(v) db.barPosition = v; ns.Layout(true); ns.RefreshOptions() end)
  c.Right(bp)
  c.Right(bpCol)
  c.Row(bpLabel, PAD + 30, 30)
  TipArea(col, bpLabel, L.optBarPos, L.tipBarPos,
    { default = function() return (db.vertical and bpCol or bp).tipInfo.default() end })
  Tip(bp, L.optBarPos, L.tipBarPos)
  Tip(bpCol, L.optBarPos, L.tipBarPos)
  ByLayout(bp, bpCol)


  local thick = Stepper(col, PAD + 30, L.optBarThick, function() return db.barThickness end,
    function(v) db.barThickness = v; ns.Layout(true) end, { step = 1, lo = 6, hi = 40, fmt = num, tip = L.tipBarThick })
  c.Row(thick.label, PAD + 30, 28)
  -- length: 0 = auto. Leaving auto starts at the auto length; going below one icon
  -- (a bar shorter than an icon is useless) returns to auto.
  local LEN_STEP, LEN_MAX = 10, 800 -- steps of 10 to match unit frames
  local blen = Stepper(col, PAD + 30, L.optBarLen, function() return db.barLength end,
    function(v) db.barLength = v; ns.Layout(true) end, {
      fmt = function(v) return v == 0 and L.lenAuto or tostring(v) end,
      tip = L.tipBarLen,
      -- typed: 0 = auto, otherwise exact pixels, at least one icon long
      input = function(n)
        if n <= 0 then return 0 end
        return math.min(LEN_MAX, math.max(db.iconSize, math.floor(n + 0.5)))
      end,
      next = function(v, dir)
        if v == 0 then
          if dir < 0 then return 0 end
          return math.min(LEN_MAX, math.ceil(ns.AutoBarLength() / LEN_STEP) * LEN_STEP)
        end
        local nv = math.min(LEN_MAX, v + dir * LEN_STEP)
        if nv >= db.iconSize then return nv end
        if dir < 0 then return 0 end
        -- "+" never jumps to auto: it grows to the first step that is not below one icon
        return math.min(LEN_MAX, math.ceil(db.iconSize / LEN_STEP) * LEN_STEP)
      end,
    })
  c.Row(blen.label, PAD + 30, 32)
  ActiveIf({ NEED_BAR }, bpLabel, bp, bpCol, thick, blen)
  EndPage(c, 3)

  ------------------------------------------------------------ 4 Show & warn
  c = Page(4)
  col = c.frame
  c.Row(Header(col, L.optVisibility), PAD, 24)
  -- out of combat: one choice instead of two switches (0.9.5; keys onlyCombat + iconsCombat stay)
  local ooText = { all = L.ooAll, icons = L.ooNoIcons, none = L.ooNothing }
  local function OutOfCombat()
    if db.onlyCombat then return "none" end
    return db.iconsCombat and "icons" or "all"
  end
  LabeledDD(L.optOutCombat, PAD + 4, {
    { value = "all", text = L.ooAll }, { value = "icons", text = L.ooNoIcons },
    { value = "none", text = L.ooNothing },
  }, function() return ooText[OutOfCombat()] end, function(v)
    db.onlyCombat, db.iconsCombat = v == "none", v == "icons"
    ns.RefreshOptions()
  end, L.tipOutCombat)
  -- the bar and its texts can fade (0.9.4, asked for in a comment): how far, then when. Never
  -- greyed: with "Nothing" out of combat the bar is hidden there, "In combat too" still fades it
  local fade = Stepper(col, PAD + 4, L.optFade, function() return db.fadeAlpha or 1 end,
    function(v) db.fadeAlpha = v end, { step = 0.1, lo = 0, hi = 1, tip = L.tipFade, scale = 100,
      fmt = function(v) return v >= 1 and L.cdShowOff or ("%d%%"):format(math.floor(v * 100 + 0.5)) end })
  c.Row(fade.label, PAD + 4, 30)
  -- one list instead of "Only at full mana" + "Also in combat" (0.9.5; keys fadeFull +
  -- fadeCombat stay)
  local fwText = { full = L.fwFull, after = L.fwAfter, combat = L.fwFullCombat }
  local function FadeWhen()
    if db.fadeFull == false then return "after" end
    return db.fadeCombat and "combat" or "full"
  end
  local fwLabel, fwDD = LabeledDD(L.optFadeWhen, PAD + 30, {
    { value = "full", text = L.fwFull }, { value = "combat", text = L.fwFullCombat },
    { value = "after", text = L.fwAfter },
  }, function() return fwText[FadeWhen()] end, function(v)
    db.fadeFull, db.fadeCombat = v ~= "after", v == "combat"
    ns.RefreshOptions()
  end, L.tipFadeWhen)
  ActiveIf({ { L.optFade .. L.colon .. " " .. pct(0) .. "-" .. pct(0.9), function() return (db.fadeAlpha or 1) < 1 end } },
    fwLabel, fwDD)
  local showLabel = Label(col, L.optShowIn .. L.colon)
  c.Row(showLabel, PAD + 4, 24)
  TipArea(col, showLabel, L.optShowIn, L.tipShowIn)
  local x = PAD + 26
  for _, key in ipairs({ "showSolo", "showParty", "showRaid" }) do
    local cb = Check(col, L[key], function() return db[key] end, function(v) db[key] = v end, L.tipShowIn)
    cb:SetPoint("TOPLEFT", col, "TOPLEFT", x, c.y)
    -- next box right after this label (label lengths differ a lot between languages)
    x = x + 28 + math.max(60, math.ceil(cb.label:GetStringWidth() or 80)) + 18
  end
  c.y = c.y - 30
  -- the short "what's new" window after an update (0.9.17)
  c.Row(Check(col, L.optShowNews, function() return db.showNews ~= false end,
    function(v) db.showNews = v end, L.tipShowNews), PAD, 34)
  -- mana warnings to the group chat (0.9.10): its own section like the others; off by default,
  -- nothing is written in the player's name unasked
  c.Row(Header(col, L.optOomHdr), PAD, 26)
  local oomText = { off = L.mtOff, party = L.oomParty, raid = L.oomRaid, auto = L.oomAuto }
  LabeledDD(L.optOom, PAD + 4, {
    { value = "off", text = L.mtOff }, { value = "party", text = L.oomParty },
    { value = "raid", text = L.oomRaid }, { value = "auto", text = L.oomAuto },
  }, function() return oomText[db.oomChat] or L.mtOff end,
  function(v) db.oomChat = v; ns.RefreshOptions() end, L.tipOom)
  -- each warning has its own switch and its own mark
  local function OomOn() return db.oomChat == "party" or db.oomChat == "raid" or db.oomChat == "auto" end
  local NEED_OOM = { L.tipNotOff:format(L.optOom), OomOn }
  local function OomRow(text, tip, key, atKey, o)
    local cb = Check(col, text, function() return db[key] ~= false end, function(v) db[key] = v end, tip, { NEED_OOM })
    o.fmt, o.tip, o.title, o.scale = pct, tip, text, 100
    local st = Stepper(col, PAD, "", function() return db[atKey] end, function(v) db[atKey] = v end, o)
    st.label:SetPoint("TOPLEFT", col, "TOPLEFT", PAD, c.y - 13) -- on the line of the switch text
    c.Row(cb, PAD, 28)
    local reqs = { NEED_OOM, { text, function() return db[key] ~= false end } }
    local on = AllOn(reqs)
    ActiveIf(reqs, st)
    local textInfo = {}
    SetNeeds(textInfo, reqs)
    -- the player's own words for this warning (1.0.2); empty: the addon's, shown greyed inside
    local textKey, default = o.textKey, o.default
    local ttip = L.tipOomText:format(default)
    local lbl = Label(col, L.optOomText .. L.colon)
    lbl:SetPoint("TOPLEFT", col, "TOPLEFT", PAD + 26, c.y - 3)
    TipArea(col, lbl, L.optOomText, ttip, textInfo)
    local e = CreateFrame("EditBox", nil, col)
    edits[#edits + 1] = e
    e:SetSize(W - 2 * PAD - 110, 20)
    e:SetPoint("TOPLEFT", col, "TOPLEFT", PAD + 110, c.y)
    e:SetAutoFocus(false)
    e:SetFontObject("ChatFontNormal")
    e:SetMaxLetters(255)
    if e.SetMaxBytes then e:SetMaxBytes(256) end -- the chat takes 255 bytes, not letters
    e:SetTextInsets(5, 5, 0, 0)
    Skin.Field(e)
    Tip(e, L.optOomText, ttip, textInfo)
    local hint = Label(e, default, "GameFontDisable")
    hint:SetPoint("LEFT", e, "LEFT", 6, 0)
    local function showHint() if (e:GetText() or "") == "" then hint:Show() else hint:Hide() end end
    local function save()
      -- typed before a profile switch, copy, reset or undo: dropped, the field shows this one's
      if e.focusGen and e.focusGen ~= (ns.profileGen or 0) then
        e.focusGen = nil
        e:SetText(ns.CleanOomText(db[textKey])); showHint()
        return
      end
      e.focusGen = nil
      local t = ns.CleanOomText(e:GetText())
      db[textKey] = t
      e:SetText(t)
      showHint()
    end
    e:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", save)
    e:SetScript("OnEscapePressed", function(self) self:SetText(db[textKey] or ""); self:ClearFocus() end)
    -- greyed out while the warning is off: no typing, the tooltip stays
    e:SetScript("OnEditFocusGained", function(self)
      self.focusGen = ns.profileGen or 0
      hint:Hide()
      if not on() then self:ClearFocus() end
    end)
    e:SetScript("OnTextChanged", function() if e.HasFocus and e:HasFocus() then hint:Hide() else showHint() end end)
    registry[#registry + 1] = { Refresh = function()
      if e.focusGen and e.focusGen ~= (ns.profileGen or 0) then e:ClearFocus() end -- another profile: drop the typing
      if not (e.HasFocus and e:HasFocus()) then e:SetText(ns.CleanOomText(db[textKey])) end
      showHint()
      local a = on()
      e:SetAlpha(a and 1 or 0.5)
      local lc = a and GOLD or GREY
      lbl:SetTextColor(lc[1], lc[2], lc[3])
    end }
    c.y = c.y - 24
  end
  OomRow(L.optOomLow, L.tipOomLow, "oomLow", "oomLowAt",
    { step = 0.05, lo = 0.10, hi = 0.60, textKey = "oomLowText", default = L.lowMsg })
  OomRow(L.optOomOut, L.tipOomOut, "oomOut", "oomOutAt",
    { step = 0.01, lo = 0.02, hi = 0.20, textKey = "oomOutText", default = L.oomMsg })
  -- what belongs to the account: the language and the size of the windows
  c.Row(Header(col, L.optAccount), PAD, 26)
  local langLabel = Label(col, L.optLang .. L.colon)
  local entries = { { value = "auto", text = L.langAuto .. " (" .. ns.LanguageName(ns.GameLanguage()) .. ")" } }
  for _, l in ipairs(ns.LANGUAGES) do entries[#entries + 1] = { value = l.code, text = l.name } end
  local lang = Dropdown(col, DD_W, entries, function()
    if ns.acct.language == "auto" then return L.langAuto end
    return ns.LanguageName(ns.acct.language, true)
  end, function(code)
    if code == ns.acct.language then return end -- rebuilding creates new frames: only on a change
    ns.acct.language = code
    ns.SetLanguage(code)
    if panelButton then panelButton:SetText(L.optOpen); FitWidth(panelButton, 220) end
    Rebuild()
    if ns.RebuildLibrary then ns.RebuildLibrary(true) end
    if ns.DropProfiles then ns.DropProfiles() end
    -- the frame on the screen last: the settings get the new language whatever happens there
    ns.OnLanguageChanged()
  end)
  c.Right(lang)
  c.Row(langLabel, PAD + 4, 30)
  TipBoth(col, langLabel, lang, L.optLang, L.tipLang)
  local winSize = Stepper(col, PAD + 4, L.optWinSize, function() return math.min(ns.WinScale(), ns.MaxWinScale()) end,
    function(v) ns.acct.optScale = v; ns.ApplyWinScale(true) end,
    { step = 0.1, lo = 1, hi = function() return ns.MaxWinScale() end, fmt = pct, scale = 100, tip = L.tipWinSize })
  c.Row(winSize.label, PAD + 4, 30)
  -- the account's rows: their defaults are not in the profile's defaults
  lang.tipInfo.default = function() return L.langAuto end
  winSize.tipInfo.default = function() return pct(1) end
  EndPage(c, 4)
  PlaceGroups(true)
  -- every setting's tooltip names its default, as the control shows it (buttons have none)
  for _, w in ipairs(widgets) do
    local info = w.tipInfo
    if info and not info.default and not w.noDefault then
      -- a getter that fails on the defaults: no Default line rather than a wrong one
      if w.getText then
        info.default = function()
          local ok, v = AtDefaults(w.getText)
          if ok then return v end
        end
      elseif w.fmt then
        info.default = function()
          local ok, v = AtDefaults(w.get)
          if ok and v ~= nil then return w.fmt(v) end
        end
      elseif w.get then
        info.default = function()
          local ok, v = AtDefaults(w.get)
          if ok then return v and L.valOn or L.valOff end
        end
      end
    end
  end

  -- every tab as high as the tallest page: switching never moves the window
  local pageH = 0
  for _, h in pairs(win.pageH) do pageH = math.max(pageH, h) end
  win:SetWidth(W)
  win:SetHeight(PAGE_TOP + pageH + 8)
  ns.ApplyWinScale()
  ns.ShowOptionsTab(ns.acct.optTab, true)

  local acc = 0
  win:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc > 0.5 then
      acc = 0
      -- an error here would repeat twice a second: shown once, then the refresh stops (0.9.2)
      local ok, err = pcall(ns.RefreshOptions)
      if not ok then acc = -math.huge; ns.Print(tostring(err)) end
    end
  end)
end

------------------------------------------------------------------------
-- refresh
------------------------------------------------------------------------
-- own spells: the one that would light up, or the first one and its cooldown
local function SpellStatus()
  local S = ns.Spells
  if not S.FirstKnown() then return "|cff888888" .. L.stSpellNone .. "|r" end
  local maxMana = UnitPowerMax("player", 0)
  if IsSecret(maxMana) or not maxMana or maxMana <= 0 then maxMana = nil end
  local sp, id = S.Candidate()
  if sp then
    local text = "|cff66ff66" .. L.stSpellReady:format(S.Name(id) or "?",
      math.floor(S.Threshold(sp, maxMana) * 100 + 0.5))
    local hp = S.HpCost(sp)
    local maxHP = UnitHealthMax("player")
    local t = hp and ns.HpThreshold({ hpCost = hp }, maxHP)
    if t then
      text = text .. (t >= 1 and (" |cffff4444" .. L.stHpNever .. "|r") or L.stHp:format(math.ceil(t * 100)))
    end
    return text .. "|r"
  end
  -- none ready: the one that comes back first (unknown wait: Inner Focus, or not read yet)
  local _, soonID, left = S.Soonest()
  if not left then return "|cffffaa33" .. L.stSpellWait:format(S.Name(soonID) or "?") .. "|r" end
  return "|cffffaa33" .. L.stSpellCd:format(S.Name(soonID) or "?", math.ceil(left)) .. "|r"
end

local function StatusText(i, group)
  local db = ns.db
  if not db.enabled[group.key] then return "|cff888888" .. L.stDisabled .. "|r" end
  if group.spells then return SpellStatus() end
  if group.key == "potion" and ns.IsHeld and ns.IsHeld() then
    return "|cffffaa33" .. L.stHold .. "|r"
  end
  local item, n, ready, left, thr, hpThr = ns.GetStatus(i)
  if not item then
    -- in the bags, but above your level: say so instead of "none in bags" (0.9.1)
    local need = not group.equipped and ns.BlockedLevel and ns.BlockedLevel(i)
    if need then return "|cff888888" .. L.libLevel:format(need) .. "|r" end
    -- carried, but switched off or only for battlegrounds
    local why = ns.CarriedAside(i)
    if why then return "|cff888888" .. (why == "off" and L.stOff or L.stPvp) .. "|r" end
    return "|cff888888" .. (group.equipped and L.stNoneGear or L.stNone) .. "|r"
  end
  if not ready then
    return "|cffffaa33" .. L.stCooldown:format(ItemName(item.id), n, math.ceil(left)) .. "|r"
  end
  -- more than the whole mana: it never fits
  if thr and thr <= 0 then return "|cff888888" .. L.stTooBig:format(ItemName(item.id), n) .. "|r" end
  local text = "|cff66ff66" .. L.stReady:format(ItemName(item.id), n, math.floor(math.max(thr or 0, 0) * 100))
  if hpThr then
    if hpThr >= 1 then
      text = text .. " |cffff4444" .. L.stHpNever .. "|r"
    else
      text = text .. L.stHp:format(math.ceil(hpThr * 100))
    end
  end
  return text .. "|r"
end

function ns.RefreshOptions()
  if not win or not win:IsShown() then return end
  for _, w in ipairs(widgets) do w.Refresh() end
  -- the status lines of the groups: only while their tab is shown (they ask about the bags)
  if win.tab == 1 then
    for _, r in ipairs(groupRows) do
      local text = StatusText(r.i, ns.GROUPS[r.i])
      if text ~= r.st.text then r.st.text = text; r.st:SetText(text) end
    end
  end
  PlaceGroups()
end

-- shows one tab of the settings; the tab is kept for the account (unknown: the first one)
function ns.ShowOptionsTab(i, quiet)
  if not win or not win.pages then return end
  i = tonumber(i)
  if not (i and win.pages[i]) then i = 1 end
  CloseList()
  for _, e in ipairs(edits) do if e.HasFocus and e:HasFocus() then e:ClearFocus() end end
  win.tab = i
  ns.acct.optTab = i
  for k, pg in ipairs(win.pages) do
    pg:SetShown(k == i)
    win.tabs[k].SetChosen(k == i)
  end
  if not quiet then ns.RefreshOptions() end
end

-- the size of the settings and the item list, 100-150 % (all characters)
function ns.WinScale()
  local v = tonumber(ns.acct and ns.acct.optScale) or 1
  return math.min(1.5, math.max(1, v))
end
-- the largest size at which a window of height h still fits 95 % of the screen
local function Fit(h)
  local sh = UIParent:GetHeight() or 0
  if sh > 0 and h and h > 0 then return sh * 0.95 / h end
  return math.huge
end
-- the largest size the setting offers on this screen: both windows stay whole, never below 100 %
function ns.MaxWinScale()
  local h = math.max(win and win:GetHeight() or 0, popups.items and popups.items:GetHeight() or 0)
  return math.max(1, math.min(1.5, math.floor(Fit(h) * 10 + 0.001) / 10))
end
-- sets a window's scale, its top left corner stays where it is on the screen
local function Rescale(f, s)
  local old = f:GetScale() or 1
  if math.abs(old - s) < 0.0001 then return end
  local l, t = f:GetLeft(), f:GetTop()
  f:SetScale(s)
  if l and t then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / s, t * old / s)
    if f == win then ns.acct.optPoint = { l * old / s, t * old / s } end
  end
end
-- move: the size changed while the window is open, its top left corner stays on the screen;
-- otherwise (a new window) the scale is set to the saved place as it is
function ns.ApplyWinScale(move)
  local s = ns.WinScale()
  local set = move and Rescale or function(f, v) f:SetScale(v) end
  -- small screens or a big UI scale: the whole window stays on the screen (0.9.1)
  if win then set(win, math.min(s, Fit(win:GetHeight()))) end
  local items = popups.items
  if items then set(items, math.min(s, Fit(items:GetHeight()))) end
end

-- the frame was locked or unlocked: the rows that only work while unlocked are greyed or not
function ns.OptionsLockChanged()
  ns.RefreshOptions()
end

function ns.HideOptions()
  if win then win:Hide() end
end

function ns.ToggleOptions(forceShow)
  if ns.SelfTest then ns.SelfTest("stop") end -- it would put back what is changed here
  if ns.EndTag then ns.EndTag() end -- the settings opened: the first-day note has done its job
  if not win then Build() end
  if forceShow or not win:IsShown() then
    EscListed(win, "FullManaForeverOptions")
    ns.RequestNames() -- the item and spell names of the tooltips, loaded before they open
    win:Show()
    win:Raise() -- opened again while hidden behind another window: bring it to the front
    ns.RefreshOptions()
  else
    win:Hide()
  end
end

------------------------------------------------------------------------
-- windows over the settings
------------------------------------------------------------------------
UpdateShade = function()
  if not win or not win.shade then return end
  local open = false
  for _, p in pairs(popups) do
    if p:IsShown() then open = true end
  end
  win.shade:SetShown(open and win:IsShown())
end

local function CenterOnSettings(f)
  if win and win:IsShown() then
    f:ClearAllPoints()
    f:SetPoint("CENTER", win, "CENTER", 0, 0)
  end
end

-- the settings were opened (or rebuilt) while a window was already open: it moves over them
OnSettingsShown = function()
  for _, p in pairs(popups) do
    if p:IsShown() then CenterOnSettings(p); p:Raise() end
  end
  UpdateShade()
end

-- a window that opens over the settings: above them (own strata), centred on them; the dimmed
-- settings make it stand out, its frame is the metal one of every window (1.1.2: no dark box
-- around it any more). Without the settings it is a normal window.
function ns.RegisterPopup(f, key)
  popups[key] = f
  f:SetFrameStrata("FULLSCREEN")
  f:HookScript("OnShow", function()
    CloseList()
    if key == "items" then f:SetScale(math.min(ns.WinScale(), Fit(f:GetHeight()))) end
    CenterOnSettings(f)
    UpdateShade()
  end)
  f:HookScript("OnHide", function() popupClosedAt = GetTime(); UpdateShade() end)
end

------------------------------------------------------------------------
-- profiles window: copy from another character, reset, delete, undo
------------------------------------------------------------------------
local pwin, RefreshProfiles
local PW = 540

local function ClassHex(class)
  local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
  if c and c.colorStr then return c.colorStr end
  if c and c.r then return ("ff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) end
  return "ffffffff"
end

local function SeenText(t)
  if not t or t == 0 then return "" end
  local d = math.floor(((time and time() or t) - t) / 86400)
  if d <= 0 then return L.seenToday end
  return (d == 1 and L.seenDay or L.seenDays):format(d)
end

local function BuildProfiles()
  local P = ns.Profiles
  pwin = CreateFrame("Frame", "FullManaForeverProfiles", UIParent)
  pwin:SetPoint("CENTER", 0, 40)
  pwin:SetWidth(PW)
  pwin:SetFrameStrata("DIALOG")
  pwin:SetToplevel(true)
  pwin:SetMovable(true)
  pwin:EnableMouse(true)
  pwin:SetClampedToScreen(true)
  pwin:RegisterForDrag("LeftButton")
  pwin:SetScript("OnDragStart", pwin.StartMoving)
  pwin:SetScript("OnDragStop", pwin.StopMovingOrSizing)
  pwin:Hide()
  -- in game a new frame does not take over a name an older one already has (the language
  -- change builds the windows anew): the name is set here, else Esc looks at the old frame
  EscListed(pwin, "FullManaForeverProfiles")
  Skin.Window(pwin, 0, { portrait = Skin.LOGO })
  -- the title sits in the frame's title band: the content starts below it and the logo
  local T0 = 44 + Skin.ContentTop(pwin)
  local title = Label(pwin, L.profTitle, "GameFontNormalLarge")
  Skin.PlaceTitle(title, pwin, PAD)
  local close = CloseButton(pwin)
  Skin.PlaceClose(close, pwin)
  close:SetScript("OnClick", function() pwin:Hide() end)
  Tip(close, L.optClose, L.tipClose)

  local uses = Label(pwin, "", "GameFontHighlight") -- white, the profile name in gold
  uses:SetPoint("TOPLEFT", PAD, -44 + T0)
  local header = Header(pwin, L.profCopyFrom)
  header:SetPoint("TOPLEFT", PAD, -72 + T0)
  local none = Label(pwin, L.profNone, "GameFontDisableSmall")
  none:SetPoint("TOPLEFT", PAD + 4, -104 + T0) -- below the header and its divider

  -- a small question over the window before anything is replaced or deleted
  local confirm = CreateFrame("Frame", nil, pwin)
  confirm:SetAllPoints()
  confirm:SetFrameLevel((pwin:GetFrameLevel() or 1) + 20)
  confirm:EnableMouse(true) -- nothing behind it can be clicked meanwhile
  local cbg = confirm:CreateTexture(nil, "BACKGROUND")
  cbg:SetAllPoints()
  cbg:SetColorTexture(0, 0, 0, 0.85)
  local ctext = Label(confirm, "", "GameFontHighlight")
  ctext:SetPoint("CENTER", 0, 18)
  ctext:SetWidth(PW - 4 * PAD)
  ctext:SetJustifyH("CENTER")
  local yes = Button(confirm, L.yes, 100)
  yes:SetPoint("TOPRIGHT", ctext, "BOTTOM", -6, -14)
  local no = Button(confirm, L.no, 100)
  no:SetPoint("TOPLEFT", ctext, "BOTTOM", 6, -14)
  no:SetScript("OnClick", function() confirm:Hide() end)
  Tip(no, L.no, L.tipNo)
  confirm:Hide()
  local function Ask(text, tip, action)
    ctext:SetText(text)
    yes:SetScript("OnClick", function()
      confirm:Hide()
      action()
      RefreshProfiles()
    end)
    Tip(yes, L.yes, tip)
    confirm:Show()
  end
  pwin.confirm, pwin.yes, pwin.no = confirm, yes, no

  local rows = {}
  local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Frame", nil, pwin)
    r:SetSize(PW - 2 * PAD, 24)
    r.name = Label(r, "")
    r.name:SetPoint("LEFT", 4, 0)
    r.name:SetWidth(150)
    if r.name.SetWordWrap then r.name:SetWordWrap(false) end
    r.info = Label(r, "", "GameFontHighlightSmall")
    r.info:SetPoint("LEFT", 160, 0)
    r.info:SetWidth(170)
    if r.info.SetWordWrap then r.info:SetWordWrap(false) end
    r.info:SetTextColor(0.7, 0.7, 0.7)
    r.del = Button(r, L.profDelete, 80)
    r.del:SetPoint("RIGHT", 0, 0)
    Tip(r.del, L.profDelete, L.tipProfDelete)
    r.copy = Button(r, L.profCopy, 80)
    r.copy:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
    Tip(r.copy, L.profCopy, L.tipProfCopy)
    rows[i] = r
    return r
  end

  local reset = Button(pwin, L.profReset, 160)
  Tip(reset, L.profReset, L.tipProfReset)
  local undoBtn = Button(pwin, L.profUndo, 120)
  Tip(undoBtn, L.profUndo, L.tipProfUndo)
  reset:SetScript("OnClick", function()
    Ask(P.IsOwn() and L.profConfirmReset or L.profConfirmResetShared, L.tipProfReset, P.Reset)
  end)
  undoBtn:SetScript("OnClick", function() P.Undo(); RefreshProfiles() end)

  RefreshProfiles = function()
    if not pwin then return end
    uses:SetText(L.profUses:format("|cffffd100" .. (P.IsOwn() and L.profOwn or L.profShared) .. "|r"))
    -- what can be copied: Shared (only onto an own profile) and every other character's own
    local list = {}
    if P.IsOwn() then list[1] = { key = P.SHARED, shared = true } end
    local myRealm = P.MyRealm()
    for _, o in ipairs(P.Others()) do list[#list + 1] = o end
    for i, o in ipairs(list) do
      local r = Row(i)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", PAD, -96 + T0 - (i - 1) * 28)
      if o.shared then
        r.name:SetText("|cffffd100" .. L.profShared .. "|r")
        r.info:SetText("")
        r.del:Hide()
      else
        local shown = o.name .. ((o.realm and o.realm ~= myRealm) and ("-" .. o.realm) or "")
        r.name:SetText("|c" .. ClassHex(o.class) .. shown .. "|r")
        r.info:SetText(o.level and L.profInfo:format(o.level, SeenText(o.seen)) or SeenText(o.seen))
        r.del:Show()
        r.del:SetScript("OnClick", function()
          Ask(L.profConfirmDelete:format(shown), L.tipProfDelete, function() P.Delete(o.key) end)
        end)
      end
      local label = o.shared and L.profShared or o.name
      r.copy:SetScript("OnClick", function()
        Ask(L.profConfirmCopy:format(label), L.tipProfCopy, function() P.CopyFrom(o.key) end)
      end)
      r:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    none:SetShown(#list == 0)
    local y = -96 + T0 - math.max(1, #list) * 28 - 12
    reset:ClearAllPoints()
    reset:SetPoint("TOPLEFT", PAD, y)
    undoBtn:ClearAllPoints()
    undoBtn:SetPoint("LEFT", reset, "RIGHT", 8, 0)
    local canUndo = P.CanUndo()
    undoBtn:SetEnabled(canUndo)
    undoBtn:SetAlpha(canUndo and 1 or 0.5)
    pwin:SetHeight(-y + 22 + 16)
    -- many characters with an own profile: the window shrinks to stay on the screen (0.9.2)
    local sh, ph = UIParent:GetHeight() or 0, pwin:GetHeight() or 0
    pwin:SetScale((sh > 0 and ph > sh * 0.9) and sh * 0.9 / ph or 1)
  end
  pwin:SetScript("OnShow", function() RefreshProfiles() end)
  pwin:SetScript("OnHide", function() confirm:Hide() end) -- a question never waits for later
  ns.RegisterPopup(pwin, "profiles")
end

ns.EscListed = EscListed

-- the language changed: the profiles window is built anew, in the new language, when it opens
function ns.DropProfiles()
  if pwin then pwin:Hide(); pwin = nil end
end

function ns.ToggleProfiles(forceShow)
  if not pwin then BuildProfiles() end
  if forceShow or not pwin:IsShown() then
    EscListed(pwin, "FullManaForeverProfiles")
    pwin:Show()
    pwin:Raise()
    RefreshProfiles()
  else
    pwin:Hide()
  end
end

-- Esc: the game hides the frames listed in UISpecialFrames. In game the settings window stayed
-- open while the item list and the profiles window closed, so the same close is hooked here
-- too (a post-hook on our own frames only; nothing of the game is changed). One window per
-- press: when a window over the settings closed, the settings come back at once (same frame).
if hooksecurefunc and CloseSpecialWindows then
  hooksecurefunc("CloseSpecialWindows", function()
    local now = GetTime()
    if popupClosedAt ~= now then
      -- the game closed none of our windows over the settings although one is open: this Esc
      -- closes it here (the settings stay)
      for _, p in pairs(popups) do
        if p:IsShown() then p:Hide() end
      end
    end
    if popupClosedAt == now then
      -- this Esc closed a window over the settings: the settings stay (the next Esc closes them)
      if win and winHiddenAt == now and not win:IsShown() then win:Show() end
      return
    end
    for _, f in ipairs({ win, pwin }) do
      if f and f:IsShown() then f:Hide() end
    end
  end)
end

-- another profile is in use: the settings window shows its values (its widgets read the
-- profile in use; a closed window refreshes when it opens), the profiles window its state
function ns.OnProfileChanged()
  ns.RefreshOptions()
  if pwin and pwin:IsShown() then RefreshProfiles(); pwin:Raise() end
end

------------------------------------------------------------------------
-- entry in the game's Settings -> AddOns list
------------------------------------------------------------------------
function ns.InitOptions()
  if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
  local panel = CreateFrame("Frame")
  local t = Label(panel, "Full Mana Forever", "GameFontNormalLarge")
  t:SetPoint("TOPLEFT", 16, -16)
  panelButton = Button(panel, L.optOpen, 220, 26)
  panelButton:SetPoint("TOPLEFT", 16, -50)
  Tip(panelButton, L.optOpen, L.tipOpen)
  panelButton:SetScript("OnClick", function()
    -- closing Blizzard's panel from addon code is only safe out of combat
    if SettingsPanel and not InCombatLockdown() then pcall(HideUIPanel, SettingsPanel) end
    ns.ToggleOptions(true)
  end)
  local category = Settings.RegisterCanvasLayoutCategory(panel, "Full Mana Forever")
  Settings.RegisterAddOnCategory(category)
end

------------------------------------------------------------------------
-- "what's new" after an update (0.9.17): out of combat, at most once per version, only for
-- versions marked popup; a switch in the settings turns it off
------------------------------------------------------------------------
-- version -> locale keys of its lines (one to three); the newest first
-- every version has its news (/fmf news shows them); popup = the window opens on its own after
-- the update (only releases we call important)
ns.NEWS = {
  ["1.1.4"] = { "news114a" },
  ["1.1.3"] = { "news113a" },
  ["1.1.2"] = { "news112a" },
  ["1.1.1"] = { "news111a" },
  ["1.1.0"] = { "news110a", "news110b", "news110c", popup = true },
  ["1.0.6"] = { "news106a" },
  ["1.0.5"] = { "news105a", "news105b" },
  ["1.0.4"] = { "news104a", "news104b" },
  ["1.0.3"] = { "news103a" },
  ["1.0.2"] = { "news102a" },
  ["1.0.0"] = { "news100a", popup = true },
  ["0.9.20"] = { "news0920a", popup = true },
  ["0.9.19"] = { "news0919a", popup = true },
  ["0.9.18"] = { "news0918a", popup = true },
  ["0.9.17"] = { "news0917a", "news0917b", popup = true },
}
local nwin
local NW = 420
local function BuildNews(version)
  nwin = CreateFrame("Frame", "FullManaForeverNews", UIParent)
  nwin:SetPoint("CENTER", 0, 120)
  nwin:SetWidth(NW)
  nwin:SetFrameStrata("DIALOG")
  nwin:SetToplevel(true)
  nwin:SetMovable(true)
  nwin:EnableMouse(true)
  nwin:SetClampedToScreen(true)
  nwin:RegisterForDrag("LeftButton")
  nwin:SetScript("OnDragStart", nwin.StartMoving)
  nwin:SetScript("OnDragStop", nwin.StopMovingOrSizing)
  nwin:Hide()
  EscListed(nwin, "FullManaForeverNews")
  Skin.Window(nwin, 0, { portrait = Skin.LOGO })
  local T0 = 44 + Skin.ContentTop(nwin)
  local title = Label(nwin, L.newsTitle:format(version), "GameFontNormalLarge")
  Skin.PlaceTitle(title, nwin, PAD)
  local close = CloseButton(nwin)
  Skin.PlaceClose(close, nwin)
  close:SetScript("OnClick", function() nwin:Hide() end)
  Tip(close, L.optClose, L.tipClose)
  local y = -48 + T0
  nwin.lines = {}
  for _, key in ipairs(ns.NEWS[version] or {}) do
    local line = Label(nwin, "• " .. (L[key] or key), "GameFontHighlight")
    line:SetWidth(NW - 2 * PAD)
    line:SetJustifyH("LEFT")
    line:SetPoint("TOPLEFT", PAD, y)
    nwin.lines[#nwin.lines + 1] = line
    y = y - math.max(18, line:GetStringHeight() or 18) - 8
  end
  -- the same switch as "Show what's new after an update" in the settings
  local skip = Check(nwin, L.optShowNews, function() return not ns.db or ns.db.showNews ~= false end,
    function(v)
      ns.SelfTest("stop") -- it would put the old choice back
      if ns.db then ns.db.showNews = v end
    end, L.tipShowNews)
  skip:SetPoint("TOPLEFT", PAD, y)
  nwin.skip = skip
  y = y - 32
  local open = Button(nwin, L.newsSettings, 160)
  open:SetPoint("TOPLEFT", PAD, y)
  open:SetScript("OnClick", function() nwin:Hide(); ns.ToggleOptions(true) end)
  Tip(open, L.newsSettings, L.tipNewsSettings)
  local ok = Button(nwin, L.newsOk, 100)
  ok:SetPoint("TOPRIGHT", nwin, "TOPRIGHT", -PAD, y)
  ok:SetScript("OnClick", function() nwin:Hide() end)
  Tip(ok, L.newsOk, L.tipNewsOk)
  nwin:SetHeight(-y + 40)
end

-- shows the news of this version now, or after the fight; true when there is something to show
local function VersionParts(v)
  local a, b, c = tostring(v):match("^(%d+)%.(%d+)%.(%d+)")
  return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end
local function NotNewer(v, than)
  local a1, b1, c1 = VersionParts(v)
  local a2, b2, c2 = VersionParts(than)
  if a1 ~= a2 then return a1 < a2 end
  if b1 ~= b2 then return b1 < b2 end
  return c1 <= c2
end
function ns.NewsVersion(version)
  if not ns.NEWS then return nil end
  if ns.NEWS[version] then return version end
  local best
  for v in pairs(ns.NEWS) do
    if NotNewer(v, version) and (not best or NotNewer(best, v)) then best = v end
  end
  return best
end

-- after an update from seen to version: the news to show, or nil when the player saw them already
-- (the newest important news between the two: someone updating from 0.9.20 to 1.0.2 gets 1.0)
function ns.NewsAfterUpdate(seen, version)
  local best
  for v, n in pairs(ns.NEWS or {}) do
    if n.popup and NotNewer(v, version) and not (seen and NotNewer(v, seen))
      and (not best or NotNewer(best, v)) then best = v end
  end
  return best
end

-- on its own only important news; /fmf news (force) the news of this version
function ns.ShowNews(version, force)
  version = force and ns.NewsVersion(version) or (ns.NEWS and ns.NEWS[version] and ns.NEWS[version].popup and version)
  if not version then return false end
  if not force and ns.db and ns.db.showNews == false then return false end
  if InCombatLockdown() then
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); pcall(ns.ShowNews, version, force) end)
    return true
  end
  -- built once per version and language (1.0 review: a new window on every /fmf news)
  local key = version .. (ns.acct and ns.acct.language or "")
  if not nwin or nwin.key ~= key then
    if nwin then nwin:Hide() end
    BuildNews(version)
    nwin.key = key
  end
  EscListed(nwin, "FullManaForeverNews")
  -- waiting news count as seen only once the window really shows (not when it waits for a fight)
  if not force and ns.acct and ns.acct.newsPending == version then ns.acct.newsPending = nil end
  nwin.skip.Refresh()
  nwin:Show()
  nwin:Raise()
  return true
end
