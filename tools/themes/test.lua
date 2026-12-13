-- Checks the theme rules: lua5.1 tools/themes/test.lua (from the repo root).
local handlers = {}
local fired = {}
local ns = { UI = {}, db = {}, char = {}, player = {}, talents = { tabs = {} } }
function ns.On(e, f) handlers[e] = handlers[e] or {}; table.insert(handlers[e], f) end
function ns.Fire(e, ...) fired[#fired + 1] = e; for _, f in ipairs(handlers[e] or {}) do f(...) end end
function ns.TabIndexByName(n) for i, t in ipairs(ns.talents.tabs) do if t.name == n then return i end end end
ns.GetActiveBuild = function() return { tree = ns.buildTree } end
local function load(f) assert(loadfile(f))("CoffeyGuide", ns) end
load("UI/ThemeData.lua"); load("UI/Themes.lua")
local T, fails = ns.Theme, 0
local function eq(what, got, want)
  if got ~= want then fails = fails + 1; print("FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want)) end
end
local function pts(a, b, c)
  ns.talents.tabs = { { name = "A", points = a }, { name = "B", points = b }, { name = "C", points = c } }
end

-- Settings carried over from the old Class flair switch.
ns.db = { classFlair = false }; ns.Fire("AddonLoaded", "CoffeyGuide"); eq("flair off -> plain", ns.db.trackerStyle, "plain")
ns.db = { classFlair = true }; ns.Fire("AddonLoaded", "CoffeyGuide"); eq("flair on -> ornate", ns.db.trackerStyle, "ornate")
eq("motion default", ns.db.motion, "full")

-- Every class has a class look and three trees, with art on disk.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
for _, cls in ipairs(CLASSES) do
  ns.player = { class = cls, faction = "Alliance" }
  eq(cls .. " choices", #T.Choices(), 4)
  for _, l in ipairs(T.Choices()) do
    for _, part in ipairs({ "emblem", "corner", "plate" }) do
      local f = io.open("Art/Themes/" .. l.key .. "_" .. part .. ".tga", "rb")
      eq(l.key .. " " .. part .. " file", f ~= nil, true)
      if f then f:close() end
    end
  end
  eq(cls .. " picker options", #T.PickerOptions(), 5)
end
for _, f in ipairs({ "crest_ring", "crest_disc", "role_tank", "role_healer", "role_damage", "fx_dot", "fx_leaf", "fx_rune", "fx_streak" }) do
  local h = io.open("Art/Themes/" .. f .. ".tga", "rb"); eq(f .. " file", h ~= nil, true); if h then h:close() end
end

-- Protection Paladin follows the faction; everything else is shared.
eq("prot alliance", T.Look("PALADIN", 2, "Alliance").key, "paladin_2")
eq("prot horde", T.Look("PALADIN", 2, "Horde").key, "paladin_2_horde")
eq("prot no faction", T.Look("PALADIN", 2, nil).key, "paladin_2")
eq("ret horde", T.Look("PALADIN", 3, "Horde").key, "paladin_3")
eq("feral", T.Look("DRUID", 2, "Horde").name, "Feral Combat")

-- Automatic.
ns.player = { class = "WARRIOR", faction = "Horde" }; ns.char = {}
pts(0, 0, 0); eq("no points -> class look", T.CurrentTab(), 0)
eq("class look key", T.Current().key, "warrior_0")
pts(1, 0, 0); eq("first point -> Arms", T.CurrentTab(), 1)
pts(5, 6, 0); eq("most points -> Fury", T.CurrentTab(), 2)
pts(6, 6, 0); eq("tie keeps Fury", T.CurrentTab(), 2)
pts(7, 6, 0); eq("Arms ahead again", T.CurrentTab(), 1)
ns.char = {}; ns.buildTree = "C"; pts(2, 0, 2); eq("first tie -> the plan's tree", T.CurrentTab(), 3)
ns.char = {}; ns.buildTree = "Z"; pts(2, 2, 0); eq("first tie, plan elsewhere -> first", T.CurrentTab(), 1)
-- Pinned.
T.Pick(3); eq("pinned", T.CurrentTab(), 3)
pts(30, 0, 0); eq("pinned ignores respec", T.CurrentTab(), 3)
eq("pinned label", T.Label(), "Protection")
T.Pick(0); eq("pinned class look", T.CurrentTab(), 0)
T.PickerSet("auto"); eq("back to automatic", ns.char.theme, nil); eq("auto label", T.Label(), "Automatic (Arms)")
eq("pick fires a refresh", fired[#fired], "SettingsChanged")
-- Styles.
ns.db.trackerStyle = "simple"; eq("simple -> no look", T.Current(), nil)
eq("no theme accent in simple", ns.UI.ThemeAccent(), nil)
ns.db.trackerStyle = "ornate"; local r = ns.UI.ThemeAccent(); eq("theme accent", r ~= nil, true)

print(fails == 0 and "theme tests passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
