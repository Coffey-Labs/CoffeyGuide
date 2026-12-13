-- Coffey's Leveling Guide tracker themes: which look the tracker wears.
-- Each class has a look for levels 1-9 (tab 0) and one per talent tree (tabs 1-3); Protection
-- Paladin has an Alliance and a Horde version. The player picks per character: Automatic (the
-- default), the class look, or any tree. Automatic shows the class look until the first talent
-- point, then the tree with the most points; a tie keeps the look already shown.
-- Settings: ns.char.theme (nil = automatic, 0 = class look, 1-3 = a tree), ns.db.trackerStyle
-- (ornate, simple or plain; account-wide) and ns.db.motion (full, calm or off; account-wide).
local ADDON, ns = ...
local UI = ns.UI
local Theme = {}
ns.Theme = Theme

local ART = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Themes\\"
Theme.ART = ART

local function RGB(hex)
  hex = hex:gsub("#", "")
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end
Theme.RGB = RGB

-- Colors as { r, g, b } tables, worked out once per look.
local function Dress(look)
  if look.c then return look end
  look.c = {}
  for _, k in ipairs({ "metal", "metalHi", "metalLo", "glow", "glowDeep", "gem" }) do look.c[k] = { RGB(look[k]) } end
  look.c.base1 = { RGB(look.base[1]) }; look.c.base2 = { RGB(look.base[2]) }
  look.c.fx = {}
  for i, h in ipairs(look.fxColors) do look.c.fx[i] = { RGB(h) } end
  look.emblem = ART .. look.key .. "_emblem"
  look.corner = ART .. look.key .. "_corner"
  look.plate = ART .. look.key .. "_plate"
  return look
end

function Theme.Style() return ns.db and ns.db.trackerStyle or "ornate" end
function Theme.Ornate() return Theme.Style() == "ornate" end
function Theme.Motion() return ns.db and ns.db.motion or "full" end

-- The look for a class and tab (0 class look, 1-3 trees). Protection Paladin follows the faction.
function Theme.Look(class, tab, faction)
  local any
  for _, l in ipairs(ns.THEME_LOOKS or {}) do
    if l.class == class and l.tab == tab then
      if not l.faction or l.faction == faction then return Dress(l) end
      if l.faction == "Alliance" then any = l end
    end
  end
  return any and Dress(any) or nil
end

-- The player's looks in picker order: class look, then the three trees.
function Theme.Choices()
  local p = ns.player or {}
  local out = {}
  for tab = 0, 3 do
    local l = Theme.Look(p.class, tab, p.faction)
    if l then out[#out + 1] = l end
  end
  return out
end

-- Automatic: the tree with the most points; class look with none. A tie keeps what's shown
-- (or, the first time, the talent plan's tree when it's one of the tied ones).
local function AutoTab()
  local tabs = ns.talents and ns.talents.tabs or {}
  local best = 0
  for _, t in ipairs(tabs) do best = math.max(best, t.points or 0) end
  if best == 0 then return 0 end
  local tied = {}
  for i, t in ipairs(tabs) do if (t.points or 0) == best and i <= 3 then tied[#tied + 1] = i end end
  if #tied == 0 then return 0 end
  local last = ns.char and ns.char.themeAuto
  for _, i in ipairs(tied) do if i == last then return i end end
  if #tied > 1 and ns.GetActiveBuild then
    local b = ns.GetActiveBuild()
    local planned
    if b and b.tree then
      -- Tree names can differ in WoW Forever ("Feral" vs "Feral Combat"): match loosely.
      local byName = {}
      for i, t in ipairs(tabs) do if t.name then byName[t.name] = i end end
      local key = ns.MatchSpec and ns.MatchSpec(byName, b.tree) or b.tree
      planned = byName[key]
    end
    for _, i in ipairs(tied) do if i == planned then return i end end
  end
  return tied[1]
end

-- The tab shown now, and whether it was picked automatically.
function Theme.CurrentTab()
  local pick = ns.char and ns.char.theme
  if type(pick) == "number" and pick >= 0 and pick <= 3 then return pick, false end
  -- Before the talents are read (an empty list), don't forget which tree won the last tie.
  local known = ns.talents and #ns.talents.tabs > 0
  if not known then return ns.char and ns.char.themeAuto or 0, true end
  local tab = AutoTab()
  if ns.char then ns.char.themeAuto = tab end
  return tab, true
end

-- The look the tracker wears now, or nil when the style isn't ornate or there's no art.
function Theme.Current()
  if not Theme.Ornate() then return nil end
  local p = ns.player or {}
  local tab = Theme.CurrentTab()
  return Theme.Look(p.class, tab, p.faction) or Theme.Look(p.class, 0, p.faction)
end

-- Pick a look: nil for Automatic, 0 for the class look, 1-3 for a tree.
function Theme.Pick(tab)
  ns.char.theme = tab
  ns.Fire("SettingsChanged")
end

-- What the picker shows for each choice: Automatic first, then the looks.
function Theme.PickerOptions()
  local opts = { { label = "Automatic", value = "auto",
    tip = "The class look until your first talent point, then the talent tree you've put the most points in." } }
  for _, l in ipairs(Theme.Choices()) do
    opts[#opts + 1] = { label = l.tab == 0 and "Class look" or l.name, value = l.tab,
      tip = (l.tab == 0 and "Before level 10. " or (l.chip .. ". ")) .. l.feel }
  end
  return opts
end
function Theme.PickerValue()
  local pick = ns.char and ns.char.theme
  return type(pick) == "number" and pick or "auto"
end
function Theme.PickerSet(v) Theme.Pick(v ~= "auto" and v or nil) end

-- "Automatic (Fury)" or "Fury": the name of what's shown, for the ⋯ menu.
function Theme.Label()
  local tab, auto = Theme.CurrentTab()
  local p = ns.player or {}
  local l = Theme.Look(p.class, tab, p.faction)
  local name = l and (l.tab == 0 and "Class look" or l.name) or "?"
  return auto and ("Automatic (" .. name .. ")") or name
end

-- Account-wide settings, with the old "Class flair" switch carried over.
ns.On("AddonLoaded", function(name)
  if name ~= ADDON or not ns.db then return end
  if ns.db.trackerStyle == nil then
    ns.db.trackerStyle = ns.db.classFlair == false and "plain" or "ornate"
  end
  if ns.db.motion == nil then ns.db.motion = "full" end
end)

-- The accent follows the look's glow while the ornate style is on (the gold accent still wins).
UI.ThemeAccent = function()
  local look = Theme.Current()
  if look then return look.c.glow[1], look.c.glow[2], look.c.glow[3] end
end

-- When the look changes (a talent point, a new pick), repaint everything tinted with the
-- accent, the guide window too, even while the tracker is hidden.
local shown = false
ns.On("Refresh", function()
  local look = Theme.Current()
  local key = look and look.key or nil
  if key ~= shown then
    local first = shown == false
    shown = key
    if not first and UI.Restyle then UI.Restyle() end
  end
end)
