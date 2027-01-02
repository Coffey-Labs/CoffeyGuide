-- Loads Coffey's Leveling Guide against a mock WoW API and drives it through its main flows.
-- usage: lua5.1 harness.lua <addonDir> <dataDir> <race> <raceFile> <class> <faction> <level>
local dir, dataDir = arg[1], arg[2]
local P = { race = arg[3] or "Undead", raceFile = arg[4] or "Scourge", class = arg[5] or "PALADIN",
            faction = arg[6] or "Horde", level = tonumber(arg[7] or "12") }

---------------------------------------------------------------- mock objects
local function mock(name)
  local o = { _name = name, _shown = true, _text = "", _w = 300 }
  local creators = { CreateTexture = 1, CreateFontString = 1, CreateAnimationGroup = 1, CreateAnimation = 1,
                     GetFontString = 1 }
  return setmetatable(o, { __index = function(t, k)
    if type(k) == "string" and k:find("^cg%u") then return nil end -- the addon's own fields start unset
    if creators[k] then return function() return mock(k) end end
    if k == "GetStringHeight" then return function() return 12 end end
    if k == "GetStringWidth" then return function() return 40 end end
    if k == "GetWidth" then return function(self) return self._w end end
    if k == "SetWidth" then return function(self, w) self._w = w end end
    if k == "GetHeight" then return function() return 20 end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    if k == "GetLeft" then return function() return 900 end end
    if k == "GetRight" then return function() return 1240 end end
    if k == "GetTop" then return function() return 700 end end
    if k == "GetCenter" then return function() return 1070, 500 end end
    if k == "GetParent" then return function(self) return rawget(self, "_parent") or UIParent end end
    if k == "SetParent" then return function(self, p) rawset(self, "_parent", p) end end
    if k == "IsVisible" then return function(self) return self._shown end end
    if k == "NumLines" then return function() return 0 end end
    if k == "GetText" then return function(self) return self._text end end
    if k == "SetText" then return function(self, v) self._text = v end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if k == "IsShown" then return function(self) return self._shown end end
    if k == "Show" then return function(self) self._shown = true; local f = rawget(self, "_scripts") and self._scripts.OnShow; if f then f(self) end end end
    if k == "Hide" then return function(self) self._shown = false end end
    if k == "SetShown" then return function(self, v) self._shown = v and true or false end end
    if k == "GetName" then return function(self) return self._name end end
    if k == "GetChecked" then return function() return true end end
    if k == "GetFrameLevel" then return function() return 1 end end
    if k == "SetScript" then return function(self, ev, fn) rawset(self, "_scripts", rawget(self, "_scripts") or {}); self._scripts[ev] = fn end end
    if k == "GetScript" then return function(self, ev) return rawget(self, "_scripts") and self._scripts[ev] end end
    if k == "HookScript" then return function() end end
    if k == "RegisterEvent" then return function(self, e) rawset(self, "_events", rawget(self, "_events") or {}); self._events[e] = true end end
    return function() end
  end })
end

local allFrames = {}
function CreateFrame(_, name, parent)
  local f = mock(name)
  rawset(f, "_parent", parent)
  allFrames[#allFrames + 1] = f
  if name then _G[name] = f end
  return f
end
UIParent = mock("UIParent")
GameTooltip = mock("GameTooltip")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print("CHAT", (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end }
UISpecialFrames = {}
StaticPopupDialogs = {}
tinsert = table.insert
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function geterrorhandler() return function(e) error(e, 0) end end
-- A working hooksecurefunc for globals (the flight timer hooks TakeTaxiNode); frame hooks are no-ops.
function hooksecurefunc(a, b, c)
  if type(a) == "string" and type(_G[a]) == "function" then
    local orig, post = _G[a], b
    _G[a] = function(...) local r = { orig(...) }; post(...); return unpack(r) end
  elseif type(a) == "table" and type(b) == "string" and rawget(a, "_name") ~= nil then
    -- A mock frame's method: wrap it on the frame itself.
    local orig, post = a[b], c
    rawset(a, b, function(...) local r = { orig(...) }; post(...); return unpack(r) end)
  end
end
function TakeTaxiNode() end
C_Timer = { After = function(_, f) f() end }
T = 100
function GetTime() return T end
function IsShiftKeyDown() return false end
function GetQuestDifficultyColor() return { r = 1, g = 1, b = 0 } end
CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, 0.25, 0, 0.25 } end })
ITEM_QUALITY_COLORS = {}
-- Like WoW Forever: no global GetItemInfo, only C_Item.GetItemInfo.
GetItemInfo = nil
C_Item = { RequestLoadItemDataByID = function() end, GetItemIconByID = function() return 134400 end,
           GetItemCount = function() return 0 end, GetItemInfo = function() return nil end }
function IsEquippedItem() return false end
function GetInventoryItemLink(_, slot) return slot == 16 and "item:1001" or (slot == 1 and "item:1002" or nil) end
local ITEMS = { ["item:1001"] = { "INVTYPE_2HWEAPON", 2, 8, { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } },
                ["item:1002"] = { "INVTYPE_HEAD", 4, 3, { ITEM_MOD_STAMINA_SHORT = 4 } },
                ["item:2001"] = { "INVTYPE_2HWEAPON", 2, 1, { ITEM_MOD_STRENGTH_SHORT = 9, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 14 } },
                ["item:2002"] = { "INVTYPE_HEAD", 4, 4, { ITEM_MOD_STAMINA_SHORT = 9 } } }
C_Item.GetItemStats = function(l) return ITEMS[l] and ITEMS[l][4] end
C_Item.GetItemInfoInstant = function(l) local x = ITEMS[l]; if x then return 1, "", "", x[1], 1, x[2], x[3] end end
function InCombatLockdown() return false end
C_Container = { GetContainerNumSlots = function(b) return b == 0 and 2 or 0 end,
  GetContainerItemLink = function(b, s) return s == 1 and "item:2001" or "item:2002" end,
  UseContainerItem = function() end, GetContainerItemInfo = function() return nil end }
function GetNumQuestChoices() return 2 end
function GetQuestItemLink(_, i) return i == 1 and "item:2001" or "item:2002" end
SlashCmdList = {}
-- HereBeDragons stand-in: the player stands at PLAYER_POS (map, x, y with x/y 0-1), and the
-- distance is straight-line on a map 1000 yards across. Every other library is missing.
PLAYER_POS = nil
local HBD_MOCK = setmetatable({
  GetPlayerZonePosition = function() if PLAYER_POS then return PLAYER_POS[2], PLAYER_POS[3], PLAYER_POS[1] end end,
  GetZoneDistance = function(_, m1, x1, y1, m2, x2, y2)
    if m1 ~= m2 then return nil end
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) * 1000
  end,
  -- World positions: the map's own coordinates in yards, one "continent" per map.
  GetPlayerZone = function() return PLAYER_POS and PLAYER_POS[1] end,
  GetPlayerWorldPosition = function() if PLAYER_POS then return PLAYER_POS[2] * 1000, PLAYER_POS[3] * 1000, PLAYER_POS[1] end end,
  GetWorldCoordinatesFromZone = function(_, x, y, map) return x * 1000, y * 1000, map end,
  -- Angle counterclockwise from north (map y grows southward, x eastward), like HereBeDragons.
  GetWorldVector = function(_, _, ox, oy, dx, dy)
    local ex, sy = dx - ox, dy - oy
    local a = math.atan2(-ex, -sy)
    if a < 0 then a = a + 2 * math.pi end
    return a, math.sqrt(ex * ex + sy * sy)
  end,
}, { __index = function() return function() end end })
-- HereBeDragons-Pins stand-in: records what's on the maps in PIN_LOG.
PIN_LOG = { world = {}, mini = {} }
local function dropOwner(list, owner)
  for i = #list, 1, -1 do if list[i].owner == owner then table.remove(list, i) end end
end
local PINS_MOCK = setmetatable({
  AddWorldMapIconMap = function(_, owner, icon, map, x, y, flag)
    PIN_LOG.world[#PIN_LOG.world + 1] = { owner = owner, icon = icon, map = map, x = x, y = y, flag = flag }
  end,
  AddMinimapIconMap = function(_, owner, icon, map, x, y)
    PIN_LOG.mini[#PIN_LOG.mini + 1] = { owner = owner, icon = icon, map = map, x = x, y = y }
  end,
  RemoveAllWorldMapIcons = function(_, owner) dropOwner(PIN_LOG.world, owner) end,
  RemoveAllMinimapIcons = function(_, owner) dropOwner(PIN_LOG.mini, owner) end,
}, { __index = function() return function() end end })
LibStub = setmetatable({}, { __call = function(_, name)
  if name == "HereBeDragons-2.0" then return HBD_MOCK end
  if name == "HereBeDragons-Pins-2.0" then return PINS_MOCK end
end })

function UnitRace() return P.race, P.raceFile, 5 end
function UnitClass() return P.class:sub(1, 1) .. P.class:sub(2):lower(), P.class, 2 end
function UnitFactionGroup() return P.faction end
function UnitLevel() return P.level end
function UnitName() return "Tester" end
function UnitCharacterPoints() return 1 end

local questLog = {}
function GetNumQuestLogEntries() return #questLog end
-- questLog entries: { title, id, complete, level, suggestedGroup }
function GetQuestLogTitle(i) local q = questLog[i]; return q[1], q[4] or 1, q[5], false, nil, q[3] and 1 or nil, nil, q[2] end
local completed = {}
C_QuestLog = { IsQuestFlaggedCompleted = function(id) return completed[id] or false end,
  GetAllCompletedQuestIDs = function() local t = {} for id in pairs(completed) do t[#t+1] = id end return t end,
  GetTitleForQuestID = function(id) return QNAMES[id] end }
QNAMES = {}

-- QUEST_API=c: WoW Forever style, only C_QuestLog (no GetNumQuestLogEntries / GetQuestLogTitle).
if os.getenv("QUEST_API") == "c" then
  GetNumQuestLogEntries, GetQuestLogTitle = nil, nil
  C_QuestLog.GetNumQuestLogEntries = function() return #questLog, #questLog end
  C_QuestLog.GetInfo = function(i)
    local q = questLog[i]
    return q and { title = q[1], questID = q[2], level = q[4] or 1, suggestedGroup = q[5], isHeader = false, questLogIndex = i }
  end
  C_QuestLog.IsComplete = function(id)
    for _, q in ipairs(questLog) do if q[2] == id then return q[3] and true or false end end
    return false
  end
end

-- Talent trees built from the class's builds so names resolve.
local env = { ns = nil }
local tabs, talentsByTab = {}, {}
function GetNumTalentTabs() return #tabs end
function GetTalentTabInfo(t) return 100 + t, tabs[t], "", 1, 3 end
function GetNumTalents(t) return #(talentsByTab[t] or {}) end
function GetTalentInfo(t, i) local x = talentsByTab[t][i]; return x[1], 1, 1, 1, x[2], x[3] end
-- TALENT_API=new: only C_SpecializationInfo.GetTalentInfo (table); TALENT_API=id: talent ID first.
if os.getenv("TALENT_API") == "new" then
  GetTalentInfo = nil
  C_SpecializationInfo = C_SpecializationInfo or {}
  C_SpecializationInfo.GetTalentInfo = function(q)
    local x = talentsByTab[q.specializationIndex] and talentsByTab[q.specializationIndex][q.talentIndex]
    if x then return { name = x[1], icon = 1, tier = 1, column = 1, rank = x[2], maxRank = x[3], talentID = 7 } end
  end
elseif os.getenv("TALENT_API") == "id" then
  function GetTalentInfo(t, i) local x = talentsByTab[t][i]; return 7, x[1], 1, 1, 1, x[2], x[3] end
end
-- TALENT_API=tier: WoW Forever style. No global talent functions; C_SpecializationInfo.GetTalentInfo
-- needs a tier and column; tree names come from C_SpecializationInfo.GetSpecializationInfo.
-- TALENT_API=traits: only C_ClassTalents / C_Traits.
-- TALENT_API=forever: what the live client does (saved talentDiag, build 1.60.1.71619): C_Traits with
-- every talent of the class in one list, and one "tree" named after the class with 0 points, always.
local mode = os.getenv("TALENT_API")
if mode == "tier" or mode == "traits" or mode == "forever" then
  local byTab = talentsByTab
  GetTalentInfo, GetNumTalents, GetTalentTabInfo, GetNumTalentTabs = nil, nil, nil, nil
  C_SpecializationInfo = C_SpecializationInfo or {}
  C_SpecializationInfo.GetSpecializationInfo = function(t) return 100 + t, tabs[t], "", 1, "DAMAGER", 1 end
  if mode == "tier" then
    C_SpecializationInfo.GetTalentInfo = function(q)
      if not q.tier then error("C_SpecializationInfo.GetTalent: query.tier must be specified.") end
      local i = (q.tier - 1) * 4 + q.column
      local x = byTab[q.specializationIndex] and byTab[q.specializationIndex][i]
      if x then return { name = x[1], icon = 1, tier = q.tier, column = q.column, rank = x[2], maxRank = x[3], talentID = 7 } end
    end
  else
    C_SpecializationInfo.GetTalentInfo = nil
    if mode == "forever" then
      function GetNumSpecializations() return 1 end
      C_SpecializationInfo.GetSpecializationInfo = function(t)
        if t == 1 then return 1490, P.class:sub(1, 1) .. P.class:sub(2):lower(), "", 626007, "DAMAGER", 4, 0 end
      end
    end
    local nodes, defs = {}, {}
    C_ClassTalents = { GetActiveConfigID = function() return 5 end }
    C_Traits = {
      GetConfigInfo = function() return { treeIDs = { 1 } } end,
      GetTreeNodes = function()
        wipe(nodes); wipe(defs)
        for _, list in ipairs(byTab) do for _, x in ipairs(list) do nodes[#nodes + 1] = #nodes + 1; defs[#nodes] = x end end
        return nodes
      end,
      GetNodeInfo = function(_, n) return { isVisible = true, entryIDs = { n }, currentRank = defs[n][2], maxRanks = defs[n][3] } end,
      GetEntryInfo = function(_, e) return { definitionID = e } end,
      GetDefinitionInfo = function(d) return { overrideName = defs[d][1] } end,
    }
  end
end
-- TALENT_LATE=1: talent data is empty until after login (as on a slow client).
if os.getenv("TALENT_LATE") then
  local gti, gnt = GetTalentInfo, GetNumTalents
  function GetNumTalents(t) if TALENTS_READY then return gnt(t) end return 0 end
  function GetTalentInfo(t, i) if TALENTS_READY then return gti(t, i) end return nil end
end
function GetNumSkillLines() return 2 end
function GetSkillLineInfo(i)
  if i == 1 then return "Professions", true end
  return "Mining", false, nil, 37, 0, 0, 75
end

---------------------------------------------------------------- load files from the toc
local ns = {}
collectgarbage("collect"); local memBase = collectgarbage("count")
local toc = io.open(dir .. "/CoffeyGuide.toc"):read("*a")
local missing = {}
for line in toc:gmatch("[^\r\n]+") do
  if not line:match("^##") and line:match("%.lua$") and not line:match("^Libs") then
    local path = line:gsub("\\", "/")
    local full = path:match("^Data/") and (dataDir .. "/" .. path:sub(6)) or (dir .. "/" .. path)
    local chunk, err = loadfile(full)
    if not chunk then
      if err:match("No such file") or err:match("cannot open") then missing[#missing + 1] = path
      else error(err) end
    else
      chunk("CoffeyGuide", ns)
    end
  end
end
if #missing > 0 then print("MISSING (not yet written): " .. table.concat(missing, ", ")) end

-- Build fake talent tabs from data.
if mode == "forever" then
  for i, tree in ipairs(ns.TALENT_TREES[P.class]) do
    tabs[i], talentsByTab[i] = tree.name, {}
    for j, tname in ipairs(tree) do talentsByTab[i][j] = { tname, 0, 5 } end
  end
end
for _, b in ipairs(mode ~= "forever" and ns.BUILDS[P.class] or {}) do
  for _, plan in pairs(b.talents) do
    local tname, rank, tab = plan[1], plan[2], plan[3]
    local ti
    for i, n in ipairs(tabs) do if n == tab then ti = i end end
    if not ti then tabs[#tabs + 1] = tab; ti = #tabs; talentsByTab[ti] = {} end
    local found
    for _, x in ipairs(talentsByTab[ti]) do if x[1] == tname then found = x; x[3] = math.max(x[3], rank) end end
    if not found then table.insert(talentsByTab[ti], { tname, 0, rank }) end
  end
end

---------------------------------------------------------------- drive
local function fire(ev, ...)
  for _, f in ipairs(allFrames) do
    if rawget(f, "_events") and f._events[ev] and rawget(f, "_scripts") and f._scripts.OnEvent then
      f._scripts.OnEvent(f, ev, ...)
    end
  end
end

if os.getenv("HISTORY") then
  for _, st in ipairs(ns.ALLSTEPS) do
    if st.classes and st.classes[1] == P.class and st.quests and (st.max or 60) <= P.level then
      for _, q in ipairs(st.quests) do
        local name, id = type(q) == "table" and q[1] or q, type(q) == "table" and q[2] or nil
        local fid = id or (90000 + #name)
        completed[fid] = true; QNAMES[fid] = name
      end
    end
  end
end
-- A spec saved in an earlier session.
do
  local b = ns.BUILDS[P.class][1]
  CoffeyGuideDB = { specs = { [P.class] = { ["my:kept"] = { key = "my:kept", custom = true, name = "Kept", tree = b.tree,
    role = "", summary = "", talents = { [10] = b.talents[10] } } } } }
end
collectgarbage("collect"); local memLoaded = collectgarbage("count")
fire("ADDON_LOADED", "CoffeyGuide")
fire("PLAYER_LOGIN")
do
  local builds = ns.GetBuilds()
  assert(builds[#builds].key == "my:kept" and ns.Specs.Delete("my:kept") and builds[#builds].key ~= "my:kept", "saved specs are back at login")
end
fire("ADDON_LOADED", "Blizzard_TalentUI")
if os.getenv("MEM") then
  collectgarbage("collect")
  print(("memory: %d KB after loading, %d KB after login (mock frames included)"):format(
    memLoaded - memBase, collectgarbage("count") - memBase))
end
if os.getenv("TALENT_LATE") then
  print("talents at login:", ns.char.talentDiag.found)
  TALENTS_READY = true
  fire("SPELLS_CHANGED")
  print("talents after SPELLS_CHANGED:", ns.char.talentDiag.found)
end
print(("route=%d tips=%d builds=%d"):format(#ns.route, #ns.tips, #(ns.BUILDS[P.class] or {})))
local cur = ns.route[ns.CurrentIndex()]
print("current:", cur and (cur.id .. " " .. cur.min .. "-" .. (cur.max or "?") .. " " .. cur.title) or "none")
local b = ns.GetActiveBuild()
print("build:", b and b.name, "spec:", ns.ActiveSpec())
local L, plan = ns.PendingTalent()
print("pending talent:", L, plan and ns.TalentText(plan))
ns.TalentDebug()
if os.getenv("TALENT_API") then for k, v in pairs(ns.char.talentDiag) do print("diag", k, v) end end

-- Every planned talent is in the tree its plan says, and no name is listed twice.
do
  local treeOf = {}
  for _, tree in ipairs(ns.TALENT_TREES[P.class]) do
    for _, name in ipairs(tree) do assert(not treeOf[name], "talent listed twice: " .. name); treeOf[name] = tree.name end
  end
  for _, bd in ipairs(ns.BUILDS[P.class]) do
    for _, p in pairs(bd.talents) do assert(treeOf[p[1]] == p[3], ("%s: %s is in %s"):format(bd.key, p[1], tostring(treeOf[p[1]]))) end
    for name in pairs(bd.respec or {}) do assert(treeOf[name], bd.key .. " respec: unknown talent " .. name) end
  end
end

-- Spec profiles: every plan survives a trip through text, hand-written text is read the way people
-- write it, mistakes are named, and saved specs work like the built-in plans.
do
  local S, builds = ns.Specs, ns.BUILDS[P.class]
  local keepBuild, keepLevel, builtin = ns.char.build, ns.player.level, #builds
  local function same(a, b, what)
    for L = 10, 60 do
      local x, y = a.talents[L], b.talents[L]
      assert((x == nil) == (y == nil), ("%s: level %d is missing"):format(what, L))
      if x then assert(x[1] == y[1] and x[2] == y[2] and x[3] == y[3], ("%s: level %d is %s %d, not %s %d"):format(what, L, y[1], y[2], x[1], x[2])) end
    end
    assert(a.respecAt == b.respecAt and a.tree == b.tree, what .. ": respec level and tree")
    for name, r in pairs(a.respec or {}) do assert(b.respec[name] == r, what .. ": respec " .. name) end
  end
  for _, bd in ipairs(builds) do
    local got, err = S.Parse(S.Text(bd))
    assert(got, bd.key .. ": " .. tostring(err)); same(bd, got, bd.key)
  end

  local def = builds[1]
  for _, bd in ipairs(builds) do if not bd.respecAt then def = bd; break end end
  local className = P.class:sub(1, 1) .. P.class:sub(2):lower()
  local good = S.Text(def)
  -- From a chat post and a Windows editor: a greeting, a code fence, CRLF, curly quotes, a long dash,
  -- other capitals, a comment, a blank line, one level per line, and nothing optional.
  local messy = { "\239\187\191hey, try this one", "```", "coffeyguide SPEC 1", "class: " .. P.class, "", "# mine", "NAME:  Messy |cffff0000one|r |TInterface\\Icons\\x:99|t " }
  for L = 10, 60 do messy[#messy + 1] = (L % 2 == 0 and "%d: %s" or "%d %s"):format(L, (def.talents[L][1]:upper():gsub("'", "\226\128\153"))) end
  messy[#messy + 1] = "```"
  local m, err = S.Parse(table.concat(messy, "\r\n")); assert(m, err)
  assert(not m.name:find("|", 1, true) and m.name:find("^Messy"), "no color codes or textures from other people: " .. m.name)
  m.tree = def.tree; same(def, m, "messy text")
  assert(S.Parse((good:gsub("(%d+)%-(%d+)", "%1 \226\128\147 %2"))), "a long dash between levels")

  -- Each mistake is refused, and the message says which.
  local first, last = def.talents[10][1], nil
  for L = 10, 60 do if def.talents[L][1] ~= first then last = def.talents[L][1]; break end end
  local head = "CoffeyGuide spec 1\nClass: " .. className .. "\nName: x\n"
  local trees = ns.TALENT_TREES[P.class]
  local capstone, top, topMax = trees[1][#trees[1]], trees[1][1], tonumber(trees[1].ranks:sub(1, 1))
  local other = P.class == "MAGE" and "Druid" or "Mage"
  for _, c in ipairs({
    { "", "starts with the line" }, { "hello", "starts with the line" }, { (good:gsub("spec 1", "spec 2", 1)), "newer version" },
    { (good:gsub("Class: %a+", "Class: " .. other, 1)), "for the " .. other }, { (good:gsub("Class: %a+\n", "", 1)), "Add the class" },
    { (good:gsub("Name: [^\n]+\n", "", 1)), "Give it a name" }, { head, "No talents yet" }, { head .. "what is this", "Can't read the line" },
    { head .. "9: " .. top, "level 10 to 60" }, { head .. "10-61: " .. top, "level 10 to 60" }, { head .. "12-10: " .. top, "level 10 to 60" },
    { head .. "10: " .. top .. "\n10: " .. top, "listed twice" }, { head .. "11: " .. top, "Level 10 has no talent" },
    { head .. "10: Nonsense", 'no talent called "Nonsense"' }, { head .. "10: " .. capstone, "needs 30 points" },
    { head .. ("10-%d: %s"):format(10 + topMax, top), "only has " .. topMax }, { head .. "Tree: Nope\n10: " .. top, "should be" },
    { head .. "Respec at: 40\n10: " .. top, "needs both lines" }, { head .. "Respec at: 40\nRespec: " .. top .. " 1\n10: " .. top, "should place 31" },
    { head .. "Respec at: 40\nRespec: Nope 3\n10: " .. top, "talent and its ranks" }, { ("x"):rep(20001), "too long" },
  }) do
    local got, why = S.Parse(c[1])
    assert(not got and why:find(c[2], 1, true), ("expected '%s', got '%s'"):format(c[2], tostring(why)))
  end
  -- A talent that needs another one first, with enough points in the tree but not that talent.
  local needs = 0
  for _, tree in ipairs(trees) do
    for i, name in ipairs(tree) do
      local need = tree.needs and tree.needs[name]
      if need then
        local lines, L, row = {}, 10, tonumber(tree.rows:sub(i, i))
        for j, t in ipairs(tree) do
          if t ~= need[1] and tonumber(tree.rows:sub(j, j)) < row and not (tree.needs[t]) then
            for _ = 1, tonumber(tree.ranks:sub(j, j)) do if L - 10 < 5 * (row - 1) then lines[#lines + 1] = L .. ": " .. t; L = L + 1 end end
          end
        end
        local got, why = S.Parse(head .. table.concat(lines, "\n") .. "\n" .. L .. ": " .. name)
        assert(not got, name .. " without " .. need[1])
        if why:find("needs " .. need[1], 1, true) then needs = needs + 1 end
      end
    end
  end
  assert(needs > 0, "prerequisites are checked")

  -- Saved: in the list after the built-in plans, followed on this character, back after a reload.
  local spec = assert(S.Parse((good:gsub("Name: [^\n]+", "Name: Test Spec", 1):gsub("Author: ?", "Author: Brum", 1))))
  S.Save(spec)
  local function current() return (ns.GetActiveBuild()) end
  assert(#builds == builtin + 1 and current().name == "Test Spec" and current().author == "Brum" and ns.char.build == "my:test spec", "saved and followed")
  S.Save(assert(S.Parse((S.Text(current()):gsub("Author: Brum", "Author: Someone", 1)))))
  assert(#builds == builtin + 1 and current().author == "Someone", "the same name replaces it")
  S.Load(); assert(#builds == builtin + 1 and current().name == "Test Spec", "loaded again")
  ns.db.specs.OTHER = { ["my:z"] = spec }; S.Load(); assert(#builds == builtin + 1, "only this class's specs"); ns.db.specs.OTHER = nil
  ns.player.level = 10; assert(select(2, ns.PendingTalent())[1] == first, "the next talent comes from it"); ns.player.level = keepLevel
  S.Save(assert(S.Parse(head .. "10: " .. first))) -- a plan that stops at level 10
  ns.player.level = 60; ns.PendingTalent(); ns.Fire("OpenGuide", "talents"); ns.player.level = keepLevel

  -- The window: export, edit, save; a mistake can't be saved; delete goes back to auto-detect.
  ns.PickBuild("my:test spec")
  SlashCmdList.COFFEYGUIDE("export"); local box = CoffeyGuideSpecBox
  assert(box:IsShown() and box.edit:GetText() == S.Text(current()) and box.spec, "export shows the plan you follow")
  box.edit:SetText((box.edit:GetText():gsub("Name: [^\n]+", "Name: Edited", 1))); box.edit:GetScript("OnTextChanged")(box.edit)
  box.save:GetScript("OnClick")(box.save)
  assert(not box:IsShown() and current().name == "Edited" and #builds == builtin + 3, "an edited export is a new spec")
  SlashCmdList.COFFEYGUIDE("import"); assert(box.edit:GetText() == "" and not box.spec, "import starts empty")
  box.edit:SetText("10: nothing"); box.edit:GetScript("OnTextChanged")(box.edit)
  box.save:GetScript("OnClick")(box.save); assert(box:IsShown() and #builds == builtin + 3, "nothing saved from a mistake"); box:Hide()
  S.ConfirmDelete(current()); assert(#builds == builtin + 2 and ns.char.build == nil, "deleted: automatic again")
  ns.PickBuild("my:test spec"); S.Delete("my:x"); assert(ns.char.build == "my:test spec", "deleting another one keeps your pick")
  S.Delete("my:test spec"); assert(#builds == builtin and not next(ns.db.specs[P.class]) and not S.Delete("my:x"), "all gone")

  -- What you have now, as a spec: the same ranks, in an order the game allows.
  local function ranks(set)
    for _, list in ipairs(talentsByTab) do for _, x in ipairs(list) do x[2] = set[x[1]] or 0 end end
    ns.ScanTalents()
  end
  ranks({}); assert(S.MyTalents() == nil, "no points: nothing to export")
  SlashCmdList.COFFEYGUIDE("talents"); ns.Fire("SpecBox", "mine")
  local mine = 0
  for _, bd in ipairs(builds) do
    for L = 10, bd.respecAt and bd.respecAt - 1 or 60 do
      local set, n = {}, 0
      for l = 10, L do set[bd.talents[l][1]] = bd.talents[l][2] end
      ranks(set)
      local got, why = S.Parse(S.MyTalents()); assert(got, ("%s at %d: %s"):format(bd.key, L, tostring(why)))
      local have = {}
      for l = 10, 60 do local p = got.talents[l]; if p then have[p[1]] = p[2]; n = n + 1 end end
      for name, r in pairs(set) do assert(have[name] == r, ("%s at %d: %s"):format(bd.key, L, name)) end
      assert(n == L - 9, "one level per point"); mine = mine + 1
    end
  end
  ns.Fire("SpecBox", "mine"); assert(box:IsShown() and box.spec, "my talents in the window"); box:Hide()
  ranks({})

  -- SPEC_FILE=path: check a spec somebody wrote.
  if os.getenv("SPEC_FILE") then
    local fh = assert(io.open(os.getenv("SPEC_FILE"))); local got, why = S.Parse(fh:read("*a")); fh:close()
    assert(got, why)
    S.Save(got); assert(current().key == got.key)
    print(("spec file: %s, %s, %s, levels 10-%d"):format(got.name, got.tree, got.points, got.last)); S.Delete(got.key)
  end
  ns.char.build, ns.player.level = keepBuild, keepLevel
  ns.Fire("Refresh")
  print(("specs: %d plans through text, %d prerequisites, %d talent sets"):format(builtin, needs, mine))
end

-- A plan for every talent tree, with gear weights, a gear list and a spec guide to go with it.
for _, tree in ipairs(ns.TALENT_TREES[P.class]) do
  local n = 0
  for _, bd in ipairs(ns.BUILDS[P.class]) do if bd.tree == tree.name then n = n + 1 end end
  assert(n > 0, "no talent plan for " .. tree.name)
  for _, t in ipairs({ ns.WEIGHTS, ns.GEAR, ns.SPECGUIDES }) do assert(ns.MatchSpec(t[P.class], tree.name), "advice for " .. tree.name) end
end

-- The live client's flat talent list: trees, points, gear spec and plan all come from the ranks.
if mode == "forever" then
  local trees = ns.TALENT_TREES[P.class]
  local function ranks(set)
    for _, list in ipairs(talentsByTab) do for _, x in ipairs(list) do x[2] = set[x[1]] or 0 end end
    ns.ScanTalents()
  end
  local function weightSpec() return (select(2, ns.Gear.Weights())) end
  local keepLevel, keepBuild = ns.player.level, ns.char.build
  ns.char.build = nil
  ranks({})
  assert(#ns.talents.tabs == 3 and ns.talents.total == 0 and select(2, ns.ActiveSpec()) == "plan", "no points: the plan's tree")
  assert(ns.Theme.CurrentTab() == 0, "no points: the class look")
  local changed = {}
  ns.On("SpecChanged", function(s) changed[#changed + 1] = s end)
  for i, tree in ipairs(trees) do
    -- 7 points in this tree, 2 in the next one.
    local was = ns.ActiveSpec()
    ranks({ [tree[1]] = 5, [tree[2]] = 2, [trees[i % 3 + 1][1]] = 2 })
    local spec, from = ns.ActiveSpec()
    assert(spec == tree.name and from == "talents", ("points in %s: got %s"):format(tree.name, tostring(spec)))
    assert(ns.talents.total == 9 and ns.talents.tabs[i].points == 7, "points per tree")
    assert(weightSpec() == ns.MatchSpec(ns.WEIGHTS[P.class], tree.name), "gear weights for " .. tree.name .. ": " .. tostring(weightSpec()))
    assert(ns.MatchSpec(ns.GEAR[P.class], spec) and ns.MatchSpec(ns.SPECGUIDES[P.class], spec), "gear list and spec guide for " .. spec)
    assert(ns.Theme.CurrentTab() == i, "the tracker look follows the tree")
    assert(spec == was or changed[#changed] == spec, "SpecChanged says " .. spec)
  end

  -- A hand pick beats the talents, in the gear advice and the setting, until it's taken back.
  local opts = ns.SpecOptions()
  assert(#opts == 4 and opts[1].value == "auto", "automatic and three trees")
  for i = 2, 4 do
    ns.PickSpec(opts[i].value)
    assert(ns.ActiveSpec() == opts[i].value and weightSpec() == ns.MatchSpec(ns.WEIGHTS[P.class], opts[i].value), "picked " .. opts[i].label)
  end
  ranks({ [trees[1][1]] = 5 })
  assert(ns.ActiveSpec() == trees[3].name, "the pick stays when talents change")
  ns.PickSpec(nil); assert(ns.ActiveSpec() == trees[1].name, "automatic again")

  -- Bag arrows are judged again for the new spec.
  local realUpgrade, realInfo = ns.Gear.Upgrade, ns.ItemInfo
  ns.ItemInfo = function() end
  ns.Gear.Upgrade = function() return ns.ActiveSpec() == trees[2].name and 50 or -50 end
  assert(not ns.Gear.BagIsUpgrade("item:777"), "no arrow for " .. trees[1].name)
  ranks({ [trees[2][1]] = 5 }); assert(ns.Gear.BagIsUpgrade("item:777"), "an arrow after the respec to " .. trees[2].name)
  ns.Gear.Upgrade, ns.ItemInfo = realUpgrade, realInfo

  -- Following a plan point by point never moves you to another plan (two plans can share their
  -- first picks: then it's the default one).
  local follow = 0
  for _, bd in ipairs(ns.BUILDS[P.class]) do
    for L = 10, 60 do
      local function check(set, when)
        ns.player.level = L; ranks(set)
        local got = ns.GetActiveBuild()
        if got ~= bd then
          for _, other in ipairs({ bd, got }) do assert(other.talents) end
          local function fit(o)
            local pl, n = {}, 0
            for l = 10, L do local p = o.talents[l]; if p then pl[p[1]] = math.max(pl[p[1]] or 0, p[2]) end end
            for name, r in pairs(set) do n = n + math.min(r, pl[name] or 0) end
            return n
          end
          assert(fit(got) >= fit(bd) and not bd.default, ("%s at %d%s: moved to %s"):format(bd.key, L, when, got.key))
        end
        follow = follow + 1
      end
      local set = {}
      for l = 10, (bd.respecAt and math.min(L, bd.respecAt - 1) or L) do
        local p = bd.talents[l]; if p then set[p[1]] = math.max(set[p[1]] or 0, p[2]) end
      end
      check(set, bd.respecAt and L >= bd.respecAt and ", before the respec" or "")
      if bd.respecAt and L >= bd.respecAt then
        set = {}; local n = 0
        for name, r in pairs(bd.respec) do set[name] = r; n = n + r end
        assert(n == bd.respecAt - 9, "the respec places every point: " .. n)
        for l = bd.respecAt, L do local p = bd.talents[l]; if p then set[p[1]] = math.max(set[p[1]] or 0, p[2]) end end
        check(set, ", after the respec")
      end
    end
  end

  -- Somebody's own Fire mage, not following any plan: Fire gear and the Fire plan, not Frost.
  if P.class == "MAGE" then
    ns.player.level = 29
    ranks({ Incineration = 5, Accelerant = 5, Ignite = 5, Pyroblast = 1, ["Flame Throwing"] = 2, ["Improved Fire Blast"] = 2 })
    local bd, auto = ns.GetActiveBuild()
    assert(ns.talents.total == 20 and ns.ActiveSpec() == "Fire" and weightSpec() == "Fire", "a Fire mage's gear advice")
    assert(bd.key == "fire" and auto, "a Fire mage's plan: " .. bd.key)
  end

  -- A client in another language: no name matches, and nothing breaks.
  local keepNames = {}
  for t, list in ipairs(talentsByTab) do for j, x in ipairs(list) do keepNames[x] = x[1]; x[1] = "Talent " .. t .. "-" .. j end end
  ns.ScanTalents()
  assert(select(2, ns.ActiveSpec()) ~= "pick" and ns.GetActiveBuild(), "unknown names: still a spec and a plan")
  print("unknown language: spec", ns.ActiveSpec())
  for x, name in pairs(keepNames) do x[1] = name end
  -- One new talent the table doesn't know: counted, and named in /cguide talentdebug.
  local x = talentsByTab[1][1]; local real = x[1]
  x[1] = "Brand New Talent"; ranks({ ["Brand New Talent"] = 3, [trees[2][1]] = 5 })
  assert(ns.talents.total == 8 and ns.talents.unplaced[1] == "Brand New Talent" and ns.ActiveSpec() == trees[2].name, "a talent not in the table")
  x[1] = real

  ranks({}); ns.TalentDebug()
  ns.player.level, ns.char.build, ns.char.themeAuto = keepLevel, keepBuild, nil
  ns.ScanTalents()
  print("forever talents: trees, gear spec, hand pick and " .. follow .. " plan checks")
end

for _, tab in ipairs({ "quests", "route", "talents", "spec", "gear", "professions", "extras", "dungeons", "settings" }) do
  SlashCmdList.COFFEYGUIDE(tab == "route" and "guide" or tab)
  print("rendered tab", tab)
end
SlashCmdList.COFFEYGUIDE("next"); SlashCmdList.COFFEYGUIDE("prev"); SlashCmdList.COFFEYGUIDE("wp")
SlashCmdList.COFFEYGUIDE("")   -- hide
SlashCmdList.COFFEYGUIDE("")   -- show
ns.db.minimized = true; ns.Fire("Refresh"); ns.db.minimized = false
for i = 1, #ns.route do ns.SetView(i) end
ns.SetView(nil)

-- Turn in a step's quests and level up.
local s = ns.route[ns.CurrentIndex()]
if s and s.quests then
  for _, q in ipairs(s.quests) do
    local name, id = type(q) == "table" and q[1] or q, type(q) == "table" and q[2] or nil
    questLog = { { name, id or 999 } }
    fire("QUEST_ACCEPTED", id or 999)
    questLog = {}
    if id then completed[id] = true end
    fire("QUEST_TURNED_IN", id or 999)
  end
end
P.level = P.level + 1
fire("PLAYER_LEVEL_UP", P.level)
ns.ToggleDone(ns.route[ns.CurrentIndex()]); ns.Skip(ns.route[ns.CurrentIndex()])
SlashCmdList.COFFEYGUIDE("reset")
print("after: current", ns.route[ns.CurrentIndex()].id)
fire("BAG_UPDATE_DELAYED")
print("upgrade 2H:", ns.Gear.Upgrade("item:2001"), "plate head usable:", ns.Gear.Usable("item:2002"))
fire("QUEST_COMPLETE")
local tstep; for _, st in ipairs(ns.route) do if st.id == "h_tirisfal_late" then tstep = st end end
if tstep and ns.PlanFor(tstep) and #ns.PlanFor(tstep) >= 4 then
  local function show(label) local _, first, done = ns.PlanProgress(tstep); print("plan", label, "first=", first, "done=", done) end
  show("start")
  questLog = { { "Test Quest", 5001 } }; fire("QUEST_LOG_UPDATE"); show("accepted")
  questLog = { { "Test Quest", 5001, true } }; fire("QUEST_LOG_UPDATE"); show("objectives complete")
  questLog = {}; completed[5001] = true; fire("QUEST_TURNED_IN", 5001); show("turned in")
  local plan = ns.PlanFor(tstep); ns.MarkSub(tstep, plan[4], true); show("go marked")
  print("tirisfal step state:", ns.StepState(tstep))
end
-- Flight path, hearthstone and travel sub-steps tick off by themselves.
local sp; for _, st in ipairs(ns.route) do if st.id == "h_silverpine" then sp = st end end
if sp and ns.PlanFor(sp) then
  local plan = ns.PlanFor(sp)
  local fp, hs = plan[1], plan[2]
  ns.SetView(nil); for i, st in ipairs(ns.route) do if st == sp then ns.SetView(i) end end
  print("silverpine fp/hs before:", ns.SubDone(sp, fp), ns.SubDone(sp, hs))
  function GetBindLocation() return "The Sepulcher" end
  fire("HEARTHSTONE_BOUND")
  local nodes = { { "Undercity, Tirisfal", "REACHABLE" }, { "The Sepulcher, Silverpine Forest", "CURRENT" } }
  function NumTaxiNodes() return #nodes end
  function TaxiNodeName(i) return nodes[i][1] end
  function TaxiNodeGetType(i) return nodes[i][2] end
  fire("TAXIMAP_OPENED")
  print("silverpine fp/hs after:", ns.SubDone(sp, fp), ns.SubDone(sp, hs))
  function GetBindLocation() return "Tarren Mill" end
  print("silverpine hs after rebinding elsewhere:", ns.SubDone(sp, hs))
  local tl = ns.PlanFor(tstep)
  print("tirisfal last go (next step started):", ns.SubDone(tstep, tl[#tl]))
  ns.SetView(nil)
end
SlashCmdList.COFFEYGUIDE("quests")
ns.ShowLink(ns.WEBSITE); print("website:", ns.WEBSITE)

-- Progress detection: quests from a later step in the log, standing in its zone.
SlashCmdList.COFFEYGUIDE("reset")
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}
fire("QUEST_LOG_UPDATE")
local cur0 = ns.CurrentIndex()
local target
for i = cur0 + 2, math.min(#ns.route, cur0 + 12) do
  local st = ns.route[i]
  local plan = ns.PlanFor(st)
  if st.kind == "zone" and not st.optional and plan and #plan >= 6 and (st.min or 1) <= P.level + 2
     and not ns.StepState(st) then target = i; break end
end
if target then
  local st = ns.route[target]
  local seen, log = {}, {}
  for _, s in ipairs(ns.PlanFor(st)) do
    if s.quest and s.quest[2] and not seen[s.quest[2]] and #log < 3 then seen[s.quest[2]] = true; log[#log + 1] = { s.quest[1], s.quest[2] } end
  end
  questLog = log; fire("QUEST_LOG_UPDATE")
  C_Map = { GetBestMapForUnit = function() return st.map end, GetMapInfo = function() return nil end }
  ns.Detect.Invalidate()
  local i, sst, reason = ns.Detect.Suggestion()
  print("detect: current", cur0, "target", target, "suggested", i, reason)
  assert(i == target, "suggestion should point at the step whose quests are in the log")
  ns.Fire("Refresh") -- tracker renders the banner
  ns.Detect.JumpTo(i)
  print("detect: after jump current", ns.CurrentIndex(), "skipped", #ns.char.lastJump.ids)
  assert(ns.CurrentIndex() == target, "jump should land on the target")
  ns.Fire("Refresh")
  ns.Detect.UndoJump()
  print("detect: after undo current", ns.CurrentIndex())
  assert(ns.CurrentIndex() == cur0, "undo should restore the original current step")
  -- Missed: the first quest of the plan untouched, three later quests in the log.
  local plan = ns.PlanFor(st)
  local firstKey, firstName, nLater = nil, nil, 0
  questLog = {}
  local inLog = {}
  for _, s in ipairs(plan) do
    if s.quest and s.quest[2] then
      if not firstKey then firstKey, firstName = s.quest[2], s.quest[1]
      elseif s.quest[2] ~= firstKey and s.quest[1] ~= firstName and not inLog[s.quest[2]] and nLater < 3 then
        inLog[s.quest[2]] = true; nLater = nLater + 1
        questLog[#questLog + 1] = { s.quest[1], s.quest[2] }
      end
    end
  end
  fire("QUEST_LOG_UPDATE")
  local _, first, _, missed = ns.PlanProgress(st)
  local firstIdx; for k, s in ipairs(plan) do if s.quest and s.quest[2] == firstKey then firstIdx = k; break end end
  print("detect: first quest at", firstIdx, "missed:", missed[firstIdx] and "yes" or "no", "cursor at", first, "passed by", ns.MissedCount(missed))
  assert(missed[firstIdx], "an untouched quest before three active ones should count as passed by")
  ns.Fire("Refresh")
  ns.db.compact = true; ns.Fire("Refresh"); ns.db.trackerStyle = "plain"; ns.db.compact = false; ns.Fire("Refresh")
  ns.db.trackerStyle = "simple"; ns.Fire("Refresh"); ns.db.compact = true; ns.Fire("Refresh"); ns.db.compact = false
  ns.db.trackerStyle = "ornate"; ns.db.motion = "calm"; ns.Fire("Refresh"); ns.db.motion = "off"; ns.Fire("Refresh"); ns.db.motion = "full"; ns.Fire("Refresh")
  -- Painted frames: a talent tree's look wears one, in both layouts; the setting takes it off.
  local trackerWas, UIx = ns.char.theme, ns.UI
  local function reach() return UIx.FrameReach(_G.CoffeyGuideTracker) end
  ns.Theme.Pick(1); assert(reach() > 0, "a tree's look: the tracker wears its frame")
  assert(_G.CoffeyGuideWindow.cgFrame.look, "and so does the guide's window")
  ns.db.compact = true; ns.Fire("SettingsChanged"); assert(reach() > 0 and UIx.FrameReach(_G.CoffeyGuideTracker, "top") == reach(), "compact: no crest")
  ns.db.compact = false; ns.db.paintedFrames = false; ns.Fire("SettingsChanged")
  assert(reach() == 0 and not _G.CoffeyGuideWindow.cgFrame.look, "switched off: the thin edge is back")
  ns.db.paintedFrames = true; ns.Theme.Pick(0); assert(reach() == 0, "the class look has no painted frame")
  ns.char.theme = trackerWas; ns.Fire("SettingsChanged")
  ns.Fire("ShowWelcome", true)
  C_Map = nil
else
  print("detect: no later zone step with a plan for this character; skipped")
end
-- Same-name quests: finishing one part of a chain must not tick off the others.
SlashCmdList.COFFEYGUIDE("reset")
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}
completed[70001] = true; QNAMES[70001] = "Shared Name Test"
ns.LoadCompleted(); ns.ResolveCompletedNames(); fire("QUEST_LOG_UPDATE")
assert(ns.IsQuestDone({ "Shared Name Test", 70001 }), "the finished part counts as done")
assert(not ns.IsQuestDone({ "Shared Name Test", 70002 }), "another quest with the same name must not count as done")
assert(ns.IsQuestDone({ "Shared Name Test" }), "a quest known only by name still matches by name")
questLog = { { "Shared Name Test", 70003 } }; fire("QUEST_LOG_UPDATE")
assert(not ns.IsQuestActive({ "Shared Name Test", 70002 }), "a later part in the log is not this part")
assert(ns.IsQuestActive({ "Shared Name Test", 70003 }), "the part in the log is active")
assert(ns.IsQuestActive({ "Shared Name Test" }), "a quest known only by name is active by name")
questLog = {}; fire("QUEST_LOG_UPDATE")
print("names: same-name chain parts stay separate")

-- Levels: reaching a zone's last level must not close it while you are working on it.
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}
fire("QUEST_LOG_UPDATE")
local hold
for _, st in ipairs(ns.route) do
  local plan = ns.PlanFor(st)
  if st.kind == "zone" and not st.optional and st.reach and plan and #plan >= 6 then hold = st; break end
end
-- Quests each step turns in, and which quests more than one step turns in.
local owners = {}
for _, st in ipairs(ns.route) do
  local seen = {}
  for _, s in ipairs(ns.PlanFor(st) or {}) do
    if s.act == "turnin" and s.quest and s.quest[2] and not seen[s.quest[2]] then
      seen[s.quest[2]] = true; owners[s.quest[2]] = (owners[s.quest[2]] or 0) + 1
    end
  end
end
if hold then
  local qs, seen = {}, {}
  for _, s in ipairs(ns.PlanFor(hold)) do
    local id = s.act == "turnin" and s.quest and s.quest[2]
    if id and owners[id] == 1 and not seen[id] then seen[id] = true; qs[#qs + 1] = s.quest end
  end
  local saved = P.level
  local function at(level) P.level = level; ns.player.level = level; ns.Invalidate(); return ns.StepState(hold) end
  assert(at(hold.reach) == "done", "a zone you never started closes at its reach level")
  completed[qs[1][2]] = true; QNAMES[qs[1][2]] = qs[1][1]; ns.LoadCompleted()
  questLog = { { qs[2][1], qs[2][2] }, { qs[3][1], qs[3][2] } }; fire("QUEST_LOG_UPDATE")
  assert(at(hold.reach) == nil, "quests in the log keep the zone open at its reach level")
  assert(at(hold.reach + 4) == nil, "quests in the log keep the zone open up to 4 levels past it")
  assert(at(hold.reach + 5) ~= nil, "a zone left 5+ levels behind closes even with quests in the log")
  questLog = {}; fire("QUEST_LOG_UPDATE")
  assert(at(hold.reach + 2) == nil, "a started zone with quests left stays open for 2 levels past it")
  assert(at(hold.reach + 3) ~= nil, "a started zone closes 3 levels past it")
  at(saved)
  print("levels: " .. hold.id .. " held while working, closes when left behind")
end

-- A quest the route turns in at two steps (put off to a second visit) holds neither of them.
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}
local shared, sharedStep
for _, st in ipairs(ns.route) do
  if st.kind == "zone" and not st.optional and st.reach then
    for _, s in ipairs(ns.PlanFor(st) or {}) do
      local id = s.act == "turnin" and s.quest and s.quest[2]
      if id and (owners[id] or 0) > 1 then shared, sharedStep = s.quest, st; break end
    end
  end
  if shared then break end
end
if shared then
  local saved = P.level
  questLog = { { shared[1], shared[2] } }; fire("QUEST_LOG_UPDATE")
  P.level = sharedStep.reach; ns.player.level = sharedStep.reach; ns.Invalidate()
  assert(ns.StepState(sharedStep) == "done", "a quest turned in at two steps must not hold the first one open")
  P.level = saved; ns.player.level = saved; questLog = {}; fire("QUEST_LOG_UPDATE")
  print("levels: shared turn-in " .. shared[2] .. " does not hold " .. sharedStep.id)
end

-- Objectives: a quest split over several rows ticks off row by row.
SlashCmdList.COFFEYGUIDE("reset")
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}
local OBJECTIVES = {}
C_QuestLog.GetQuestObjectives = function(id) return OBJECTIVES[id] end
local objStep, objRows
for _, st in ipairs(ns.route) do
  local byQuest = {}
  for _, s in ipairs(ns.PlanFor(st) or {}) do
    if s.obj and #s.obj > 0 and s.quest and s.quest[2] then
      byQuest[s.quest[2]] = byQuest[s.quest[2]] or {}
      table.insert(byQuest[s.quest[2]], s)
    end
  end
  for _, rows in pairs(byQuest) do
    if #rows >= 2 and rows[1].obj[1] ~= rows[2].obj[1] then objStep, objRows = st, rows; break end
  end
  if objStep then break end
end
if objStep then
  local q = objRows[1].quest
  local function setObjectives(retail)
    local list = {}
    for k, s in ipairs(objRows) do
      for _, n in ipairs(s.obj) do
        local have = k == 1 and 8 or 3
        local text = retail and (have .. "/8 " .. n .. " slain") or (n .. " slain: " .. have .. "/8")
        list[#list + 1] = { text = text, finished = k == 1, numFulfilled = have, numRequired = 8 }
      end
    end
    OBJECTIVES[q[2]] = list
    questLog = { { q[1], q[2] } }; fire("QUEST_LOG_UPDATE")
  end
  for _, retail in ipairs({ false, true }) do
    setObjectives(retail)
    assert(ns.SubDone(objStep, objRows[1]), "a row whose objectives are done ticks off before the quest is complete")
    assert(not ns.SubDone(objStep, objRows[2]), "a row whose objectives are open stays open")
    assert(ns.SubProgress(objRows[2]):find("3/8"), "an open row shows its live count")
  end
  OBJECTIVES[q[2]] = { { text = "Something else: 0/1", finished = false } }
  questLog = { { q[1], q[2] } }; fire("QUEST_LOG_UPDATE")
  assert(not ns.SubDone(objStep, objRows[1]), "unmatched objective names fall back to the whole quest")
  OBJECTIVES = {}; questLog = {}; fire("QUEST_LOG_UPDATE")
  print("objectives: " .. q[1] .. " ticks off row by row")
end

-- Arrival: a travel row ticks off when you get there, but only while it is the current row.
SlashCmdList.COFFEYGUIDE("reset")
local goStep = ns.route[ns.CurrentIndex()]
local goRow, laterGo
for _, s in ipairs(ns.PlanFor(goStep) or {}) do
  if s.act == "go" and s.wp and s.wp[2] and s.arrive ~= false then
    if not goRow then goRow = s elseif not laterGo then laterGo = s end
  end
end
if goRow then
  local function at(s, dx) PLAYER_POS = { s.wp[1], s.wp[2] / 100 + (dx or 0), s.wp[3] / 100 } end
  for _, s in ipairs(ns.PlanFor(goStep)) do if s == goRow then break end; ns.MarkSub(goStep, s, true) end
  local _, first = ns.PlanProgress(goStep)
  assert(ns.PlanFor(goStep)[first] == goRow, "the travel row is the current row")
  if laterGo then
    at(laterGo); ns.CheckArrival()
    assert(not (ns.char.plan[goStep.id] or {})[laterGo._i], "standing at a later stop doesn't tick it")
  end
  -- Browsing ahead: a later step's travel row must not tick from where you stand.
  for j = ns.CurrentIndex() + 1, #ns.route do
    local st = ns.route[j]
    local plan, f = ns.PlanProgress(st)
    local row = plan and f and plan[f]
    if row and row.act == "go" and row.wp and row.wp[2] then
      ns.SetView(j); at(row); ns.CheckArrival()
      assert(not (ns.char.plan[st.id] or {})[row._i], "a step you are only browsing doesn't tick on arrival")
      ns.SetView(nil); break
    end
  end
  at(goRow, 0.2)
  assert(not ns.CheckArrival(), "far from the waypoint the row stays open")
  UnitOnTaxi = function() return true end; at(goRow, 0.01)
  assert(not ns.CheckArrival(), "flying over the waypoint doesn't tick it")
  UnitOnTaxi = nil
  ns.MarkSub(goStep, goRow, false)
  assert(not ns.CheckArrival(), "a row you unticked by hand stays unticked")
  ns.char.plan[goStep.id][goRow._i] = nil
  assert(ns.CheckArrival() and ns.SubDone(goStep, goRow), "arriving ticks the travel row")
  PLAYER_POS = nil
  print("arrival: " .. goStep.id .. " travel row ticks off on arrival")
end

-- Preparation rows (obj = {}) show no count and follow the whole quest.
for _, st in ipairs(ns.route) do
  for _, s in ipairs(ns.PlanFor(st) or {}) do
    if s.obj and #s.obj == 0 and s.quest and s.quest[2] then
      OBJECTIVES[s.quest[2]] = { { text = "Something: 0/5", finished = false, numFulfilled = 0, numRequired = 5 } }
      questLog = { { s.quest[1], s.quest[2] } }; fire("QUEST_LOG_UPDATE")
      assert(ns.SubProgress(s) == nil, "a preparation row shows no count")
      assert(not ns.SubDone(st, s), "a preparation row waits for the whole quest")
      OBJECTIVES = {}; questLog = {}; fire("QUEST_LOG_UPDATE")
      print("objectives: preparation row in " .. st.id .. " shows no count")
      break
    end
  end
end

---------------------------------------------------------------- 3.5.0 features
SlashCmdList.COFFEYGUIDE("reset")
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; fire("QUEST_LOG_UPDATE")
local function frameWith(script) for _, f in ipairs(allFrames) do if rawget(f, "_scripts") and f._scripts[script] and rawget(f, "_events") then end end end
local itemCalls = {}
local realItemButton = ns.QuestItemButton
ns.QuestItemButton = function(item, region, x, y) itemCalls[#itemCalls + 1] = item or false; return realItemButton(item, region, x, y) end

-- Quest item: a "use" row whose quest data lists an item you carry shows the item button.
local OWN = {}
C_Item.GetItemCount = function(id) return OWN[id] or 0 end
C_Item.GetItemSpell = function(id) return OWN[id] and "Use" or nil end
local useStep, useRow
for _, st in ipairs(ns.route) do
  for _, r in ipairs(ns.PlanFor(st) or {}) do
    if r.act == "use" and r.quest and r.quest[2] and ns.QUEST_ITEMS[r.quest[2]] then useStep, useRow = st, r; break end
  end
  if useStep then break end
end
if useStep then
  local id, item = useRow.quest[2], ns.QUEST_ITEMS[useRow.quest[2]][1]
  questLog = { { useRow.quest[1], id } }; fire("QUEST_LOG_UPDATE")
  assert(ns.QuestItem(id) == nil, "no item button without the item in your bags")
  OWN[item] = 1
  assert(ns.QuestItem(id) == item, "the quest's item in your bags is the item to use")
  -- The game's own quest item wins.
  GetQuestLogSpecialItemInfo = function() return "|Hitem:424242::|h[Thing]|h" end
  OWN[424242] = 1
  assert(ns.QuestItem(id) == 424242, "the quest log's special item comes first")
  GetQuestLogSpecialItemInfo = nil; OWN[424242] = nil
  -- The tracker shows the button when the row is NOW.
  local idx; for i, st in ipairs(ns.route) do if st == useStep then idx = i end end
  for _, r in ipairs(ns.PlanFor(useStep)) do if r == useRow then break end; ns.char.plan[useStep.id] = ns.char.plan[useStep.id] or {}; ns.char.plan[useStep.id][r._i] = true end
  ns.Invalidate(); ns.SetView(idx)
  local _, nowI = ns.NowRow(useStep)
  if ns.PlanFor(useStep)[nowI] == useRow then
    -- NOW only follows the current step: make it current by viewing it as the current one.
  end
  itemCalls = {}
  ns.char.view = nil; ns.SetView(idx)
  ns.Fire("Refresh")
  print("items: " .. useRow.quest[1] .. " -> item " .. item .. "; tracker asked for", tostring(itemCalls[#itemCalls]))
  ns.SetView(nil); OWN = {}; questLog = {}; fire("QUEST_LOG_UPDATE")
  ns.char.plan[useStep.id] = nil
end

-- Quest items the data once missed (QuestieDB stores a list with gaps as a map), and the item
-- button on a turn-in row: there while the quest is being worked on, gone when it's ready.
do
  for id, item in pairs({ [956] = 5338, [1221] = 5880, [1920] = 7247, [2845] = 9189, [4812] = 14339, [7383] = 18151 }) do
    local has = false
    for _, i in ipairs(ns.QUEST_ITEMS[id] or {}) do has = has or i == item end
    assert(has, "quest " .. id .. " has item " .. item)
  end
  local realPlans, realRoute, realIndex, realView, savedPlan = ns.PLANS, ns.route, ns.CurrentIndex, ns.ViewIndex, ns.char.plan
  local st = { id = "t_bell", title = "Feralas", min = 1, max = 60 }
  ns.PLANS = setmetatable({ t_bell = { { act = "turnin", quest = { "Wandering Shay", 2845 }, npc = "Rockbiter", wp = { 1444, 42.4, 22.0, "Rockbiter" } } } }, { __index = realPlans })
  ns.route, ns.char.plan = { st }, {}
  ns.CurrentIndex = function() return 1 end; ns.ViewIndex = ns.CurrentIndex
  local function asked(finished)
    OBJECTIVES[2845] = { { text = "Take Shay to Rockbiter", finished = finished, numFulfilled = finished and 1 or 0, numRequired = 1 } }
    questLog = { { "Wandering Shay", 2845, finished } }; fire("QUEST_LOG_UPDATE")
    itemCalls = {}; ns.Invalidate(); ns.Fire("Refresh")
    return itemCalls[#itemCalls]
  end
  OWN = {}; assert(not asked(false), "no bell in your bags: no button")
  OWN = { [9189] = 1 }
  assert(asked(false) == 9189, "Shay's Bell while you lead her back")
  assert(not asked(true), "ready to hand in: no button")
  ns.PLANS, ns.route, ns.CurrentIndex, ns.ViewIndex, ns.char.plan = realPlans, realRoute, realIndex, realView, savedPlan
  OWN = {}; OBJECTIVES[2845] = nil; questLog = {}; ns.Invalidate(); fire("QUEST_LOG_UPDATE")
  print("items: Shay's Bell on the turn-in row until the quest is ready")
end

-- Group tags: the client's tag and the log's group size; solo players get a Skip.
local TAGS = {}
C_QuestLog.GetQuestTagInfo = function(id) return TAGS[id] end
local gStep, gRow
for _, st in ipairs(ns.route) do
  for _, r in ipairs(ns.PlanFor(st) or {}) do
    if r.act == "accept" and r.quest and r.quest[2] then gStep, gRow = st, r; break end
  end
  if gStep then break end
end
local gid = gRow.quest[2]
TAGS[gid] = { tagID = 1, tagName = "Elite" }
T = T + 31 -- an empty lookup is retried after 30 s
assert(ns.QuestTag(gid) == "Elite", "an elite quest is tagged")
IsInGroup = function() return false end
assert(ns.SoloSkippable(gid), "solo players can skip an elite quest")
IsInGroup = function() return true end
assert(not ns.SoloSkippable(gid), "in a group it's not offered")
IsInGroup = function() return false end
questLog = { { gRow.quest[1], gid, false, 10, 3 } }; fire("QUEST_LOG_UPDATE")
assert(ns.QuestTag(gid) == "Group 3", "a quest in the log shows its group size")
assert(ns.QuestTagText(gid):find("Group 3"), "tag text")
TAGS[77777] = { tagID = 81 }
assert(ns.QuestTag(77777) == "Dungeon" and not ns.SoloSkippable(77777), "dungeon quests aren't offered a solo skip")
ns.SkipQuest(gStep, gid)
for _, r in ipairs(ns.PlanFor(gStep)) do
  if r.quest and r.quest[2] == gid then assert(ns.SubDone(gStep, r), "skipping a quest ticks all its rows") end
end
-- The skip covers the quest's rows in other steps too, and unticking a row takes it back.
local other
for _, st in ipairs(ns.route) do
  if st ~= gStep then for _, r in ipairs(ns.PlanFor(st) or {}) do if r.quest and r.quest[2] == gid then other = { st, r } end end end
end
if other then assert(ns.SubDone(other[1], other[2]), "a skipped quest's rows in another step count as done") end
ns.MarkSub(gStep, gRow, false)
assert(not (ns.char.skipQuest or {})[gid], "unticking a row of a skipped quest takes the skip back")
ns.char.plan[gStep.id] = nil; ns.char.skipQuest = nil; questLog = {}; fire("QUEST_LOG_UPDATE")
ns.db.groupTags = false; assert(ns.QuestTag(gid) == nil, "tags can be turned off"); ns.db.groupTags = true
-- An ordinary quest (the client gives no tag, loaded or not) is asked about once: no request,
-- load, refresh, request loop. (In game that loop refreshed 5 times a second.)
do
  local requests, refreshes, loaded = 0, 0, {}
  local perQuest = {}
  C_QuestLog.RequestLoadQuestByID = function(id)
    requests = requests + 1; perQuest[id] = (perQuest[id] or 0) + 1; loaded[#loaded + 1] = id
  end
  ns.On("Refresh", function() refreshes = refreshes + 1 end)
  T = T + 31
  assert(ns.QuestTag(66601) == nil, "no tag yet")
  for _ = 1, 5 do
    local batch = loaded; loaded = {}
    for _, id in ipairs(batch) do fire("QUEST_DATA_LOAD_RESULT", id, true) end
    ns.Fire("Refresh"); ns.QuestTag(66601)
  end
  for id, n in pairs(perQuest) do assert(n == 1, ("quest %d asked about %d times"):format(id, n)) end
  T = T + 31; ns.QuestTag(66601)
  assert(perQuest[66601] == 1, "and never again: loaded with no tag means none")
  -- A tag that turns up after loading is used, and refreshes once.
  local before = refreshes
  ns.QuestTag(66602)
  TAGS[66602] = { tagID = 81 }
  fire("QUEST_DATA_LOAD_RESULT", 66602, true)
  assert(ns.QuestTag(66602) == "Dungeon" and refreshes == before + 1, "a tag that loads: one refresh")
  C_QuestLog.RequestLoadQuestByID = nil
end
print("tags: elite, group size, dungeon and skip-quest work; untagged quests asked about once")

-- Quest log cleanup and overflow warning.
local cur = ns.route[ns.CurrentIndex()]
local onRoute
for _, r in ipairs(ns.PlanFor(cur) or {}) do if r.act == "turnin" and r.quest and r.quest[2] then onRoute = r.quest; break end end
questLog = { { "Not In The Guide", 88001, false, P.level }, { "Grey One", 88002, false, 1 },
             { "Ready Grey", 88003, true, 1 } }
if onRoute then questLog[#questLog + 1] = { onRoute[1], onRoute[2], false, P.level } end
fire("QUEST_LOG_UPDATE")
local clean = {}
for _, q in ipairs(ns.LogCleanup()) do clean[q.id] = q.why end
assert(clean[88001] == "not on your route", "a quest the guide won't turn in is listed")
if P.level >= 10 then assert(clean[88002] and clean[88002]:find("^grey"), "a grey quest is listed") end
assert(not clean[88003], "a finished quest is never listed")
if onRoute then assert(not clean[onRoute[2]], "a quest on the route isn't listed") end
SlashCmdList.COFFEYGUIDE("quests")
C_QuestLog.GetMaxNumQuestsCanAccept = function() return #questLog end
local _, first = ns.PlanProgress(cur)
local acceptsAhead = 0
for i = first or 1, math.min(#(ns.PlanFor(cur) or {}), (first or 1) + 11) do
  local r = ns.PlanFor(cur)[i]
  if r.act == "accept" and not ns.SubDone(cur, r) then acceptsAhead = acceptsAhead + 1 end
end
local n, max, over = ns.LogPressure(cur)
if acceptsAhead > 0 then assert(over and over > 0, "a full log with accepts ahead warns") end
print("log: cleanup lists " .. #ns.LogCleanup() .. "; full log warning", tostring(over))
ns.Fire("Refresh")
C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end
assert(ns.LogPressure(cur) == nil, "room in the log: no warning")
questLog = {}; fire("QUEST_LOG_UPDATE")

-- Pace: XP per hour and time to level.
local xp, xpMax, lvl = 1000, 10000, P.level
UnitXP = function() return xp end
UnitXPMax = function() return xpMax end
local realUnitLevel = UnitLevel
UnitLevel = function() return lvl end
fire("PLAYER_LOGIN")
T = T + 600; xp = 2000; fire("PLAYER_XP_UPDATE")
local rate = ns.XPPerHour()
assert(rate and math.abs(rate - 6000) < 1, "1000 XP in 10 minutes is 6000 XP/h, got " .. tostring(rate))
assert(math.abs(ns.TimeToLevel() - 8000 / 6000 * 3600) < 1, "time to level at that rate")
T = T + 600; lvl = lvl + 1; xp = 500; fire("PLAYER_LEVEL_UP", lvl); fire("PLAYER_XP_UPDATE")
assert(math.abs(ns.XPPerHour() - (1000 + 8500) / 1200 * 3600) < 1, "XP across a level-up counts")
local left, nq = ns.StepXPLeft(cur)
print(("pace: %d XP/h; %d quests worth %d XP left in %s; line: %s"):format(ns.XPPerHour(), nq, left, cur.id, tostring(ns.PaceText(cur))))
SlashCmdList.COFFEYGUIDE("pace")
UnitLevel = realUnitLevel; UnitXP, UnitXPMax = nil, nil
fire("PLAYER_LOGIN")

-- Hearthstone cooldown.
OWN[6948] = 1
C_Container.GetItemCooldown = function() return T - 600, 1800, 1 end
assert(math.abs(ns.HearthCooldown() - 1200) < 1, "hearth cooldown left")
C_Container.GetItemCooldown = function() return 0, 0, 1 end
assert(ns.HearthCooldown() == 0, "hearth ready")
OWN = {}
assert(ns.HearthCooldown() == nil, "no hearthstone, no status")

-- Dungeon prep: a dungeon in range with quests to pick up.
local dng
for _, st in ipairs(ns.route) do if st.kind == "dungeon" and st.quests and #st.quests > 0 then dng = st; break end end
if dng then
  local saved = P.level
  P.level = dng.min; ns.player.level = dng.min; ns.Invalidate()
  local st = ns.DungeonPrep()
  assert(st, "a dungeon that fits with quests to get is suggested")
  ns.Fire("Refresh")
  ns.char.prepHide = { [st.id] = true }; ns.Invalidate()
  assert(ns.DungeonPrep() ~= st, "a hidden dungeon isn't suggested again")
  ns.char.prepHide = nil
  P.level = saved; ns.player.level = saved; ns.Invalidate()
  print("dungeons: " .. st.id .. " suggested at level " .. dng.min)
  SlashCmdList.COFFEYGUIDE("dungeons")
end

-- Party sync.
local sent = {}
C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function(p, m, ch) sent[#sent + 1] = { p, m, ch } end }
IsInGroup = function() return true end
IsInRaid = function() return false end
UnitInParty = function(n) return n == "Ann" end
Ambiguate = function(n) return (n:match("^[^-]+")) end
UnitClass = function(u) if u == "Ann" then return "Mage", "MAGE" end return P.class:sub(1, 1) .. P.class:sub(2):lower(), P.class, 2 end
RAID_CLASS_COLORS = { MAGE = { r = 0.4, g = 0.8, b = 1 } }
fire("PLAYER_LOGIN")
questLog = { { "Q1", 91001 }, { "Q2", 91002 } }; fire("QUEST_LOG_UPDATE")
fire("GROUP_ROSTER_UPDATE")
assert(#sent >= 2 and sent[1][1] == "CoffeyGuide", "joining a party says hello and sends status")
for _, m in ipairs(sent) do assert(#m[2] <= 255, "addon messages fit") end
local mine = sent[#sent][2]
assert(mine:find("^S|1|") and mine:find("91001"), "status carries the step and quest IDs: " .. mine)
local curStep = ns.route[ns.CurrentIndex()]
fire("CHAT_MSG_ADDON", "CoffeyGuide", "S|1|" .. curStep.id .. "|" .. P.level .. "|3|30|91002,555", "PARTY", "Ann-Realm")
local ps = ns.PartyStatus()
assert(#ps == 1 and ps[1].name == "Ann" and ps[1].where == "same step", "Ann shows up on the same step")
assert(ns.PartyHas(555) and ns.PartyHas(555)[1] == "Ann", "Ann's quests are known")
ns.Fire("Refresh")
fire("CHAT_MSG_ADDON", "CoffeyGuide", "S|1|nope|5|0|1|", "PARTY", "Bob-Realm")
UnitInParty = function() return false end
fire("GROUP_ROSTER_UPDATE")
assert(#ns.PartyStatus() == 0, "members who left are dropped")
IsInGroup = function() return false end
questLog = {}; fire("QUEST_LOG_UPDATE")
print("party: status sent (" .. #mine .. " bytes) and received")

-- Flight times: a timed flight is remembered; untimed routes are estimated.
local nodes = { { "Orgrimmar, Durotar", "CURRENT", 0.5, 0.5 }, { "Crossroads, The Barrens", "REACHABLE", 0.5, 0.6 },
                { "Ratchet, The Barrens", "REACHABLE", 0.6, 0.7 } }
NumTaxiNodes = function() return #nodes end
TaxiNodeName = function(i) return nodes[i][1] end
TaxiNodeGetType = function(i) return nodes[i][2] end
GetNumRoutes = function() return 1 end
TaxiGetSrcX = function() return 0.5 end
TaxiGetSrcY = function() return 0.5 end
TaxiGetDestX = function(i) return nodes[i][3] end
TaxiGetDestY = function(i) return nodes[i][4] end
GetTaxiMapID = function() return 1414 end
local onTaxi = false
UnitOnTaxi = function() return onTaxi end
ns.db.flights = {}
assert(ns.Flight.TimeTo(2) == nil, "no size, no timed flights: no estimate")
TakeTaxiNode(2)
local watcher
for _, f in ipairs(allFrames) do
  if rawget(f, "_scripts") and f._scripts.OnUpdate and not rawget(f, "_events") then watcher = watcher or {} ; watcher[#watcher + 1] = f end
end
local function tick(dt) T = T + dt; for _, f in ipairs(watcher) do f._scripts.OnUpdate(f, dt) end end
onTaxi = true; tick(1)
assert(ns.Flight.Active() == "Crossroads", "in flight: the destination")
ns.Fire("Refresh"); ns.db.compact = true; ns.Fire("Refresh"); ns.Fire("FlightTick"); ns.db.compact = false
tick(90); onTaxi = false; tick(1)
assert(not ns.Flight.Active(), "landed")
local t, est = ns.Flight.TimeTo(2)
assert(t and math.abs(t - 91) <= 1 and not est, "a timed flight is remembered: " .. tostring(t))
local t3, est3 = ns.Flight.TimeTo(3)
assert(t3 and est3 and t3 > t, "an untimed, longer route is estimated from your flights: " .. tostring(t3))
TakeTaxiNode(3); onTaxi = true; tick(1)
local to, leftSec, isEst = ns.Flight.Active()
assert(to == "Ratchet" and leftSec and isEst, "the countdown uses the estimate")
onTaxi = false; tick(1); tick(20)
UnitOnTaxi = nil
print(("flights: Orgrimmar>Crossroads %ds learned, Ratchet ~%ds"):format(t, t3))

---------------------------------------------------------------- 3.7.0: lean data, turn-ins, usable gear
-- Memory: once the route is built only this character's class and side stay loaded.
for _, t in ipairs({ "GEAR", "BUILDS", "SPELLS", "SPECGUIDES", "WEIGHTS" }) do
  for class in pairs(ns[t]) do assert(class == P.class, t .. " keeps only your class, found " .. class) end
end
for _, l in ipairs(ns.THEME_LOOKS) do assert(l.class == P.class, "theme looks: only your class") end
local stepIDs = {}
for _, st in ipairs(ns.ALLSTEPS) do
  assert(not st.faction or st.faction == P.faction, "steps of the other side are let go")
  stepIDs[st.id] = true
end
for id in pairs(ns.PLANS) do assert(stepIDs[id], "a kept plan belongs to one of your steps: " .. id) end
for _, a in ipairs(ns.ATTUNEMENTS) do assert(not a.faction or a.faction == P.faction, "attunements: your side only") end
assert(#ns.route > 0 and next(ns.QUEST_XP), "the route and its quest XP survive")
print(("memory: %d steps, %d plans kept"):format(#ns.ALLSTEPS, (function() local n = 0; for _ in pairs(ns.PLANS) do n = n + 1 end; return n end)()))

-- Turn-ins: a quest complete in the log says READY and which way its NPC is.
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; fire("QUEST_LOG_UPDATE")
SlashCmdList.COFFEYGUIDE("reset")
local tiStep, tiRow
for pass = 1, 2 do
  for i = pass == 1 and ns.CurrentIndex() or 1, #ns.route do
    local st = ns.route[i]
    for _, s in ipairs(ns.PlanFor(st) or {}) do
      if s.act == "turnin" and s.quest and s.quest[2] and s.wp and s.wp[2] then tiStep, tiRow = st, s; break end
    end
    if tiRow then break end
  end
  if tiRow then break end
end
assert(tiRow, "a turn-in row with a location on the route")
local id = tiRow.quest[2]
assert(ns.TurninReady(tiRow) == nil, "not in the log: no ready state")
OBJECTIVES[id] = { { text = "Thing: 0/1", finished = false, numFulfilled = 0, numRequired = 1 } }
questLog = { { tiRow.quest[1], id } }; fire("QUEST_LOG_UPDATE")
assert(ns.TurninReady(tiRow) == false, "in the log, objectives open")
OBJECTIVES[id] = nil
questLog = { { tiRow.quest[1], id, true } }; fire("QUEST_LOG_UPDATE")
assert(ns.TurninReady(tiRow) == true, "complete in the log: ready")
questLog = { { tiRow.quest[1], id } }; fire("QUEST_LOG_UPDATE")
assert(ns.TurninReady(tiRow) == true, "no objectives at all (a delivery quest): ready")
OBJECTIVES[id] = { { text = "Thing: 0/1", finished = false, numFulfilled = 0, numRequired = 1 } }
fire("QUEST_LOG_UPDATE")
assert(ns.TurninReady(tiRow) == false, "objectives open: not ready")
OBJECTIVES[id] = nil
questLog = { { tiRow.quest[1], id, true } }; fire("QUEST_LOG_UPDATE")
local t = ns.TurninFor(id)
assert(t and t.wp and t.wp[1] == tiRow.wp[1] and t.step == tiStep, "the guide's own turn-in row gives the place")
PLAYER_POS = { tiRow.wp[1], tiRow.wp[2] / 100, tiRow.wp[3] / 100 + 0.2 }
local d, word, zone = ns.WaypointDirection(t.wp)
assert(d == 200 and word == "north" and zone == nil, ("200 yd north, same zone: %s %s %s"):format(tostring(d), tostring(word), tostring(zone)))
PLAYER_POS = { tiRow.wp[1], tiRow.wp[2] / 100 + 0.1, tiRow.wp[3] / 100 }
assert(select(2, ns.WaypointDirection(t.wp)) == "west", "target to the west")
C_Map = { GetMapInfo = function(m) return { name = "Zone" .. m } end, GetBestMapForUnit = function() return 1 end }
PLAYER_POS = { -1, 0.5, 0.5 }
assert(ns.DirectionText(t.wp) == "in Zone" .. tiRow.wp[1], "another zone: its name, no distance: " .. tostring(ns.DirectionText(t.wp)))
C_Map = nil
-- On the tracker: the plan's turn-in in NOW reads READY with a direction.
ns.SetView(nil)
for _, s in ipairs(ns.PlanFor(tiStep)) do if s == tiRow then break end; ns.MarkSub(tiStep, s, true) end
for i, st in ipairs(ns.route) do if st == tiStep then ns.char.view = nil; ns.SetView(i) end end
PLAYER_POS = { tiRow.wp[1], tiRow.wp[2] / 100, tiRow.wp[3] / 100 + 0.3 }
ns.Fire("Refresh")
local trk = _G.CoffeyGuideTracker
local _, nowI = ns.NowRow(tiStep)
if ns.PlanFor(tiStep)[nowI] == tiRow and trk and trk.now then
  local label = trk.now.label._text
  assert(label:find("READY TO TURN IN") and label:find("300 YD N"), "NOW label: " .. label)
  print("turn-ins: NOW says " .. label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
-- A ready quest this stop doesn't hand in: the heads-up says where it goes.
local saved = { ns.LogPressure, ns.PendingTalent, ns.UnspentTalentPoints, ns.StillOpen }
ns.LogPressure = function() end; ns.PendingTalent = function() end
ns.UnspentTalentPoints = function() return 0 end; ns.StillOpen = function() return {} end
ns.SetView(nil)
local cur = ns.CurrentIndex()
-- (Only a turn-in at a step behind this one counts; one later on the route is the plan's job.)
local other, laterOne
for i = cur + 1, #ns.route do
  for _, s in ipairs(ns.PlanFor(ns.route[i]) or {}) do
    local q = s.act == "turnin" and s.quest and s.quest[2]
    local t = q and ns.TurninFor(q)
    if t and t.wp and t.step == ns.route[i] then laterOne = s; break end
  end
  if laterOne then break end
end
for i = 1, cur - 1 do
  if i ~= cur then
    for _, s in ipairs(ns.PlanFor(ns.route[i]) or {}) do
      local q = s.act == "turnin" and s.quest and s.quest[2]
      local here = false
      for _, r in ipairs(ns.PlanFor(ns.route[cur]) or {}) do if r.quest and r.quest[2] == q then here = true end end
      for _, r in ipairs(ns.route[cur].quests or {}) do if type(r) == "table" and r[2] == q then here = true end end
      local t = q and ns.TurninFor(q)
      if q and t and t.wp and not here then other = s; break end
    end
  end
  if other then break end
end
if laterOne and trk and trk.heads then
  ns.SetView(nil)
  questLog = { { laterOne.quest[1], laterOne.quest[2], true } }; fire("QUEST_LOG_UPDATE")
  if ns.CurrentIndex() == cur then
    ns.Fire("Refresh")
    assert(not (trk.heads._shown and (trk.heads.text._text or ""):find("Ready:")), "a turn-in later on the route gets no heads-up")
  end
  questLog = {}; fire("QUEST_LOG_UPDATE")
end
if other and trk and trk.heads then
  ns.SetView(nil)
  questLog = { { other.quest[1], other.quest[2], true } }; fire("QUEST_LOG_UPDATE")
  ns.Fire("Refresh")
  local txt = trk.heads.text._text or ""
  if trk.heads._shown then -- (a banner above NOW takes the heads-up's place when it shows)
    assert(txt:find("Ready:") and txt:find(other.quest[1], 1, true), "heads-up for a ready quest handed in elsewhere: " .. txt)
    trk.heads.onRightClick(); ns.Fire("Refresh")
    assert(not (trk.heads._shown and (trk.heads.text._text or ""):find(other.quest[1], 1, true)), "right-click hides it")
    fire("QUEST_TURNED_IN", other.quest[2])
    assert(not ns.char.readyHide[other.quest[2]], "the hide is forgotten once it's handed in")
    print("turn-ins: heads-up for " .. other.quest[1])
  else
    print("turn-ins: something else holds the heads-up slot; heads-up not checked")
  end
end
SlashCmdList.COFFEYGUIDE("quests")
ns.LogPressure, ns.PendingTalent, ns.UnspentTalentPoints, ns.StillOpen = saved[1], saved[2], saved[3], saved[4]
PLAYER_POS = nil; questLog = {}; fire("QUEST_LOG_UPDATE"); ns.SetView(nil)

-- Talent advice: the tracker's talent line and the level-up talent, and one setting for both.
do
  local keep = { ns.LogPressure, ns.PendingTalent, ns.UnspentTalentPoints, ns.StillOpen, ns.Print }
  local fakePlan = { "Harness Talent", 1, "a test pick" }
  ns.LogPressure = function() end; ns.StillOpen = function() return {} end
  ns.PendingTalent = function() return 12, fakePlan, nil, false end
  ns.UnspentTalentPoints = function() return 1 end
  local said = {}
  ns.Print = function(msg, ...) said[#said + 1] = tostring(msg); return keep[5](msg, ...) end
  local function talentSaid() for _, m in ipairs(said) do if m:find("talent:") then return true end end end
  local B = ns.GetActiveBuild()
  local lvl
  for l = 10, 60 do if B and B.talents and B.talents[l] then lvl = l; break end end
  ns.SetView(nil); ns.Fire("Refresh")
  if trk and trk.heads and trk.heads._shown then
    assert((trk.heads.text._text or ""):find("talent point"), "talent advice on the tracker: " .. tostring(trk.heads.text._text))
    ns.db.talentAdvice = false; ns.Fire("SettingsChanged")
    assert(not (trk.heads._shown and (trk.heads.text._text or ""):find("talent")), "talent advice off: no talent line on the tracker")
    ns.db.talentAdvice = true; ns.Fire("SettingsChanged")
    print("talent advice: tracker line, and the setting takes it away")
  else
    print("talent advice: something else holds the heads-up slot; tracker line not checked")
  end
  if lvl then
    local quiet, toasts = ns.db.quiet, ns.db.toasts
    ns.db.quiet, ns.db.toasts = false, true
    ns.Fire("LevelUp", lvl); assert(talentSaid(), "level-up: the talent is named")
    said = {}; ns.db.talentAdvice = false
    ns.Fire("LevelUp", lvl); assert(not talentSaid(), "talent advice off: no talent at level-up")
    ns.db.talentAdvice, ns.db.quiet, ns.db.toasts = true, quiet, toasts
    print("talent advice: level-up talent line, and the setting takes it away")
  end
  ns.LogPressure, ns.PendingTalent, ns.UnspentTalentPoints, ns.StillOpen, ns.Print = keep[1], keep[2], keep[3], keep[4], keep[5]
  ns.Fire("Refresh")
end

-- Gear: nothing is suggested that your class can't use.
ITEMS["item:3001"] = { "INVTYPE_WEAPONOFFHAND", 2, 15, { ITEM_MOD_STAMINA_SHORT = 40, ITEM_MOD_INTELLECT_SHORT = 40 } }
ITEMS["item:3002"] = { "INVTYPE_HEAD", 4, 1, { ITEM_MOD_STAMINA_SHORT = 90, ITEM_MOD_INTELLECT_SHORT = 90, ITEM_MOD_STRENGTH_SHORT = 90, ITEM_MOD_AGILITY_SHORT = 90 } }
ITEMS["item:3003"] = { "INVTYPE_HEAD", 4, 1, { ITEM_MOD_STAMINA_SHORT = 30, ITEM_MOD_INTELLECT_SHORT = 30, ITEM_MOD_STRENGTH_SHORT = 30, ITEM_MOD_AGILITY_SHORT = 30 } }
ITEMS["item:3004"] = ITEMS["item:3003"]
local RED, WHITE = { r = 1, g = 0.125, b = 0.125 }, { r = 1, g = 1, b = 1 }
local other = P.class == "SHAMAN" and "Druid" or "Shaman"
local TIPS = {
  ["item:3002"] = { { leftText = "Crown", leftColor = WHITE }, { leftText = "Classes: " .. other, leftColor = RED } },
  ["item:3003"] = { { leftText = "Cap", leftColor = WHITE }, { leftText = "Head", leftColor = WHITE, rightText = "Cloth", rightColor = WHITE } },
  ["item:3004"] = { { leftText = "Cap", leftColor = WHITE }, { leftText = "Requires Level 99", leftColor = RED }, { leftText = "Durability 0 / 40", leftColor = RED } },
}

C_TooltipInfo = { GetHyperlink = function(l) return TIPS[l] and { lines = TIPS[l] } or { lines = { { leftText = "x" }, { leftText = "y" } } } end }
assert(not ns.Gear.Usable("item:3002"), "an item for another class isn't usable")
assert(ns.Gear.Usable("item:3003"), "a plain cloth cap is")
assert(ns.Gear.Usable("item:3004"), "the level and durability lines don't count")
local dual = P.class == "ROGUE" or ((P.class == "WARRIOR" or P.class == "HUNTER") and P.level >= 20)
assert((ns.Gear.Usable("item:3001") and true or false) == ((P.class == "ROGUE" or P.class == "HUNTER" or P.class == "WARRIOR") and dual),
  "an off-hand dagger only for classes that dual wield")
GetQuestItemLink = function(_, i) return i == 1 and "item:3002" or "item:3003" end
ns.rewardPick = nil; ns.Gear.RecommendReward()
assert(ns.rewardPick == "item:3003", "the reward pick skips the item you can't use: " .. tostring(ns.rewardPick))
C_Container.GetContainerItemLink = function(_, slot) return slot == 1 and "item:3002" or nil end
ns.Gear.ScanBags()
local pop = _G.CoffeyGuideUpgrade
assert(not (pop and pop._shown and (pop.title._text or ""):find("3002")), "no equip popup for an item you can't use")
C_TooltipInfo = nil
print("gear: class-only and off-hand items are left out of upgrades")
-- The upgrade popup can be dragged out of the way (unless locked) and goes home on reset.
pop = _G.CoffeyGuideUpgrade
if not pop then C_Container.GetContainerItemLink = function(_, slot) return slot == 1 and "item:3003" or nil end; ns.Gear.ScanBags(); pop = _G.CoffeyGuideUpgrade end
if pop then
  ns.db.lock = true; ns.db.upgradePos = nil
  pop._scripts.OnDragStart(pop); pop._scripts.OnDragStop(pop)
  ns.db.lock = false
  pop._scripts.OnDragStart(pop); pop._scripts.OnDragStop(pop)
  assert(ns.db.upgradePos, "upgrade popup: dragged, its place is saved")
  ns.Fire("ResetPosition"); assert(ns.db.upgradePos == nil, "upgrade popup: reset positions")
  print("gear: the upgrade popup moves and resets")
else print("gear: no upgrade popup in this run (drag check skipped)") end

---------------------------------------------------------------- 3.7.0: our own arrow, quest list, pins
assert(TomTom == nil and Questie == nil and QuestieLoader == nil, "tested with neither TomTom nor Questie")
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; OBJECTIVES = {}; fire("QUEST_LOG_UPDATE")
SlashCmdList.COFFEYGUIDE("reset"); ns.SetView(nil)
local arrowF, trackerF = _G.CoffeyGuideArrow, _G.CoffeyGuideTracker
assert(arrowF, "the guide's own arrow exists")
-- Its colors are the look the tracker wears (any style), gold with the gold accent.
local look = ns.Theme.Look(P.class, (ns.Theme.CurrentTab()), P.faction)
assert(look and ns.Waypoints.Colors() == look.c, "the arrow wears the tracker theme's colors")
ns.db.accentGold = true; assert(ns.Waypoints.Colors() ~= look.c, "gold accent: a gold arrow"); ns.db.accentGold = false
-- A talent tree has a painted arrow; the class look, thin frames, a simpler tracker and the gold
-- accent keep the plain one. Only one of the two ever shows.
do
  local themeWas, styleWas = ns.char.theme, ns.db.trackerStyle
  local function shows(want, why)
    local art, body = arrowF.art:IsShown() and true or false, arrowF.body:IsShown() and true or false
    assert((arrowF.painted ~= false) == want and art == want and body == not want, why)
    assert(arrowF.halo:IsShown() == arrowF.art:IsShown() and arrowF.glow:IsShown() == arrowF.body:IsShown(), why .. " (halo)")
  end
  ns.db.trackerStyle = "ornate"; arrowF.ring:Hide()
  ns.Theme.Pick(2); shows(true, "a tree's look: its painted arrow")
  assert(arrowF.painted == ns.Theme.Current().key, "the arrow is that tree's")
  if ns.Waypoints.Target() then arrowF._scripts.OnUpdate(arrowF, 0.05); arrowF.ring:Hide() end
  ns.db.accentGold = true; ns.Fire("SettingsChanged"); shows(false, "gold accent: the plain arrow in gold")
  ns.db.accentGold = false; ns.Fire("SettingsChanged"); shows(true, "gold accent off: painted again")
  ns.db.paintedFrames = false; ns.Fire("SettingsChanged"); shows(false, "thin frames: the plain arrow")
  ns.db.paintedFrames = true; ns.db.trackerStyle = "simple"; ns.Fire("SettingsChanged"); shows(false, "simple tracker: the plain arrow")
  ns.db.trackerStyle = "ornate"; ns.Theme.Pick(3); shows(true, "another tree: painted")
  arrowF.ring:Show(); ns.Theme.Pick(1); assert(not arrowF.art:IsShown() and not arrowF.body:IsShown(), "arrived: only the ring, whatever the look")
  arrowF.ring:Hide(); ns.Theme.Pick(0); shows(false, "the class look: the plain arrow")
  ns.char.theme, ns.db.trackerStyle = themeWas, styleWas; ns.Fire("SettingsChanged")
end
-- Docked beside the tracker, floats on right-click.
ns.Fire("Refresh")
assert(arrowF:GetParent() == trackerF, "docked: a child of the tracker")
arrowF._scripts.OnClick(arrowF, "RightButton")
assert(ns.db.arrowDock == false and arrowF:GetParent() == UIParent, "right-click: it floats")
arrowF._scripts.OnClick(arrowF, "RightButton")
assert(ns.db.arrowDock == true and arrowF:GetParent() == trackerF, "right-click again: docked")
trackerF:Hide(); ns.Waypoints.Place()
assert(arrowF:GetParent() == trackerF, "docked: it stays with the tracker, so it hides with it")
trackerF:Show(); ns.Waypoints.Place()
-- Pointing: distance while walking, Arrived on the spot.
local t0 = ns.Waypoints.Target()
if t0 then
  GetPlayerFacing = function() return 0 end
  PLAYER_POS = { t0.map, t0.x, t0.y + 0.2 }
  arrowF._scripts.OnUpdate(arrowF, 0.05)
  assert(arrowF.dist._text:find("200 yd"), "arrow distance: " .. tostring(arrowF.dist._text))
  PLAYER_POS = { t0.map, t0.x, t0.y + 0.15 }; arrowF._scripts.OnUpdate(arrowF, 1)
  PLAYER_POS = { t0.map, t0.x, t0.y + 0.10 }; arrowF._scripts.OnUpdate(arrowF, 1)
  assert(arrowF.dist._text:find("100 yd") and arrowF.dist._text:find(":"), "walking toward it: an ETA: " .. arrowF.dist._text)
  PLAYER_POS = { t0.map, t0.x, t0.y + 0.002 }; arrowF._scripts.OnUpdate(arrowF, 0.05)
  assert(arrowF.dist._text:find("Arrived") or ns.Waypoints.Target() ~= t0, "on the spot: arrived (or on to the next point)")
  print("arrow: " .. P.class .. " theme, docked, 200 yd -> ETA -> Arrived")
end
-- /way sets an arrow anywhere; the guide doesn't take it back until its objective changes.
PLAYER_POS = { 1411, 0.5, 0.5 }
assert(SlashCmdList.COFFEYGUIDEWAY, "/way is ours when nothing else claims it")
SlashCmdList.COFFEYGUIDEWAY("52.1 43.8 Test spot")
local wt = ns.Waypoints.Target()
assert(wt and wt.label == "Test spot" and wt.map == 1411 and math.abs(wt.x - 0.521) < 1e-6, "/way x y note")
ns.Fire("Refresh"); questLog = {}; fire("QUEST_LOG_UPDATE")
assert(ns.Waypoints.Target() and ns.Waypoints.Target().label == "Test spot", "a waypoint you set stays across refreshes")
ns.db.pins = not ns.db.pins; ns.Fire("SettingsChanged"); ns.db.pins = not ns.db.pins
assert(ns.Waypoints.Target() and ns.Waypoints.Target().label == "Test spot", "a settings change keeps a waypoint you set")
-- Reaching it: after a moment the arrow goes back to the guide's objective.
GetPlayerFacing = function() return 0 end
PLAYER_POS = { 1411, 0.521, 0.438 }
arrowF._scripts.OnUpdate(arrowF, 0.05); arrowF._scripts.OnUpdate(arrowF, 4)
assert(not (ns.Waypoints.Target() and ns.Waypoints.Target().label == "Test spot"), "a /way point clears once you're there")
PLAYER_POS = { 1411, 0.5, 0.5 }
SlashCmdList.COFFEYGUIDEWAY("52.1 43.8 Test spot")
SlashCmdList.COFFEYGUIDEWAY("clear")
assert(ns.Waypoints.Target() == nil, "/way clear")
assert(not ns.Waypoints.Way("north please"), "/way without numbers explains itself")
ns.Fire("WaypointCurrent", false)
PLAYER_POS = nil

-- Quest pins, mob tooltips and the quest list, from the guide's own data.
local qStep, qRows = nil, {}
for i = ns.CurrentIndex(), #ns.route do
  local st = ns.route[i]
  for _, s in ipairs(ns.PlanFor(st) or {}) do
    if s.quest and s.quest[2] and s.wp then
      qRows[s.quest[2]] = qRows[s.quest[2]] or {}
      qRows[s.quest[2]][s.act] = s
    end
  end
  qStep = st
  local found
  for id, r in pairs(qRows) do if r.turnin and (r.kill or r.collect) then found = id end end
  if found then qRows = { id = found, rows = qRows[found] }; break end
end
if qRows.id then
  local id, rows = qRows.id, qRows.rows
  local obj = (rows.kill or rows.collect)
  OBJECTIVES[id] = { { text = "Hexed Troll slain: 3/8", finished = false, numFulfilled = 3, numRequired = 8 } }
  questLog = { { rows.turnin.quest[1], id } }; fire("QUEST_LOG_UPDATE")
  local kinds = {}
  for _, sp in ipairs(ns.QuestMap.Specs()) do if sp.id == id then kinds[sp.kind] = sp end end
  assert(kinds.turnin and kinds.turnin.grey and not kinds.turnin.ready, "a ? for a quest in the log, grey until ready")
  assert(kinds.area, "a ring over the objective area")
  local ml = ns.QuestMap.MobLines("Hexed Troll")
  assert(ml and ml[1].title == rows.turnin.quest[1] and ml[1].objectives[1].have == 3, "mob tooltip names the quest and count")
  assert(ns.QuestMap.MobLines("Someone Else") == nil, "other mobs: nothing")
  -- The quest list shows it with its objective; the arrow goes to the objective area.
  local ql = _G.CoffeyGuideQuestList
  assert(ql and ql._shown, "the quest list shows with quests in the log")
  local seen, objLine = false, false
  for _, ln in ipairs(ns.QuestList.Lines()) do
    if ln.kind == "quest" and ln.id == id then seen = true end
    if ln.kind == "obj" and ln.id == id and ln.text:find("3/8") then objLine = true end
  end
  assert(seen and objLine, "quest and objective count in the list")
  local wp = ns.QuestList.Target(id)
  assert(wp and wp[1] == obj.wp[1] and wp[2] == obj.wp[2], "unfinished: the arrow goes to the objective")
  -- Ready: the turn-in.
  OBJECTIVES[id] = nil; questLog = { { rows.turnin.quest[1], id, true } }; fire("QUEST_LOG_UPDATE")
  local ready = false
  for _, ln in ipairs(ns.QuestList.Lines()) do if ln.kind == "ready" and ln.id == id then ready = ln.text:find("Ready") ~= nil end end
  assert(ready, "a ready quest says so in the list")
  wp = ns.QuestList.Target(id)
  assert(wp and wp[2] == rows.turnin.wp[2], "ready: the arrow goes to the turn-in")
  -- An arrow you set for a quest follows it: off once the quest leaves the log.
  ns.QuestList.Arrow(id, rows.turnin.quest[1])
  assert(ns.Waypoints.Manual(), "the quest list's arrow is yours")
  questLog = {}; fire("QUEST_LOG_UPDATE")
  assert(not ns.Waypoints.Manual(), "handed in: the arrow goes back to the guide")
  questLog = { { rows.turnin.quest[1], id, true } }; fire("QUEST_LOG_UPDATE")
  kinds = {}
  for _, sp in ipairs(ns.QuestMap.Specs()) do if sp.id == id then kinds[sp.kind] = sp end end
  assert(kinds.turnin and kinds.turnin.ready and not kinds.area, "ready: a gold ?, no objective ring")
  ns.QuestList.Lines(); ns.Fire("Refresh")
  -- The game's own tracker (ObjectiveTrackerFrame on this client) hides while ours shows, and
  -- comes back when ours goes.
  if not _G.QuestWatchFrame and not _G.WatchFrame then
    local otf = CreateFrame("Frame", "ObjectiveTrackerFrame"); otf:Show()
    ns.QuestList.UpdateGameWatch()
    assert(not otf._shown, "the game's objective tracker hides while our list shows"); print("game tracker hidden and restored")
    otf:Show(); assert(not otf._shown, "and stays hidden when the game shows it again")
    ns.db.questList = false; ns.Fire("SettingsChanged"); ns.QuestList.Refresh()
    assert(otf._shown, "our list off: the game's tracker is back")
    ns.db.questList = true; ns.QuestList.Refresh()
    _G.ObjectiveTrackerFrame = nil
  end
  -- Spawns from QuestieDB (a stand-in through its public API): a dot per spawn, a shaded area
  -- per group, the nearest on the minimap; the creature's ID names the objective in its tooltip.
  local function spawnPins()
    local dots, shadesN, mini = 0, 0, 0
    for _, p in ipairs(PIN_LOG.world) do
      local inf = rawget(p.icon, "info")
      if rawget(p.icon, "isShade") == true then shadesN = shadesN + 1
      elseif type(inf) == "table" and inf.quest == id then dots = dots + 1; assert(p.flag == 0, "spawn pins only on the zone's own map") end
    end
    for _, p in ipairs(PIN_LOG.mini) do
      local inf = rawget(p.icon, "info")
      if type(inf) == "table" and inf.quest == id then mini = mini + 1 end
    end
    return dots, shadesN, mini
  end
  local qmap = obj.wp[1]
  OBJECTIVES[id] = { { text = "Hexed Troll slain: 3/8", finished = false, numFulfilled = 3, numRequired = 8 } }
  questLog = { { rows.turnin.quest[1], id } }; fire("QUEST_LOG_UPDATE")
  assert(select(1, spawnPins()) == 0, "no QuestieDB: no spawn dots")
  -- Without it, the setting and the objective ring say why and where to get it.
  assert(ns.Spawns.Status() == "missing" and ns.Spawns.StatusText():find("CurseForge"), "not installed: where to get it")
  C_AddOns = { GetAddOnInfo = function(n) return n, n, "", false, "DISABLED" end, IsAddOnLoaded = function() return false end }
  ns.Spawns._reset(); assert(ns.Spawns.Status() == "disabled" and ns.Spawns.StatusText():find("AddOns list"), "turned off: tick it")
  C_AddOns.IsAddOnLoaded = function(n) return n == "QuestieDB" end
  ns.Spawns._reset(); assert(ns.Spawns.Status() == "old", "loaded but no GetLibQuestieDB: too old")
  C_AddOns = nil; ns.Spawns._reset()
  GetLibQuestieDB = function(contract, addon)
    assert(contract == 6 and addon == "CoffeyGuide", "asks for contract 6 by our name")
    return {
      Quest = { objectives = function(q) if q == id then return { { { 7001, nil, 8 } } } end end,
                triggerEnd = function() return nil end },
      Npc = { name = function(n) return n == 7001 and "Hexed Troll" or nil end,
              spawns = function(n) if n == 7001 then return { [9001] = { { 40, 50 }, { 41, 51 }, { 42, 50 }, { 80, 20 }, { -1, -1 } } } end end },
      Item = {}, Object = {},
      Support = { Get = function(m) if m == "ZoneDB" then return { private = {
        areaIdToUiMapId = "return { [9001] = " .. qmap .. " }", areaIdToUiMapIdOverride = "return {}" } } end end },
    }
  end
  ns.Spawns._reset()
  PLAYER_POS = { qmap, 0.41, 0.50 }
  ns.QuestMap.Update(true)
  local d, sh, mi = spawnPins()
  assert(d == 4 and sh == 2, ("4 spawns as dots (no unknown spot), 2 shaded groups: %d dots, %d shades"):format(d, sh))
  assert(mi == 4, "the nearest dots on the minimap")
  -- The minimap carries only what's on the player's map (ready turn-ins excepted), and no area
  -- ring for a quest whose dots are there: HereBeDragons moves every minimap pin each frame.
  for _, p in ipairs(PIN_LOG.mini) do
    local inf = rawget(p.icon, "info")
    if type(inf) == "table" and inf.kind then
      assert(p.map == qmap or (inf.kind == "turnin" and inf.ready), "minimap quest pin off the player's map: " .. tostring(inf.key))
      assert(not (inf.kind == "area" and inf.id == id), "the area ring goes when the quest's dots are there")
    end
  end
  ns.QuestMap.SizeShades()
  assert(ns.Spawns.Status() == "ok", "enabled: ok")
  local nl = ns.QuestMap.NpcLines("Creature-0-3110-0-12-7001-0000ABCD")
  assert(nl and nl[1].title == rows.turnin.quest[1] and nl[1].objectives[1].have == 3, "tooltip by creature ID")
  assert(ns.QuestMap.NpcLines("Creature-0-3110-0-12-7002-0000ABCD") == nil, "another creature: nothing")
  C_AddOns = { IsAddOnLoaded = function(n) return n == "Questie" end }
  ns.QuestMap.Update(true); assert(select(1, spawnPins()) == 0, "Questie running: it draws its own")
  assert(ns.Spawns.Status() == "questie", "and the setting says so")
  C_AddOns = nil
  ns.db.questSpawns = false; ns.QuestMap.Update(true); assert(select(1, spawnPins()) == 0, "setting off: none")
  ns.db.questSpawns = true
  OBJECTIVES[id] = { { text = "Hexed Troll slain: 8/8", finished = true, numFulfilled = 8, numRequired = 8 },
                     { text = "Something else: 0/1", finished = false, numFulfilled = 0, numRequired = 1 } }
  fire("QUEST_LOG_UPDATE"); ns.QuestMap.Update(true)
  assert(select(1, spawnPins()) == 0, "an objective that's done: its dots go")
  OBJECTIVES[id] = { { text = "Hexed Troll slain: 3/8", finished = false, numFulfilled = 3, numRequired = 8 } }
  fire("QUEST_LOG_UPDATE"); ns.QuestMap.Update(true)
  print(("spawns: %d dots, %d shaded areas, %d on the minimap, tooltip by creature ID"):format(spawnPins()))
  GetLibQuestieDB = nil; ns.Spawns._reset(); PLAYER_POS = nil; ns.QuestMap.Update(true)
  OBJECTIVES[id] = nil; questLog = { { rows.turnin.quest[1], id, true } }; fire("QUEST_LOG_UPDATE")
  -- Its own window by default, on the right; docks under the tracker from the header's right-click.
  assert(ql:GetParent() == UIParent and not ns.db.questListDocked, "the quest list is its own window")
  assert(not ql.skin._shown, "no background on its own")
  ql.head._scripts.OnClick(ql.head, "RightButton")
  assert(ql:GetParent() == trackerF and ql.skin._shown, "right-click the header: docked, with the panel")
  ql.head._scripts.OnClick(ql.head, "RightButton")
  assert(ql:GetParent() == UIParent and not ql.skin._shown, "and back to its own window")
  -- Dragging: only when unlocked, and the drop isn't taken as a click. A locked drag saves nothing.
  ns.db.questListPos = nil
  ns.db.lock = true; ql._scripts.OnDragStart(ql); ql._scripts.OnDragStop(ql); ns.db.lock = false
  assert(ns.db.questListPos == nil, "locked: no position saved")
  ql._scripts.OnDragStart(ql); ql._scripts.OnDragStop(ql)
  assert(ns.db.questListPos, "dragged: its place is saved")
  ns.Fire("ResetPosition"); assert(ns.db.questListPos == nil, "reset positions: back to the default spot"); print("quest list window: own, docked, drag, reset")
  -- Fold, toggle off, and the setting brings the game's list back.
  ns.char.qlFolded = true; ns.QuestList.Refresh(); ns.char.qlFolded = nil
  ns.Fire("ToggleQuestList"); assert(not ql._shown, "toggled off"); ns.Fire("ToggleQuestList")
  -- Questie running: the list steps aside (its tracker does this job), unless it's asked for.
  assert(ql._shown, "toggled back on")
  C_AddOns = { IsAddOnLoaded = function(n) return n == "Questie" end }
  ns.QuestList.Refresh(); assert(not ql._shown, "Questie running: the quest list steps aside")
  ns.Fire("ToggleQuestList")
  assert(ql._shown and ns.db.questList and ns.db.questListQuestie, "asked for while Questie runs: shown, and remembered")
  ns.Fire("ToggleQuestList"); assert(not ql._shown and not ns.db.questList, "and off again")
  ns.db.questList, ns.db.questListQuestie = true, false
  C_AddOns = nil; ns.QuestList.Refresh(); assert(ql._shown, "no Questie: the list is back")
  print("quest list: steps aside for Questie, and shows with it when asked")
  print("quest list: " .. rows.turnin.quest[1] .. " with objectives, ready line, arrow targets; pins and mob tooltip")
  OBJECTIVES = {}; questLog = {}; fire("QUEST_LOG_UPDATE")
end
SlashCmdList.COFFEYGUIDE("list"); SlashCmdList.COFFEYGUIDE("list")
-- Lock from the menu or the slash command; dragging while locked says how to unlock.
local wasLock = ns.db.lock
SlashCmdList.COFFEYGUIDE("lock"); assert(ns.db.lock == true, "/cguide lock")
arrowF._scripts.OnDragStart(arrowF)
SlashCmdList.COFFEYGUIDE("unlock"); assert(ns.db.lock == false, "/cguide unlock")
ns.ToggleLock(); assert(ns.db.lock == true, "the menu's toggle locks"); ns.ToggleLock(); assert(ns.db.lock == false)
ns.db.lock = wasLock
SlashCmdList.COFFEYGUIDE("way 40 60")

---------------------------------------------------------------- 3.7.0: new spell ranks on the action bars
do
  local BOOK = { { "Frostbolt", 116, "Rank 1" }, { "Frostbolt", 205, "Rank 2" }, { "Arcane Intellect", 1459, "Rank 1" } }
  local ACTIONS = { [1] = { "spell", 205 }, [2] = { "spell", 116 }, [3] = { "macro", 5 }, [4] = { "spell", 1459 } }
  local CURSOR
  GetNumSpellTabs = function() return 1 end
  GetSpellTabInfo = function() return "General", "", 0, #BOOK end
  GetSpellBookItemName = function(i) return BOOK[i][1], BOOK[i][3] end
  GetSpellBookItemInfo = function(i) return "SPELL", BOOK[i][2] end
  GetActionInfo = function(slot) local a = ACTIONS[slot]; if a then return a[1], a[2] end end
  PickupSpell = function(id) CURSOR = { "spell", id } end
  PlaceAction = function(slot) local old = ACTIONS[slot]; ACTIONS[slot] = CURSOR; CURSOR = old end
  ClearCursor = function() CURSOR = nil end
  GetCursorInfo = function() if CURSOR then return CURSOR[1], CURSOR[2] end end
  local R = ns.SpellRanks
  R._reset(); R.Check() -- what you know now
  BOOK[#BOOK + 1] = { "Frostbolt", 837, "Rank 3" }
  fire("LEARNED_SPELL_IN_TAB"); fire("SPELLS_CHANGED")
  assert(ACTIONS[1][2] == 837, "your best Frostbolt moves up to rank 3")
  assert(ACTIONS[2][2] == 116, "the rank 1 you kept on purpose stays")
  assert(ACTIONS[3][1] == "macro" and ACTIONS[4][2] == 1459, "macros and other spells stay")
  assert(CURSOR == nil, "nothing left on the cursor")
  -- In combat: after the fight.
  local inCombat = true
  InCombatLockdown = function() return inCombat end
  BOOK[#BOOK + 1] = { "Frostbolt", 7322, "Rank 4" }
  fire("SPELLS_CHANGED")
  assert(ACTIONS[1][2] == 837 and R._pending(), "in combat: it waits")
  inCombat = false; fire("PLAYER_REGEN_ENABLED")
  assert(ACTIONS[1][2] == 7322 and not R._pending(), "after combat: rank 4")
  -- Something on the cursor: it waits for you to drop it.
  CURSOR = { "item", 6948 }
  BOOK[#BOOK + 1] = { "Frostbolt", 8406, "Rank 5" }
  fire("SPELLS_CHANGED")
  assert(ACTIONS[1][2] == 7322, "dragging something: wait")
  CURSOR = nil; fire("CURSOR_CHANGED")
  assert(ACTIONS[1][2] == 8406, "cursor free: rank 5")
  -- Setting off: nothing moves.
  ns.db.rankUp = false
  BOOK[#BOOK + 1] = { "Frostbolt", 8407, "Rank 6" }
  fire("SPELLS_CHANGED")
  assert(ACTIONS[1][2] == 8406, "setting off: left alone")
  ns.db.rankUp = true
  -- The spellbook reporting ranks late (no rank text at first) is not a new rank.
  local noRanks = true
  GetSpellBookItemName = function(i) return BOOK[i][1], (not noRanks) and BOOK[i][3] or "" end
  ACTIONS[2] = { "spell", 116 }
  R._reset(); R.Check()
  noRanks = false; fire("SPELLS_CHANGED")
  assert(ACTIONS[2][2] == 116 and ACTIONS[1][2] == 8406, "ranks showing up late move nothing")
  InCombatLockdown = function() return false end
  GetNumSpellTabs, GetSpellTabInfo, GetSpellBookItemName, GetSpellBookItemInfo = nil, nil, nil, nil
  GetActionInfo, PickupSpell, PlaceAction, ClearCursor, GetCursorInfo = nil, nil, nil, nil, nil
  R._reset()
  -- Newer clients: C_SpellBook, rank from the item's subName or C_Spell.GetSpellSubtext.
  local ITEMS = { { name = "Fireball", spellID = 133, subName = "Rank 1" }, { name = "Fireball", spellID = 143, subName = "" },
                  { name = "Frost Armor", spellID = 168, subName = "Rank 1", isPassive = true } }
  C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #ITEMS } end,
    GetSpellBookItemInfo = function(i) return ITEMS[i] end }
  C_Spell = { GetSpellSubtext = function(id) return id == 143 and "Rank 2" or nil end }
  local book = R.Spellbook()
  assert(#book == 2 and book[1].rank == 1 and book[2].rank == 2, "C_SpellBook: ranks from subName or the spell's subtext; passives skipped")
  C_SpellBook, C_Spell = nil, nil
  print("spell ranks: best rank moves up, kept low ranks stay, waits for combat and cursor")
end

---------------------------------------------------------------- 3.8.0: new spells on the action bars
do
  -- Tab 1 General (professions, racials), tab 2 your class.
  local BOOK = { { "Cooking", 2550, "Apprentice", 1 }, { "Frostbolt", 116, "Rank 1", 2 }, { "Fireball", 133, "Rank 1", 2 } }
  local ACTIONS = { [1] = { "spell", 133 }, [2] = { "spell", 116 }, [4] = { "macro", 1 } }
  local NAMES = { [2550] = "Cooking", [116] = "Frostbolt", [205] = "Frostbolt", [133] = "Fireball", [1459] = "Arcane Intellect",
    [2136] = "Fire Blast", [118] = "Polymorph", [7302] = "Frost Armor", [3561] = "Teleport: Stormwind", [5143] = "Arcane Missiles",
    [168] = "Frost Armor", [71] = "Defensive Stance", [10] = "Blizzard" }
  local CURSOR
  local function tabs() local a, b = 0, 0; for _, e in ipairs(BOOK) do if e[4] == 1 then a = a + 1 else b = b + 1 end end; return a, b end
  table.sort(BOOK, function(x, y) return x[4] < y[4] end)
  GetNumSpellTabs = function() return 2 end
  GetSpellTabInfo = function(t) local a, b = tabs(); if t == 1 then return "General", "", 0, a end; return "Fire", "", a, b end
  GetSpellBookItemName = function(i) return BOOK[i][1], BOOK[i][3] end
  GetSpellBookItemInfo = function(i) return "SPELL", BOOK[i][2] end
  GetSpellInfo = function(id) return NAMES[id] end
  GetActionInfo = function(slot) local a = ACTIONS[slot]; if a then return a[1], a[2] end end
  PickupSpell = function(id) CURSOR = { "spell", id } end
  PlaceAction = function(slot) local old = ACTIONS[slot]; ACTIONS[slot] = CURSOR; CURSOR = old end
  ClearCursor = function() CURSOR = nil end
  GetCursorInfo = function() if CURSOR then return CURSOR[1], CURSOR[2] end end
  local function learn(name, id, rank, tab)
    BOOK[#BOOK + 1] = { name, id, rank, tab or 2 }
    table.sort(BOOK, function(x, y) return x[4] < y[4] end)
  end
  local R = ns.SpellRanks
  R._reset(); R.Check()
  -- A new spell goes on the first empty button of the main bar.
  learn("Arcane Intellect", 1459, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 1459, 2); fire("SPELLS_CHANGED")
  assert(ACTIONS[3] and ACTIONS[3][2] == 1459, "new spell: first empty button")
  assert(ACTIONS[4][1] == "macro" and CURSOR == nil, "the macro stays, nothing on the cursor")
  -- A new rank of something you have is not a new spell (and its button moves up instead).
  learn("Frostbolt", 205, "Rank 2")
  fire("LEARNED_SPELL_IN_TAB", 205, 2); fire("SPELLS_CHANGED")
  assert(ACTIONS[2][2] == 205 and not ACTIONS[5], "a new rank isn't a new button")
  -- Two at once (a trainer visit): next empty buttons, in spellbook order, skipping used ones.
  learn("Fire Blast", 2136, "Rank 1"); learn("Polymorph", 118, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 2136, 2); fire("LEARNED_SPELL_IN_TAB", 118, 2); fire("SPELLS_CHANGED")
  assert(ACTIONS[5][2] == 2136 and ACTIONS[6][2] == 118, "two new spells: the next two empty buttons")
  -- Professions and racials (General) stay off the bars.
  learn("First Aid", 3273, "Apprentice", 1); NAMES[3273] = "First Aid"
  fire("LEARNED_SPELL_IN_TAB", 3273, 1); fire("SPELLS_CHANGED")
  assert(not ACTIONS[7], "a profession isn't put on a bar")
  -- Already on a bar (you dragged it there first, any rank): left alone.
  ACTIONS[20] = { "spell", 7302 }
  learn("Frost Armor", 168, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 168, 2); fire("SPELLS_CHANGED")
  assert(not ACTIONS[7], "already on a bar: not added again")
  -- On the stance bar (stances, forms, auras): no button.
  GetNumShapeshiftForms = function() return 1 end
  GetShapeshiftFormInfo = function() return "icon", false, true, 71 end
  learn("Defensive Stance", 71, "")
  fire("LEARNED_SPELL_IN_TAB", 71, 2); fire("SPELLS_CHANGED")
  assert(not ACTIONS[7], "a stance stays on the stance bar")
  GetNumShapeshiftForms, GetShapeshiftFormInfo = nil, nil
  -- In combat: after the fight. Cursor busy: when it's free.
  local inCombat = true
  InCombatLockdown = function() return inCombat end
  learn("Teleport: Stormwind", 3561, "")
  fire("LEARNED_SPELL_IN_TAB", 3561, 2); fire("SPELLS_CHANGED")
  assert(not ACTIONS[7] and R._fresh(), "in combat: it waits")
  CURSOR = { "item", 6948 }
  inCombat = false; fire("PLAYER_REGEN_ENABLED")
  assert(not ACTIONS[7] and R._fresh(), "dragging something: still waiting")
  CURSOR = nil; fire("CURSOR_CHANGED")
  assert(ACTIONS[7] and ACTIONS[7][2] == 3561 and not R._fresh(), "after combat, cursor free: placed")
  InCombatLockdown = function() return false end
  -- Stance or form bar showing (a warrior's, a druid in cat form): the spell goes on that bar.
  GetBonusBarOffset = function() return 1 end
  learn("Arcane Missiles", 5143, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 5143, 2); fire("SPELLS_CHANGED")
  assert(ACTIONS[73] and ACTIONS[73][2] == 5143 and not ACTIONS[8], "bonus bar 1: slots 73-84")
  GetBonusBarOffset = nil
  -- Early spellbook updates after login (no "learned" from the client) aren't new spells; later ones are.
  R._reset(); R._login(T); R.Check()
  learn("Blizzard", 10, "Rank 1")
  fire("SPELLS_CHANGED")
  assert(not ACTIONS[8] and not R._fresh(), "spellbook filling in at login: nothing placed")
  R._login(T - 30); fire("SPELLS_CHANGED")
  assert(not ACTIONS[8] and not R._fresh(), "and not later either, once login has settled")
  NAMES[6143] = "Frost Ward"; learn("Frost Ward", 6143, "Rank 1")
  fire("SPELLS_CHANGED")
  assert(ACTIONS[8] and ACTIONS[8][2] == 6143, "well after login: a new spell, even without the event")
  -- The spellbook catching up (a slow load, a spec swap): several at once with no word from the client.
  for i, n in ipairs({ "Ice Block", "Cold Snap", "Ice Barrier", "Evocation" }) do NAMES[90000 + i] = n; learn(n, 90000 + i, "") end
  fire("SPELLS_CHANGED")
  assert(not ACTIONS[9] and not R._fresh(), "a burst of unannounced spells: none placed")
  -- Once only: a spell you took off the bar stays off when you relearn it (respec, spec swap).
  ACTIONS[8] = nil
  BOOK[#BOOK + 1] = nil
  for i = #BOOK, 1, -1 do if BOOK[i][2] == 6143 then table.remove(BOOK, i) end end
  fire("SPELLS_CHANGED")
  learn("Frost Ward", 6143, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 6143, 2); fire("SPELLS_CHANGED")
  assert(not ACTIONS[8], "relearned: not put back")
  assert(ns.char.spellsSeen["Frost Ward"], "remembered per character")
  -- Learned another rank while it waited for combat: the best rank goes on.
  InCombatLockdown = function() return true end
  NAMES[1463] = "Mana Shield"; NAMES[8494] = "Mana Shield"
  learn("Mana Shield", 1463, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 1463, 2); fire("SPELLS_CHANGED")
  learn("Mana Shield", 8494, "Rank 2")
  fire("LEARNED_SPELL_IN_TAB", 8494, 2); fire("SPELLS_CHANGED")
  InCombatLockdown = function() return false end; fire("PLAYER_REGEN_ENABLED")
  assert(ACTIONS[8] and ACTIONS[8][2] == 8494, "the rank you have now, not the one you had then")
  -- A full bar: says so. Extra bars you have shown are used before that.
  for slot = 1, 12 do ACTIONS[slot] = ACTIONS[slot] or { "macro", 2 } end
  -- An extra bar a bar add-on hid (shown, but not visible): not used.
  MultiBarBottomLeft = { IsShown = function() return true end, IsVisible = function() return false end }
  NAMES[2948] = "Scorch"; learn("Scorch", 2948, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 2948, 2); fire("SPELLS_CHANGED")
  assert(not ACTIONS[61], "hidden extra bar: not used")
  MultiBarBottomLeft = { IsShown = function() return true end, IsVisible = function() return true end }
  NAMES[1449] = "Arcane Explosion"; learn("Arcane Explosion", 1449, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 1449, 2); fire("SPELLS_CHANGED")
  assert(ACTIONS[61] and ACTIONS[61][2] == 1449, "main bar full: the bottom left bar you have shown")
  MultiBarBottomLeft = nil
  NAMES[543] = "Fire Ward"; learn("Fire Ward", 543, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 543, 2); fire("SPELLS_CHANGED")
  assert(not R._fresh(), "no room: dropped with a message")
  -- Setting off: nothing placed.
  ACTIONS[12] = nil
  ns.db.newSpells = false
  NAMES[122] = "Frost Nova"; learn("Frost Nova", 122, "Rank 1")
  fire("LEARNED_SPELL_IN_TAB", 122, 2); fire("SPELLS_CHANGED")
  assert(not ACTIONS[12], "setting off: left alone")
  ns.db.newSpells = true
  -- Passives in the old spellbook API are left out.
  IsPassiveSpell = function(i) return BOOK[i][2] == 543 end
  assert(#R.Spellbook() == #BOOK - 1, "old API: passives skipped")
  IsPassiveSpell = nil
  GetNumSpellTabs, GetSpellTabInfo, GetSpellBookItemName, GetSpellBookItemInfo, GetSpellInfo = nil, nil, nil, nil, nil
  GetActionInfo, PickupSpell, PlaceAction, ClearCursor, GetCursorInfo = nil, nil, nil, nil, nil
  R._reset()
  print("new spells: first empty button once per character, skips ranks/professions/stances/passives/ones on bars, waits for combat and cursor")
end

---------------------------------------------------------------- 3.8.0: retail-style UI and QoL
do
  local R = ns.SpellRanks
  local realKnown, realOnBars = R.Known, R.OnBars
  -- Trainer helper: new spells and ranks of spells you use are recommended; the rest waits.
  R.Known = function() return { ["Frostbolt"] = { rank = 2 }, ["Fire Ward"] = { rank = 1 } } end
  R.OnBars = function() return { ["Frostbolt"] = true } end
  local SERVICES = {
    { "Frostbolt", "Rank 3", "available", 900 }, { "Fire Ward", "Rank 2", "available", 1200 },
    { "Blizzard", "Rank 1", "available", 2000 }, { "Polymorph", "Rank 2", "unavailable", 3000 },
  }
  local bought, money = {}, 5000
  GetNumTrainerServices = function() return #SERVICES end
  GetTrainerServiceInfo = function(i) local v = SERVICES[i]; return v[1], v[2], v[3] end
  GetTrainerServiceCost = function(i) return SERVICES[i][4] end
  GetMoney = function() return money end
  BuyTrainerService = function(i)
    local v = table.remove(SERVICES, i); bought[#bought + 1] = v[1] .. " " .. v[2]; money = money - v[4]
  end
  local Tr = ns.Trainer
  local rec, later = Tr.Sort(Tr.Available())
  assert(#rec == 2 and rec[1].name == "Blizzard" and rec[2].name == "Frostbolt", "new spells first, then ranks you use")
  assert(#later == 1 and later[1].name == "Fire Ward", "a rank of a spell not on your bars waits")
  assert(#Tr.Affordable(rec, 2500) == 1, "short on gold: what it covers")
  -- Timers wait here, as they do in the game (one purchase per trainer answer).
  local timers, realAfter = {}, C_Timer.After
  C_Timer.After = function(_, f) timers[#timers + 1] = f end
  local function flush() local t = timers; timers = {}; for _, f in ipairs(t) do f() end end
  fire("TRAINER_SHOW")
  local panel = Tr.Panel()
  assert(panel and panel._shown and panel.line._text:find("Recommended: 2"), "the panel shows beside the trainer")
  panel.rec._scripts.OnClick(panel.rec)
  assert(#bought == 1, "one purchase at a time")
  fire("TRAINER_UPDATE"); flush()
  assert(#bought == 2 and bought[1] == "Blizzard Rank 1" and bought[2] == "Frostbolt Rank 3", "the next after the trainer answers")
  fire("TRAINER_UPDATE"); flush()
  assert(not Tr.Busy() and #bought == 2, "done, and the rank left for later wasn't bought")
  -- A trainer that never answers: it carries on after a moment.
  SERVICES[#SERVICES + 1] = { "Frost Nova", "Rank 1", "available", 100 }
  SERVICES[#SERVICES + 1] = { "Scorch", "Rank 1", "available", 100 }
  panel.rec._scripts.OnClick(panel.rec)
  assert(#bought == 3, "first one")
  flush(); assert(#bought == 4, "no answer: the next anyway")
  flush(); assert(not Tr.Busy(), "done")
  C_Timer.After = realAfter
  ns.db.trainerHelper = false; ns.Fire("SettingsChanged")
  assert(not panel._shown, "setting off: no panel")
  ns.db.trainerHelper = true; Tr.Update(); assert(panel._shown, "and back")
  C_TooltipInfo = { GetUnit = function() return { lines = { { leftText = "Ilyenia" }, { leftText = "Weapon Master" } } } end }
  Tr.Update(); assert(not panel._shown, "not for a weapon master (same window)")
  C_TooltipInfo.GetUnit = function() return { lines = { { leftText = "Jennea" }, { leftText = ns.player.class:sub(1, 1) .. ns.player.class:sub(2):lower() .. " Trainer" } } } end
  local realUC = UnitClass
  UnitClass = function() return ns.player.class:sub(1, 1) .. ns.player.class:sub(2):lower(), ns.player.class end
  Tr.Update(); assert(panel._shown, "your class trainer")
  UnitClass, C_TooltipInfo = realUC, nil
  IsTradeskillTrainer = function() return true end; Tr.Update()
  assert(not panel._shown, "not for profession trainers")
  IsTradeskillTrainer = nil
  fire("TRAINER_CLOSED"); assert(not panel._shown, "closes with the trainer")
  GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost, BuyTrainerService = nil, nil, nil, nil
  R.Known, R.OnBars = realKnown, realOnBars
  print("trainer: recommends new spells and ranks you use, buys one at a time")

  -- Nameplate quest marks.
  local Q = ns.QuestMap
  local realNpc, realMob = Q.NpcLines, Q.MobLines
  local PLATES = { nameplate1 = mock("plate1"), nameplate2 = mock("plate2") }
  C_NamePlate = { GetNamePlateForUnit = function(u) return PLATES[u] end,
    GetNamePlates = function() return { PLATES.nameplate1, PLATES.nameplate2 } end }
  rawset(PLATES.nameplate1, "namePlateUnitToken", "nameplate1"); rawset(PLATES.nameplate2, "namePlateUnitToken", "nameplate2")
  local names = { nameplate1 = "Hexed Troll", nameplate2 = "Rabbit" }
  local realUnitName, realGUID = UnitName, UnitGUID
  UnitName = function(u) return names[u] or realUnitName(u) end
  UnitGUID = function(u) return names[u] and ("Creature-0-1-2-3-" .. (u == "nameplate1" and 7001 or 721) .. "-0000") or nil end
  Q.NpcLines = function(guid) if guid and guid:find("7001") then return { { title = "Trollbane", objectives = { { name = "Hexed Troll", have = 3, need = 8 } } } } end end
  Q.MobLines = function() return nil end
  ns.Plates._forget()
  assert(ns.Plates.Update("nameplate1"), "a quest mob gets a mark")
  assert(not ns.Plates.Update("nameplate2"), "other mobs don't")
  assert(ns.Plates.Text(Q.NpcLines("7001")) == "3/8", "with the count")
  ns.db.questPlates = false; assert(not ns.Plates.Update("nameplate1"), "setting off"); ns.db.questPlates = true
  print("nameplates: quest mobs marked with their count")

  -- 3.9.1: the game can hide what a mob is (a "secret" GUID or name). type() still says "string",
  -- but reading it, comparing it or using it as a table key is an error for add-ons.
  local SECRETS, realType = {}, type
  local function secret()
    local function no() error("attempt to use a secret value", 2) end
    local s = setmetatable({}, { __index = no, __newindex = no, __call = no, __lt = no, __le = no, __eq = no })
    SECRETS[s] = "string"
    return s
  end
  type = function(v) return SECRETS[v] or realType(v) end
  issecretvalue = function(v) return SECRETS[v] ~= nil end
  local _, memo = debug.getupvalue(ns.Plates._forget, 1)
  assert(realType(memo) == "table", "the nameplate memo")
  local function noSecretKeys() for k in pairs(memo) do assert(not SECRETS[k], "a secret as a table key") end end
  local openName, openGUID, stubNpc, stubMob = UnitName, UnitGUID, Q.NpcLines, Q.MobLines
  local function hide(guid, name)
    UnitGUID = guid and function() return secret() end or openGUID
    UnitName = name and function() return secret() end or openName
  end
  for _, a in ipairs({ { true, true }, { true, false }, { false, true } }) do
    -- With the real lookups: no errors, and no guesses.
    Q.NpcLines, Q.MobLines = realNpc, realMob
    hide(a[1], a[2]); ns.Plates._forget()
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate2"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assert(not ns.Plates.Update("nameplate2"), "a hidden mob: no mark")
    noSecretKeys()
    assert(ns.Spawns.NpcID(secret()) == nil and realNpc(secret()) == nil and realMob(secret()) == nil, "nothing to say about a secret")
  end
  Q.NpcLines, Q.MobLines = stubNpc, stubMob
  -- Seen first, hidden when the fight starts: the mark stays, and the count still moves.
  hide(false, false); ns.Plates._forget()
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  assert(ns.Plates.Update("nameplate1"), "marked while the game says what it is")
  hide(true, true); fire("UNIT_FLAGS", "nameplate1")
  assert(ns.Plates.Update("nameplate1"), "still marked in the fight")
  ns.Plates._forget(); assert(ns.Plates.Update("nameplate1"), "and after the quest log changed")
  -- A hidden name (and no QuestieDB to go by the ID) isn't remembered as "counts for nothing".
  Q.NpcLines = function() return nil end
  Q.MobLines = function(n) return n == "Hexed Troll" and stubNpc("7001") or nil end
  hide(false, true); ns.Plates._forget()
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  assert(not ns.Plates.Update("nameplate1"), "only an ID, and nothing to look it up in")
  hide(false, false); assert(ns.Plates.Update("nameplate1"), "marked once the name is known")
  Q.NpcLines, Q.MobLines = stubNpc, stubMob; ns.Plates._forget(); hide(true, true)
  -- The nameplate goes to another mob the game hides: not the last one's mark.
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  assert(not ns.Plates.Update("nameplate1"), "a new hidden mob doesn't get the last one's mark")
  -- Out of combat the game tells again.
  local realUpdate, again = ns.Plates.Update, {}
  ns.Plates.Update = function(u) again[u] = realUpdate(u) return again[u] end
  hide(false, false); fire("PLAYER_REGEN_ENABLED")
  ns.Plates.Update = realUpdate
  assert(again.nameplate1, "looked at again after the fight")
  noSecretKeys()
  -- Mob tooltips: a hidden name or tooltip line doesn't cost the lines the GUID gives.
  local function tooltip(unit)
    local t = { lines = {} }
    function t:GetUnit() return "?", unit end
    function t:GetName() return "HarnessTip" end
    function t:NumLines() return 2 end
    function t:AddLine(x) self.lines[#self.lines + 1] = x end
    function t:Show() end
    return t
  end
  HarnessTipTextLeft2 = { GetText = function() return secret() end }
  hide(false, true); local tt = tooltip("nameplate1"); Q._tooltip(tt)
  assert(tt.lines[1] == "Trollbane" and tt.lines[2]:find("3/8", 1, true), "tooltip lines from the GUID")
  hide(true, true); Q.NpcLines, Q.MobLines = realNpc, realMob
  tt = tooltip("nameplate1"); Q._tooltip(tt); assert(#tt.lines == 0, "all hidden: no lines, no error")
  tt = tooltip(secret()); Q._tooltip(tt); assert(#tt.lines == 0, "a hidden unit too")
  HarnessTipTextLeft2, type, issecretvalue = nil, realType, nil
  Q.NpcLines, Q.MobLines, UnitName, UnitGUID, C_NamePlate = realNpc, realMob, realUnitName, realGUID, nil
  print("secret values: hidden mobs cause no errors, known ones keep their mark")

  -- Town services: nearest vendor from QuestieDB, bag and repair heads-ups.
  local V = ns.Services
  local mine = ns.player.faction == "Alliance" and "A" or "H"
  local theirs = mine == "A" and "H" or "A"
  local NPCS = {
    [501] = { "Far Vendor", 128, mine, { [1] = { { 90, 90 } } } },
    [502] = { "Near Vendor", 128 + 4096, "AH", { [1] = { { 42, 50 } } } },
    [503] = { "Enemy Vendor", 128, theirs, { [1] = { { 41, 50 } } } },
    [504] = { "Garrick", 16, mine, { [1] = { { 45, 50 } } }, "Warrior Trainer" },
    [505] = { "Brewer", 16, mine, { [1] = { { 41, 51 } } }, "Cooking Trainer" },
  }
  local function field(i) return function(id) return NPCS[id] and NPCS[id][i] end end
  GetLibQuestieDB = function() return {
    Quest = {}, Item = {}, Object = {},
    Npc = { GetAllIds = function() return { 501, 502, 503, 504, 505 } end, name = field(1), npcFlags = field(2),
            friendlyToFaction = field(3), spawns = field(4), subName = field(5) },
    Enum = { npcFlags = { VENDOR = 128, REPAIR = 4096, INNKEEPER = 65536, TRAINER = 16, FLIGHT_MASTER = 8192 } },
    Support = { Get = function(m) if m == "ZoneDB" then return { private = { areaIdToUiMapId = "return { [1] = 1411 }" } } end end },
  } end
  ns.Spawns._reset(); V._reset()
  PLAYER_POS = { 1411, 0.40, 0.50 }
  local realUnitClass = UnitClass
  UnitClass = function() return "Warrior", "WARRIOR" end
  InCombatLockdown = function() return true end
  assert(not V.Build() and V.Status() == "building", "in a fight: waits")
  InCombatLockdown = function() return false end
  V._reset()
  local invalidated = false
  local realLib = GetLibQuestieDB
  GetLibQuestieDB = function() local l = realLib(); l.Npc.InvalidateCache = function() invalidated = true end; return l end
  ns.Spawns._reset()
  assert(V.Build(), "built in one go for a few NPCs")
  assert(invalidated, "and QuestieDB's decoded rows are let go")
  local e, d = V.Nearest("vendor")
  assert(e and e.name == "Near Vendor" and d == 20, "nearest friendly vendor: " .. tostring(e and e.name))
  local t = V.Nearest("trainer")
  assert(t and t.name == "Garrick", "your class trainer, not the cooking one")
  assert(V.Point("repair", true) and ns.Waypoints.Target().label == "Near Vendor", "the arrow points at it")
  local FREE = { 1, 0, 0, 0, 0 }
  C_Container = C_Container or {}
  local realFree = C_Container.GetContainerNumFreeSlots
  C_Container.GetContainerNumFreeSlots = function(bag) return FREE[bag + 1], 0 end
  local hu = V.HeadsUp()
  assert(hu and hu.text:find("Bags: 1 free") and hu.text:find("Near Vendor"), "bags nearly full: the nearest vendor")
  hu.onRightClick(); assert(not V.HeadsUp(), "right-click snoozes it")
  FREE[1] = 10; V.HeadsUp(); FREE[1] = 1; assert(V.HeadsUp(), "and it comes back once you had room again")
  FREE[1] = 10
  local realDur = GetInventoryItemDurability
  GetInventoryItemDurability = function(slot) if slot == 5 then return 10, 100 end end
  hu = V.HeadsUp()
  assert(hu and hu.text:find("Gear at 10%%") and hu.button == "Map", "worn gear: repair")
  GetInventoryItemDurability = realDur
  C_Container.GetContainerNumFreeSlots = realFree
  ns.db.townServices = false; assert(not V.HeadsUp(), "setting off"); ns.db.townServices = true
  GetLibQuestieDB, UnitClass = nil, realUnitClass
  ns.Spawns._reset(); V._reset(); PLAYER_POS = nil
  print("services: nearest friendly vendor/trainer, bag and repair heads-ups")

  -- Turn-in XP on the XP bar.
  MainMenuExpBar = mock("MainMenuExpBar")
  local realXP, realMax = UnitXP, UnitXPMax
  UnitXP = function() return 400 end; UnitXPMax = function() return 1000 end
  local realQXP = ns.QUEST_XP
  ns.QUEST_XP = { [9101] = { ns.player.level, 300 }, [9102] = { ns.player.level - 9, 1000 } }
  local realIDs, realComplete = ns.logIDs, ns.logComplete
  ns.logIDs = { [9101] = "Ready One", [9102] = "Old One", [9103] = "Not Ready" }
  ns.logComplete = { [9101] = true, [9102] = true }
  local total, n = ns.ReadyXP()
  assert(n == 2 and total == 300 + 200, "ready XP, scaled for a quest 9 levels below you: " .. total)
  local from, to = ns.XPBar.Span()
  assert(from == 0.4 and math.abs(to - 0.9) < 1e-9, "band from 40% to 90%")
  ns.XPBar.Update(); assert(ns.XPBar.Shown(), "shown on the bar")
  ns.db.turninXP = false; ns.XPBar.Update(); assert(not ns.XPBar.Shown(), "setting off"); ns.db.turninXP = true
  ns.logIDs, ns.logComplete, ns.QUEST_XP, UnitXP, UnitXPMax = realIDs, realComplete, realQXP, realXP, realMax
  MainMenuExpBar = nil
  -- The modern interface: the XP bar is one of the status-tracking bars (not the reputation one).
  local rep, xpb = mock("RepBar"), mock("ExpBar")
  rawset(xpb, "ExhaustionTick", mock("tick")); rawset(xpb, "StatusBar", mock("ExpStatusBar"))
  MainStatusTrackingBarContainer = { bars = { [1] = rep, [4] = xpb } }
  ns.logIDs, ns.logComplete, ns.QUEST_XP = { [9101] = "Ready One" }, { [9101] = true }, { [9101] = { ns.player.level, 300 } }
  UnitXP = function() return 400 end; UnitXPMax = function() return 1000 end
  ns.XPBar.Update()
  assert(ns.XPBar.Shown(), "on the modern XP bar")
  ns.logIDs, ns.logComplete, ns.QUEST_XP, UnitXP, UnitXPMax = realIDs, realComplete, realQXP, realXP, realMax
  ns.XPBar.Update(); MainStatusTrackingBarContainer = nil
  print("xp bar: ready turn-in XP band")

  -- New-spell toast and glow.
  ActionButton7 = mock("ActionButton7"); rawset(ActionButton7, "action", 7)
  local later, realAfter2 = {}, C_Timer.After
  C_Timer.After = function(_, f) later[#later + 1] = f end
  ns.Fire("SpellsPlaced", { { name = "Blizzard", id = 10, slot = 7 } })
  assert(ns.SpellToast.Shown() and ns.SpellToast.Glowing("Blizzard"), "toast and glow")
  for _, f in ipairs(later) do f() end
  C_Timer.After = realAfter2
  assert(not ns.SpellToast.Shown() and ns.SpellToast.Glowing("Blizzard"), "the toast goes after a few seconds; the glow stays")
  local realGAI, realGSI0 = GetActionInfo, GetSpellInfo
  GetActionInfo = function(slot) if slot == 7 then return "spell", 10 end end
  GetSpellInfo = function(id) return id == 10 and "Blizzard" or nil end
  fire("ACTIONBAR_SLOT_CHANGED", 7)
  assert(ns.SpellToast.Glowing("Blizzard"), "the game saying the slot changed for the placement itself keeps it")
  GetActionInfo, GetSpellInfo = realGAI, realGSI0
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 10)
  local realGSI = GetSpellInfo
  GetSpellInfo = function(id) return id == 10 and "Blizzard" or nil end
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 10)
  assert(not ns.SpellToast.Glowing("Blizzard"), "casting it ends the glow")
  GetSpellInfo = realGSI; ActionButton7 = nil
  print("spell toast: card and glow until cast")

  -- Fast loot, talk options, interact key.
  local looted = {}
  GetNumLootItems = function() return 3 end
  LootSlot = function(i) looted[#looted + 1] = i end
  GetCVarBool = function(n) return n == "autoLootDefault" end
  T = T + 1
  assert(ns.FastLoot() == 3 and looted[1] == 3, "everything at once, last slot first")
  GetCVarBool = function() return false end; T = T + 1
  assert(ns.FastLoot() == 0, "not without auto loot")
  GetCVarBool = function(n) return n == "autoLootDefault" end; T = T + 1
  local realFS = ns.Services.FreeSlots
  ns.Services.FreeSlots = function() return 0 end
  assert(ns.FastLoot() == 0, "bags full: the loot window takes over")
  ns.Services.FreeSlots = realFS
  GetNumLootItems, LootSlot, GetCVarBool = nil, nil, nil
  local picked
  C_GossipInfo = { GetNumAvailableQuests = function() return 0 end, GetNumActiveQuests = function() return 0 end,
    GetOptions = function() return { { name = "Show me where I can fly.", icon = 132057, gossipOptionID = 77 } } end,
    SelectOption = function(id) picked = id end }
  assert(ns.AutoGossip() == "taxi" and picked == 77, "flight master: straight to the map")
  picked = nil
  C_GossipInfo.GetOptions = function() return { { name = "Make this inn your home.", icon = 132052, gossipOptionID = 5 },
    { name = "Let me browse your goods.", icon = 132060, gossipOptionID = 6 } } end
  assert(ns.AutoGossip() == nil and picked == nil, "innkeeper: not unless the guide says to set your hearth")
  C_GossipInfo.GetNumAvailableQuests = function() return 1 end
  C_GossipInfo.GetOptions = function() return { { icon = 132057, gossipOptionID = 77 } } end
  assert(ns.AutoGossip() == nil, "quests to see: no skipping")
  C_GossipInfo = nil
  local CV = { SoftTargetInteract = "0" }
  C_CVar = { GetCVar = function(n) return CV[n] end, SetCVar = function(n, v) CV[n] = v end }
  ns.db.softInteract = true; ns.ApplyInteract()
  assert(CV.SoftTargetInteract == "3", "interact key on")
  CV.SoftTargetInteract = "2"; ns.ApplyInteract()
  assert(CV.SoftTargetInteract == "2", "changed in the game's options afterwards: left alone")
  ns.db.softInteract = false; ns.ApplyInteract()
  assert(CV.SoftTargetInteract == "0" and ns.db.softInteractPrev == nil, "off: put back")
  C_CVar = nil
  assert(not ns.InteractSupported(), "a client without it says so")
  print("qol: fast loot, talk options, interact key")

  -- Upgrade arrows on bag items.
  local G = ns.Gear
  local realUp = G.Upgrade
  G.Upgrade = function(link) return link == "item:good" and 12 or (link == "item:meh" and 1) or nil end
  local realLink = C_Container.GetContainerItemLink
  C_Container.GetContainerItemLink = function(bag, slot) return slot == 1 and "item:good" or "item:meh" end
  ns.db.gearAdvisor = true
  local b1, b2 = mock("b1"), mock("b2")
  rawset(b1, "GetID", function() return 1 end); rawset(b2, "GetID", function() return 2 end)
  ContainerFrame1 = mock("ContainerFrame1"); rawset(ContainerFrame1, "Items", { b1, b2 })
  rawset(ContainerFrame1, "GetID", function() return 0 end)
  G.RefreshBagArrows()
  assert(rawget(b1, "cgUpgrade") and b1.cgUpgrade._shown and not rawget(b2, "cgUpgrade"), "arrow on the upgrade only")
  ns.db.bagArrows = false; ns.Fire("SettingsChanged")
  assert(not b1.cgUpgrade._shown, "setting off: gone")
  ns.db.bagArrows = true
  G.Upgrade, C_Container.GetContainerItemLink, ContainerFrame1 = realUp, realLink, nil
  print("bag arrows: green arrow on upgrades")

  -- The tracker's Learn button for the next talent.
  local realPending, realUnspent = ns.PendingTalent, ns.UnspentTalentPoints
  local info = { tab = 2, index = 5, rank = 0, maxRank = 5 }
  ns.PendingTalent = function() return 10, { "Improved Fireball", 1, "Fire" }, info, true end
  ns.UnspentTalentPoints = function() return 1 end
  local learned
  LearnTalent = function(tab, i) learned = { tab, i } end
  local realScan, realSource, realTraits, realClassTalents = ns.ScanTalents, ns.talentSource, C_Traits, C_ClassTalents
  ns.talentSource, C_Traits, C_ClassTalents = "GetTalentInfo", nil, nil -- the classic way first
  ns.ScanTalents = function() ns.talents.byName["Improved Fireball"] = { rank = 1, maxRank = 5 } end
  assert(ns.CanLearnTalent(), "a point and a pick for a level you have")
  assert(ns.LearnPlannedTalent() and learned[1] == 2 and learned[2] == 5, "learns tab 2, talent 5")
  ns.PendingTalent = function() return 11, { "Improved Fireball", 2, "Fire" }, info, false end
  assert(not ns.CanLearnTalent(), "not next level's pick")
  LearnTalent = nil; assert(not ns.CanLearnTalent(), "no LearnTalent in this client: the Talents button stays")
  -- Modern talent trees: the exact node, staged then applied. LearnTalent isn't used for them.
  ns.talentSource = "C_Traits"
  LearnTalent = function() error("LearnTalent must not be used with trait trees") end
  ns.PendingTalent = function() return 10, { "Improved Fireball", 1, "Fire" }, info, true end
  assert(not ns.CanLearnTalent(), "trait tree, no node known: no Learn")
  info.node, info.entry, info.config, info.tree = 9001, 9101, 77, 5
  local staged, committed
  C_Traits = { PurchaseRank = function(c, n) staged = { c, n }; return true end, GetNodeInfo = function() return { type = 0 } end }
  C_ClassTalents = { CommitConfig = function(c) committed = c; return true end }
  ns.talents.byName["Improved Fireball"] = nil
  assert(ns.CanLearnTalent() and ns.LearnPlannedTalent(), "trait tree: Learn")
  assert(staged[1] == 77 and staged[2] == 9001 and committed == 77, "the plan's node, then applied")
  C_Traits.PurchaseRank = function() return false end; committed = nil
  ns.talents.byName["Improved Fireball"] = nil
  ns.ScanTalents = function() end
  ns.LearnPlannedTalent()
  assert(committed == nil, "can't stage it: nothing applied")
  C_Traits, C_ClassTalents, LearnTalent, ns.talentSource = realTraits, realClassTalents, nil, realSource
  ns.PendingTalent, ns.UnspentTalentPoints, ns.ScanTalents = realPending, realUnspent, realScan
  ns.talents.byName["Improved Fireball"] = nil
  print("talents: Learn button for the next planned talent")
end

-- /cguide perf: times what runs and reports it.
SlashCmdList.COFFEYGUIDE("perf 30")
assert(ns.perfState.on, "measuring")
fire("QUEST_LOG_UPDATE"); ns.Fire("Refresh"); ns.QuestMap.Update(true)
SlashCmdList.COFFEYGUIDE("perf stop")
assert(not ns.perfState.on and ns.db.perfReport and #ns.db.perfReport.lines > 3, "a report")
local sawRefresh = false
for _, l in ipairs(ns.db.perfReport.lines) do if l:find("Refresh >") then sawRefresh = true end end
assert(sawRefresh, "Refresh listeners are named in the report")
print("perf: " .. #ns.db.perfReport.lines .. " report lines")

---------------------------------------------------------------- 3.8.1: quests that may not be offered
-- A maybe = true quest never holds the tracker while it's untouched, and works as usual once taken.
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; fire("QUEST_LOG_UPDATE")
do
  local count, savedPlan = 0, ns.char.plan
  for _, st in ipairs(ns.route) do
    for _, s in ipairs(ns.PlanFor(st) or {}) do
      if s.maybe then
        count = count + 1
        assert(s.act == "accept", "maybe goes on the accept row: " .. s.quest[1])
        local id = s.quest[2]
        ns.char.plan = { [st.id] = {} }
        for _, o in ipairs(ns.PlanFor(st)) do
          if not (o.quest and o.quest[2] == id) then ns.char.plan[st.id][o._i] = true end
        end
        ns.Invalidate()
        local _, first, _, _, waiting = ns.PlanProgress(st)
        assert(first == nil, "a quest that isn't offered doesn't hold the plan: " .. s.quest[1])
        assert(waiting[s._pos] == "if it's offered", "the row says why")
        questLog = { { s.quest[1], id } }; fire("QUEST_LOG_UPDATE"); ns.Invalidate()
        local plan, f2 = ns.PlanProgress(st)
        assert(f2 and plan[f2].quest and plan[f2].quest[2] == id and plan[f2].act ~= "accept",
          "once taken, its next row comes up: " .. s.quest[1])
        questLog = {}; fire("QUEST_LOG_UPDATE")
      end
    end
  end
  ns.char.plan = savedPlan; ns.Invalidate()
  print("maybe quests: " .. count)
end

---------------------------------------------------------------- 3.9.2: Blackthorne Blackout's prerequisites
-- The Summit of Eternity quests come up in an order the game allows, and ticks saved before the
-- rows moved stay with their rows.
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; fire("QUEST_LOG_UPDATE")
do
  local hyjal
  for _, st in ipairs(ns.route) do if st.id == "h_mount_hyjal" then hyjal = st end end
  if hyjal then
    local NEEDS = { [93407] = {}, [92533] = {}, [93127] = { 93407 }, [93422] = { 92533, 93127 } }
    local savedPlan, savedSig, saved = ns.char.plan, ns.char.planSig, P.level
    P.level = 60; ns.player.level = 60
    ns.char.plan = { h_mount_hyjal = {} }
    for _, s in ipairs(ns.PlanFor(hyjal)) do
      if not (s.quest and NEEDS[s.quest[2]]) then ns.char.plan.h_mount_hyjal[s._i] = true end
    end
    local taken, turnedIn, inLog = 0, 0, {}
    for _ = 1, 40 do
      ns.Invalidate()
      local plan, first = ns.PlanProgress(hyjal)
      if not first then break end
      local s = plan[first]; local id = s.quest[2]
      if s.act == "accept" then
        for _, need in ipairs(NEEDS[id]) do assert(completed[need], s.quest[1] .. " comes up before its giver offers it") end
        inLog[id] = { s.quest[1], id }; taken = taken + 1
      elseif s.act == "turnin" then
        assert(inLog[id], "turned in without being taken: " .. s.quest[1])
        inLog[id] = nil; completed[id] = true; QNAMES[id] = s.quest[1]; turnedIn = turnedIn + 1
      else
        assert(inLog[id], "worked on without being taken: " .. s.quest[1])
        inLog[id][3] = true; ns.char.plan.h_mount_hyjal[s._i] = true
      end
      questLog = {}
      for _, q in pairs(inLog) do questLog[#questLog + 1] = q end
      if s.act == "turnin" then fire("QUEST_TURNED_IN", id) end
      fire("QUEST_LOG_UPDATE")
    end
    assert(taken == 4 and turnedIn == 4, ("all four quests done: %d taken, %d turned in"):format(taken, turnedIn))

    -- 3.9.1's layout: every saved row lands on the same quest row, none on top of another.
    local old, rows = {}, ns.PLANS.h_mount_hyjal
    for i = 1, 131 do old[i] = i end
    ns.char.plan = { h_mount_hyjal = old }; ns.char.planSig = { h_mount_hyjal = 831718364 }
    ns.CheckPlanLayouts()
    local moved, seen, n = ns.char.plan.h_mount_hyjal, {}, 0
    for _, was in pairs(moved) do assert(not seen[was], "two rows for one tick"); seen[was] = true; n = n + 1 end
    assert(n == 131, "no tick lost: " .. n)
    for i, s in ipairs(rows) do
      assert((moved[i] == nil) == ((s.quest and s.quest[2]) == 92533), "only the new quest starts unticked: row " .. i)
    end
    local function at(act, id) for i, s in ipairs(rows) do if s.act == act and s.quest and s.quest[2] == id then return moved[i] end end end
    assert(at("accept", 93127) == 115 and at("accept", 93422) == 117 and at("collect", 93422) == 120
      and at("turnin", 92017) == 126 and at("turnin", 93422) == 127, "the moved rows keep their own ticks")

    ns.char.plan, ns.char.planSig, P.level, ns.player.level = savedPlan, savedSig, saved, saved
    completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; fire("QUEST_LOG_UPDATE"); ns.Invalidate()
    print("hyjal: quests come up in order, saved ticks move with their rows")
  end
end

---------------------------------------------------------------- 3.9.0
completed = {}; ns.completed = {}; wipe(ns.completedNames); questLog = {}; fire("QUEST_LOG_UPDATE")
do
  -- The bag-upgrade popup: equips the item where it is now, and goes when you put it on yourself.
  local G = ns.Gear
  local realUp, realLink, realUse, realSlots = G.Upgrade, C_Container.GetContainerItemLink, C_Container.UseContainerItem, C_Container.GetContainerNumSlots
  local bag, usedSlot, worth = { "item:5001::::::::12", nil, nil }, nil, 20
  C_Container.GetContainerNumSlots = function(b) return b == 0 and 3 or 0 end
  C_Container.GetContainerItemLink = function(b, s) return b == 0 and bag[s] or nil end
  C_Container.UseContainerItem = function(_, s) usedSlot = s end
  G.Upgrade = function(l) return l and l:find("item:5001") and worth or nil end
  fire("PLAYER_EQUIPMENT_CHANGED")
  local pop = _G.CoffeyGuideUpgrade
  assert(pop and pop._shown and pop.slot == 1, "popup for the upgrade in slot 1")
  bag[1], bag[3] = "item:4000", "item:5001::::::::13" -- moved, and you gained a level
  G.EquipPopup()
  assert(usedSlot == 3 and not pop._shown, "equips the item from the slot it's in now")
  usedSlot = nil; bag = { "item:5001" }; fire("PLAYER_EQUIPMENT_CHANGED"); assert(pop._shown, "shown again")
  bag[1] = "item:4000"; G.EquipPopup()
  assert(usedSlot == nil and not pop._shown, "you wear it already: nothing is swapped back")
  bag[1] = "item:5001"; fire("PLAYER_EQUIPMENT_CHANGED"); assert(pop._shown, "shown for the next checks")
  MerchantFrame = mock("MerchantFrame"); G.EquipPopup()
  assert(usedSlot == nil and pop._shown, "at a vendor, using the item would sell it: not then"); MerchantFrame = nil
  bag[1] = "item:4000"; G.CheckPopup(); assert(not pop._shown, "gone from the bags: the popup goes too")
  G.Upgrade, C_Container.GetContainerItemLink, C_Container.UseContainerItem, C_Container.GetContainerNumSlots = realUp, realLink, realUse, realSlots
  print("upgrade popup: follows the item, never swaps the old one back")

  -- One NPC, several quests: one pin, gold when any is ready.
  local Q = ns.QuestMap
  local function sp(kind, id, x, npc, o) local r = { kind = kind, id = id, map = 1, x = x, y = 0.5, npc = npc, key = kind .. ":" .. id }; for k, v in pairs(o or {}) do r[k] = v end; return r end
  local m = Q.Merge({ sp("turnin", 1, 0.5, "Ann", { grey = true }), sp("turnin", 2, 0.505, "Ann", { ready = true }), sp("accept", 3, 0.5, "Ann"),
    sp("turnin", 4, 0.505, "Bob", { grey = true }), sp("area", 5, 0.5) })
  assert(#m == 3, "Ann's three quests share a pin; Bob and the area have their own: " .. #m)
  assert(m[1].id == 2 and m[1].ready and #m[1].others == 2 and m[1].others[1].id == 3, "the ready one on top, then the !")
  print("map pins: one per NPC, gold when anything is ready")

  -- Escort quests are left to you, and don't hold up the NPC's others.
  local took, said, realPrint = 0, 0, ns.Print
  local realAccept, realID, realText, realTitle = AcceptQuest, GetQuestID, GetObjectiveText, GetTitleText
  AcceptQuest = function() took = took + 1 end
  GetObjectiveText = function() return "Kill 8 wolves." end
  GetTitleText = function() return "A Title" end
  ns.Print = function() said = said + 1 end
  local wasAuto = ns.db.autoAccept; ns.db.autoAccept = true
  GetQuestID = function() return 435 end; fire("QUEST_DETAIL"); fire("QUEST_DETAIL")
  assert(took == 0 and said == 1, "an escort isn't accepted for you; said once")
  assert(ns.PickAvailable({ { 435, "Escorting Erland" } }) == nil, "not opened again right away")
  assert(ns.PickAvailable({ { 863, "The Escape" }, { 10, "Plain" } }) == 2, "the others first")
  assert(ns.PickAvailable({ { 863, "The Escape" } }) == 1, "then the escort, for you to read")
  GetQuestID = function() return 10 end; GetTitleText = function() return "Plain" end; fire("QUEST_DETAIL")
  assert(took == 1, "any other quest: accepted")
  GetObjectiveText = function() return "Escort Someone to safety." end; fire("QUEST_DETAIL"); assert(took == 1, "known by its text too")
  GetObjectiveText = function() return "Bring the escorted... no" end; assert(not ns.IsEscort(11, GetObjectiveText()), "whole word only")
  ns.db.escortAsk = false; GetQuestID = function() return 435 end; fire("QUEST_DETAIL"); assert(took == 2, "option off: accepted"); ns.db.escortAsk = true
  ns.db.autoAccept, ns.Print = wasAuto, realPrint
  AcceptQuest, GetQuestID, GetObjectiveText, GetTitleText = realAccept, realID, realText, realTitle
  print("auto-accept: escorts are left to you")

  -- Bankers.
  local picked
  local opts = { { icon = 132050, gossipOptionID = 9 } }
  C_GossipInfo = { GetOptions = function() return opts end, SelectOption = function(id) picked = id end }
  assert(ns.AutoGossip() == "banker" and picked == 9, "a banker: straight to the bank")
  opts = { { icon = 132053, gossipOptionID = 1 }, { icon = 132050, gossipOptionID = 8 } }
  assert(ns.AutoGossip() == "banker" and picked == 8, "also when the banker has more to say")
  opts = { { icon = 132050, gossipOptionID = 1 }, { icon = 132050, gossipOptionID = 2 } }; picked = nil
  assert(ns.AutoGossip() == nil and picked == nil, "two banks: yours to choose")
  C_GossipInfo = nil

  -- The game's own quest icons: off, back as it was, not in combat; another character's setting too.
  local CV, combat = { questPOI = "1" }, true
  local realCombat = InCombatLockdown
  C_CVar = { GetCVar = function(n) return CV[n] end, SetCVar = function(n, v) CV[n] = v end }
  InCombatLockdown = function() return combat end
  ns.db.hideGamePOI = true; ns.ApplyGamePOI(); assert(CV.questPOI == "1", "not in combat")
  combat = false; fire("PLAYER_REGEN_ENABLED"); assert(CV.questPOI == "0", "after combat")
  ns.char.poiHidden, ns.char.poiPrev = nil, nil; ns.ApplyGamePOI() -- a second character, the game's setting shared
  ns.db.hideGamePOI = false; ns.ApplyGamePOI(); assert(CV.questPOI == "1" and not ns.char.poiHidden, "off: put back")
  CV.questPOI = "0"; ns.ApplyGamePOI(); assert(CV.questPOI == "0", "your own choice in the game's options stays")
  C_CVar, InCombatLockdown, ns.db.poiPrev = nil, realCombat, nil
  print("bankers, and the game's quest icons on request")

  -- Hide one quest from the list; the map keeps its pins.
  questLog = { { "Quest A", 70001 }, { "Quest B", 70002 } }; fire("QUEST_LOG_UPDATE")
  local function listed() local s, tail = {}, nil; for _, ln in ipairs(ns.QuestList.Lines()) do if ln.kind == "quest" then s[ln.id] = true elseif ln.kind == "hidden" then tail = ln end end; return s, tail end
  ns.QuestList.Hide(70001, true)
  local s, tail = listed()
  assert(not s[70001] and s[70002] and tail and tail.text:find("1 hidden"), "one hidden, and the list says so")
  ns.QuestList.ShowHidden(true); s = listed(); assert(s[70001], "shown on a click"); ns.QuestList.ShowHidden(false)
  fire("QUEST_REMOVED", 70001); s, tail = listed(); assert(s[70001] and not tail, "abandoned: forgotten")
  ns.QuestList.Hide(70001, true); fire("QUEST_ACCEPTED", 3, 70001); assert(not ns.char.listHide[70001], "picked up again: back on the list")
  questLog = {}; fire("QUEST_LOG_UPDATE")
  print("quest list: hide one, show hidden, forget when it leaves the log")

  -- QuestieDB: mentioned once; drop chances; places for quests that aren't on the route.
  local told = 0
  ns.Print = function(t) if t:find("QuestieDB") then told = told + 1 end end
  ns.db.questieDBTold = nil
  Q.MentionQuestieDB({ sp("turnin", 1, 0.5) }); assert(told == 0, "nothing to add: not mentioned")
  Q.MentionQuestieDB({ sp("area", 1, 0.5) }); Q.MentionQuestieDB({ sp("area", 1, 0.5) }); assert(told == 1, "mentioned once")
  ns.Print = realPrint
  GetLibQuestieDB = function()
    return {
      Quest = { objectives = function(q) if q == 70001 then return { nil, nil, { { 4887, "Crawler Mucus" } } } end end,
                finishedBy = function(q) if q == 70001 then return { { 7100 } } end end, triggerEnd = function() end },
      Npc = { name = function(n) return n == 7100 and "Vornal" or "Crawler" end,
              spawns = function(n) return n == 7100 and { [9001] = { { 10, 10 } } } or { [9001] = { { 40, 50 }, { 90, 90 } } } end },
      Item = { npcDrops = function(i) return i == 4887 and { 7001, 7002, 7003 } or nil end }, Object = {},
      Support = { Get = function(n)
        if n == "ZoneDB" then return { private = { areaIdToUiMapId = "return { [9001] = 1411 }", areaIdToUiMapIdOverride = "return {}" } } end
        if n == "QuestieClassicItemDrops" then return {
          wowheadData = "return {\n    [48] = { -- Other\n        [7001] = 1,\n    },\n    [4887] = { -- Crawler Mucus\n        [7001] = 12.5,\n        [7002] = 3.04,\n        [7003] = 8,\n    },\n}",
          cmangosData = "return {\n    [4887] = { -- Crawler Mucus\n        [7001] = 55.4,\n        [7003] = 60,\n    },\n}" } end
        if n == "QuestieItemDropCorrections" then return { Era = { [4887] = { [7003] = -1 } } } end
      end },
    }
  end
  local S = ns.Spawns
  S._reset()
  assert(S.DropChance(4887, 7001) == 55.4 and S.DropChance(4887, 7002) == 3.04, "quest-only drops first, then Wowhead's")
  assert(S.DropChance(4887, 7003) == 8, "a correction that names Wowhead wins")
  assert(S.DropChance(4887, 9999) == nil and S.DropChance(48000, 7001) == nil, "nobody recorded it: nothing")
  assert(S.DropText(55.4) == "55%" and S.DropText(3.04) == "3%" and S.DropText(3.26) == "3.3%" and S.DropText(100) == "100%", "how it reads")
  questLog = { { "A Solvent Spirit", 70001 } }
  OBJECTIVES[70001] = { { text = "Crawler Mucus: 2/8", finished = false, numFulfilled = 2, numRequired = 8 } }
  fire("QUEST_LOG_UPDATE")
  local guid = "Creature-0-1-2-3-7001-0000"
  local l = Q.NpcLines(guid); assert(l and not l[1].drops, "off by default")
  ns.db.dropChance = true; l = Q.NpcLines(guid); assert(l[1].drops[l[1].objectives[1]] == "55%", "the chance beside the objective"); ns.db.dropChance = false
  PLAYER_POS = { 1411, 0.85, 0.85 }
  local wp = ns.QuestList.Target(70001); assert(wp and wp[2] == 90, "off the route: the arrow goes to the closest spawn")
  OBJECTIVES[70001] = nil; questLog = { { "A Solvent Spirit", 70001, true } }; fire("QUEST_LOG_UPDATE")
  local label; wp, label = ns.QuestList.Target(70001); assert(wp[2] == 10 and label == "Vornal", "ready: to who takes it")
  GetLibQuestieDB = nil; S._reset(); PLAYER_POS = nil
  -- A class quest without QuestieDB: its own place while you work on it, the NPC when it's ready.
  local realRoute = ns.route
  ns.route = { { id = "t_class", quests = { { "One", 70005 }, { "Two", 70006, wp = { 5, 1, 1, "Heaps" } } }, wp = { { 5, 20, 20, "A" }, { 5, 30, 30, "B" } } } }
  assert(ns.StepPlace(70006)[4] == "Heaps" and ns.StepPlace(70006, true)[4] == "B" and ns.StepPlace(70005)[4] == "A", "class quest places")
  ns.route = realRoute
  questLog = {}; fire("QUEST_LOG_UPDATE")
  print("QuestieDB: told once, drop chances, places off the route")

  -- Mob names: a place label that only fits in part ("Panthers", a Young Panther) is a guess.
  do
    local rows = {
      [72001] = { { row = { act = "kill", wp = { 1434, 1, 1, "Stranglethorn Tigers" } } } },
      [72002] = { { row = { act = "kill", wp = { 1434, 1, 1, "Panthers" } } } },
      [72003] = { { row = { act = "collect", wp = { 1434, 1, 1, "Gorilla" } } } },
      [72004] = { { row = { act = "collect", wp = { 1444, 1, 1, "Screechers" } } }, { row = { act = "collect", wp = { 1444, 1, 1, "Vale Screechers" } } } },
    }
    local realRows = ns.QuestRows
    local function log(text, have, need) return { { text = text, finished = false, numFulfilled = have, numRequired = need } } end
    OBJECTIVES[72001] = log("Stranglethorn Tiger slain: 2/10", 2, 10)
    OBJECTIVES[72002] = log("0/10 Panther slain", 0, 10)
    OBJECTIVES[72003] = log("Giblets: 0/5", 0, 5)
    OBJECTIVES[72004] = log("Screecher Spirit slain: 0/3", 0, 3)
    questLog = { { "Tiger Mastery", 72001 }, { "Panther Mastery", 72002 }, { "Scaring Shaky", 72003 }, { "Screecher Spirits", 72004 } }
    fire("QUEST_LOG_UPDATE")
    local function quests(name, npc)
      local out = {}
      ns.QuestRows = function(id) return rows[id] end
      local lines = Q.MobLines(name, npc and ("Creature-0-1-2-3-" .. npc .. "-0000"))
      ns.QuestRows = realRows
      for _, q in ipairs(lines or {}) do out[#out + 1] = q.title end
      return table.concat(out, ",")
    end
    assert(quests("Stranglethorn Tiger") == "Tiger Mastery" and quests("Panther") == "Panther Mastery", "the quest's own mob")
    for _, n in ipairs({ "Elder Stranglethorn Tiger", "Young Stranglethorn Tiger", "Young Panther", "Shadowmaw Panther" }) do
      assert(quests(n) == "", n .. " doesn't count")
    end
    assert(quests("Vale Screecher") == "Screecher Spirits", "a mob the route names in full counts")
    assert(quests("Elder Gorilla", 7201) == "Scaring Shaky" and quests("Gorilla Runt", 7202) == "Scaring Shaky", "item quests: by the label")
    local capped = false
    GetLibQuestieDB = function()
      return { Quest = { objectives = function(q) if q == 72003 then return { nil, nil, { { 4053, "Giblets" } } } end end },
        Npc = { name = function() return "Elder Gorilla" end }, Object = {},
        Item = { npcDrops = function()
          local l = { 7201 }; if capped then for i = 1, 30 do l[#l + 1] = 7300 + i end end; return l end } }
    end
    S._reset()
    assert(Q.NpcLines("Creature-0-1-2-3-7201-0000") and quests("Gorilla Runt", 7202) == "", "QuestieDB knows who drops it: no guess")
    assert(quests("Gorilla Runt") == "Scaring Shaky", "no ID to look up: by the label")
    capped = true; S._reset()
    assert(quests("Gorilla Runt", 7202) == "Scaring Shaky", "more droppers than we keep: by the label")
    -- An objective whose name is part of another's: each QuestieDB objective finds its own.
    OBJECTIVES[72005] = { { text = "Hulking Lion slain: 1/5", finished = false, numFulfilled = 1, numRequired = 5 },
                          { text = "Lion slain: 3/9", finished = false, numFulfilled = 3, numRequired = 9 } }
    questLog = { { "Lions", 72005 } }; fire("QUEST_LOG_UPDATE")
    GetLibQuestieDB = function()
      return { Quest = { objectives = function(q) if q == 72005 then return { { { 7401, "Lion" }, { 7402, "Hulking Lion" } } } end end },
        Npc = {}, Item = {}, Object = {} }
    end
    S._reset()
    assert(S.LogFor(72005, 1).have == 3 and S.LogFor(72005, 2).have == 1, "the exact name first")
    GetLibQuestieDB = nil; S._reset()
    for id = 72001, 72005 do OBJECTIVES[id] = nil end
    questLog = {}; fire("QUEST_LOG_UPDATE")
    print("mob names: only the quest's own mob, QuestieDB's answer is final")
  end

  -- Rounds: exact, and the same as trying every order.
  local R = ns.Router
  math.randomseed(7)
  for n = 1, 6 do
    local px, py = {}, {}
    for i = 1, n do px[i], py[i] = math.random(1000), math.random(1000) end
    local start, d = {}, {}
    for i = 1, n do start[i] = math.sqrt(px[i] ^ 2 + py[i] ^ 2); d[i] = {}; for j = 1, n do d[i][j] = math.sqrt((px[i] - px[j]) ^ 2 + (py[i] - py[j]) ^ 2) end end
    local cost, order = R._Rounds(n, start, d)
    local best = {}
    local function try(seq, seen, c)
      if #seq == n then if not best[seq[1]] or c < best[seq[1]] then best[seq[1]] = c end; return end
      for j = 1, n do if not seen[j] then
        seen[j] = true; seq[#seq + 1] = j
        try(seq, seen, c + (#seq == 1 and start[j] or d[seq[#seq - 1]][j]))
        seq[#seq] = nil; seen[j] = nil
      end end
    end
    try({}, {}, 0)
    for i = 1, n do
      assert(math.abs(cost[i] - best[i]) < 1e-6, "the shortest round from each start")
      local o, c = order(i), start[i]
      for k = 2, #o do c = c + d[o[k - 1]][o[k]] end
      assert(#o == n and o[1] == i and math.abs(c - cost[i]) < 1e-6, "and the order that gives it")
    end
  end

  -- Closest first, quests to do together and the route line, on a made-up step.
  local realPlans, realIndex, realView, realState = ns.PLANS, ns.CurrentIndex, ns.ViewIndex, ns.StepState
  local M = 1411
  local function row(act, id, x, y, o) local r = { act = act, quest = { "Q" .. id, id }, wp = { M, x, y, "P" .. id } }; for k, v in pairs(o or {}) do r[k] = v end; return r end
  local plan = { row("kill", 71001, 50, 80), row("collect", 71002, 57, 40), row("collect", 71003, 60, 45), row("turnin", 71001, 50, 78),
    { act = "go", text = "Go north", wp = { M, 10, 10 } }, row("collect", 71004, 90, 12) }
  local st = { id = "t_router", title = "Router test", kind = "zone", min = 1, max = 60, quests = {} }
  ns.PLANS = setmetatable({ t_router = plan }, { __index = realPlans })
  ns.route = { st }; ns.CurrentIndex = function() return 1 end; ns.ViewIndex = function() return 1 end
  ns.QuestRows(); local savedPlan = ns.char.plan; ns.char.plan = {}
  local realRows, realObjFor = ns.QuestRows, ns.ObjectiveFor
  ns.QuestRows = function(id) local o; for _, r in ipairs(plan) do if r.quest and r.quest[2] == id then o = o or {}; o[#o + 1] = { step = st, row = r } end end; return o end
  local function logAll(readyID)
    questLog = {}
    for id = 71001, 71004 do
      questLog[#questLog + 1] = { "Q" .. id, id, id == readyID }
      local full = id == readyID
      OBJECTIVES[id] = { { text = ("Thing %d: %d/8"):format(id, full and 8 or 2), finished = full, numFulfilled = full and 8 or 2, numRequired = 8 } }
    end
    fire("QUEST_LOG_UPDATE"); ns.Invalidate()
  end
  logAll()
  PLAYER_POS = { M, 0.50, 0.10 } -- far north, like standing in Orgrimmar
  local _, i = ns.NowRow(st); assert(i == 1, "off: the plan's order")
  ns.db.closestFirst = true; ns.Fire("SettingsChanged"); ns.Invalidate()
  _, i = ns.NowRow(st); assert(i == 2, "on: what's on the way comes first, not the far camp: " .. tostring(i))
  local up = ns.UpNext(st, ns.PlanFor(st), 2, nil, 9)
  assert(up[1] == 3 and up[2] == 1, "then the rest of the round")
  for _, x in ipairs(up) do if x == 6 then assert(up[#up] == 6 or up[#up - 1] == 6, "beyond the trip: last") end end
  PLAYER_POS = { M, 0.50, 0.55 }; ns.Invalidate()
  _, i = ns.NowRow(st); assert(i == 2, "no flicker as you walk past: it stays on the one it chose")
  ns.char.plan = { t_router = { [2] = true, [3] = true } }; ns.Invalidate()
  _, i = ns.NowRow(st); assert(i == 1, "those done: the camp")
  logAll(71001); _, i = ns.NowRow(st); assert(i == 4, "then its turn-in")
  ns.char.plan = {}; logAll(); PLAYER_POS = { M, 0.50, 0.79 }; ns.ToggleClosest(); ns.ToggleClosest(); ns.Invalidate()
  _, i = ns.NowRow(st); assert(i == 1, "standing at the plan's next one: that")
  ns.logInfo[71002] = ns.logInfo[71002] or {}; ns.logInfo[71002].level = 99; local realLevel = ns.player.level; ns.player.level = 12
  PLAYER_POS = { M, 0.57, 0.38 }; ns.ToggleClosest(); ns.ToggleClosest(); ns.Invalidate()
  _, i = ns.NowRow(st); assert(i ~= 2, "a quest far above your level doesn't jump the queue")
  ns.logInfo[71002].level = nil; ns.player.level = realLevel
  PLAYER_POS = nil; ns.Invalidate(); _, i = ns.NowRow(st); assert(i == 1, "no position (an instance): the plan's order")
  -- Accepts taken out of order don't mark the earlier ones as passed by.
  local hub = {}
  for k = 1, 8 do hub[k] = row("accept", 72000 + k, 10 + k, 50) end
  hub[9] = { act = "go", text = "Go", wp = { M, 90, 90 } }
  for k = 10, 14 do hub[k] = row("accept", 72000 + k, 80, 80) end
  ns.PLANS = setmetatable({ t_hub = hub }, { __index = realPlans })
  local hs = { id = "t_hub", title = "Hub", kind = "zone", min = 1, max = 60, quests = {} }
  ns.route = { hs }
  questLog = {}; for k = 5, 8 do questLog[#questLog + 1] = { "Q", 72000 + k } end; fire("QUEST_LOG_UPDATE"); ns.Invalidate()
  local _, _, _, missed = ns.PlanProgress(hs); assert(not missed[1], "closest first: four taken further down the hub, the first still open")
  ns.db.closestFirst = false; ns.Invalidate(); _, _, _, missed = ns.PlanProgress(hs); assert(missed[1], "in plan order that means you passed it by")
  ns.db.closestFirst = true
  for k = 10, 13 do questLog[#questLog + 1] = { "Q", 72000 + k } end; fire("QUEST_LOG_UPDATE"); ns.Invalidate()
  _, _, _, missed = ns.PlanProgress(hs); assert(missed[1], "four from beyond the trip: passed by")
  ns.db.closestFirst = false

  -- Together: the one 58 yards away, not the far camp.
  ns.PLANS = setmetatable({ t_router = plan }, { __index = realPlans }); ns.route = { st }; logAll()
  local also = ns.Together(st, ns.PlanFor(st), 2, 3)
  assert(#also == 1 and also[1].id == 71003 and also[1].row == plan[3], "done in the same area")
  ns.db.showTogether = false; assert(#ns.Together(st, ns.PlanFor(st), 2, 3) == 0, "option off"); ns.db.showTogether = true
  ns.char.plan = { t_router = { [1] = true } }; ns.Invalidate(); ns.Fire("Refresh") -- the tracker draws it
  assert(_G.CoffeyGuideTracker.alsoLabel._shown, "ALSO IN THIS AREA on the tracker")
  ns.char.plan = {}

  -- With QuestieDB: by where the mobs are, not the plan's one point; one far straggler doesn't count.
  GetLibQuestieDB = function()
    local pts = { { 90, 90 } }
    for k = 0, 8 do pts[#pts + 1] = { 50 + (k % 3) * 0.5, 14 + math.floor(k / 3) * 0.5 } end
    for k = 0, 8 do pts[#pts + 1] = { 20 + (k % 3) * 0.5, 80 + math.floor(k / 3) * 0.5 } end
    return {
      Quest = { objectives = function(q) if q == 71003 then return { { { 7301, "Tiger" } } } end end, finishedBy = function() end, triggerEnd = function() end },
      Npc = { name = function() return "Tiger" end, spawns = function(n) return n == 7301 and { [9001] = pts } or nil end },
      Item = {}, Object = {},
      Support = { Get = function() return { private = { areaIdToUiMapId = "return { [9001] = 1411 }", areaIdToUiMapIdOverride = "return {}" } } end },
    }
  end
  ns.Spawns._reset(); logAll()
  ns.db.closestFirst = false; ns.ToggleClosest()
  PLAYER_POS = { M, 0.52, 0.10 }; ns.Invalidate()
  _, i = ns.NowRow(st)
  local wps = ns.RowWaypoints(st, ns.PlanFor(st), i)
  assert(i == 3 and math.abs(wps[1][2] - 50.5) < 1 and math.abs(wps[1][3] - 14.5) < 1, ("the tigers' closest camp: row %s at %.1f, %.1f"):format(tostring(i), wps[1][2], wps[1][3]))
  PLAYER_POS = { M, 0.88, 0.88 }; ns.ToggleClosest(); ns.ToggleClosest(); ns.Invalidate(); ns.NowRow(st)
  wps = ns.RowWaypoints(st, ns.PlanFor(st), 3)
  assert(wps[1][2] < 89, "one straggler isn't a camp")
  -- One row, two kinds of mob: the arrow leaves the ones you're done with.
  local spots = { [7301] = { { 40, 50 } }, [7302] = { { 80, 50 } }, [7303] = { { 10, 10 } } }
  local two = { row("kill", 71002, 20, 50) }
  local later = row("collect", 71003, 21, 50)
  GetLibQuestieDB = function()
    return {
      Quest = { objectives = function(q) if q == 71002 then return { { { 7301, "Boar" }, { 7302, "Scorpid" } } } end end,
                finishedBy = function(q) if q == 70009 then return { { 7304 } } end end, triggerEnd = function() end },
      Npc = { name = function(n) return n == 7301 and "Boar" or n == 7302 and "Scorpid" or "Taker" end,
              spawns = function(n) if n == 7304 then return { [9001] = { { 10, 10 } }, [9002] = { { 50, 50 } } } end return spots[n] and { [9001] = spots[n] } end },
      Item = {}, Object = {},
      Support = { Get = function() return { private = { areaIdToUiMapId = "return { [9001] = 1411, [9002] = 1413 }", areaIdToUiMapIdOverride = "return {}" } } end },
    }
  end
  ns.Spawns._reset()
  two[2] = later
  local st2 = { id = "t_two", title = "Two", kind = "zone", min = 1, max = 60, quests = {} }
  ns.PLANS = setmetatable({ t_two = two }, { __index = realPlans }); ns.route = { st2 }
  local function boars(b, sc)
    questLog = { { "Q71002", 71002 }, { "Q71003", 71003 } }
    OBJECTIVES[71002] = { { text = "Boar slain: " .. b .. "/8", finished = b == 8, numFulfilled = b, numRequired = 8 },
      { text = "Scorpid slain: " .. sc .. "/8", finished = sc == 8, numFulfilled = sc, numRequired = 8 } }
    OBJECTIVES[71003] = { { text = "Thing: 0/8", finished = false, numFulfilled = 0, numRequired = 8 } }
    fire("QUEST_LOG_UPDATE"); ns.Invalidate()
  end
  local function arrow() ns.Invalidate(); local p, n = ns.NowRow(st2); return ns.RowWaypoints(st2, p, n)[1][2], n end
  boars(2, 0); PLAYER_POS = { M, 0.40, 0.45 }; ns.ToggleClosest(); ns.ToggleClosest()
  if not ns.db.closestFirst then ns.ToggleClosest() end
  assert(arrow() == 40, "on the boars")
  PLAYER_POS = { M, 0.65, 0.50 }; assert(arrow() == 40, "it stays on them while you wander")
  boars(8, 0); assert(arrow() == 80, "boars done: on to the scorpids, wherever you are")
  boars(2, 0); PLAYER_POS = { M, 0.41, 0.50 }; arrow()
  ns.char.plan = { t_two = { [2] = true } }
  local x, n = arrow(); assert(n == 1 and x == 40, "the only row left: still the mobs beside you, not the plan's point across the zone")
  ns.char.plan = {}
  -- Who takes a quest: not settled until the game knows where you are.
  PLAYER_POS = nil; ns.Spawns.Finisher(70009)
  PLAYER_POS = { 1413, 0.5, 0.5 }
  if HBD_MOCK:GetZoneDistance(1413, 0.5, 0.5, 1413, 0.5, 0.5) then
    assert(ns.Spawns.Finisher(70009)[1] == 1413, "the closest one, once you're in the world")
    PLAYER_POS = { M, 0.1, 0.1 }; assert(ns.Spawns.Finisher(70009)[1] == 1413, "and then it stays put")
  end
  ns.PLANS = setmetatable({ t_router = plan }, { __index = realPlans }); ns.route = { st }
  ns.db.closestFirst = false; GetLibQuestieDB = nil; ns.Spawns._reset(); logAll()
  -- A dungeon's entrance beside NOW doesn't make its quests part of the area.
  local dungeon = { id = "t_dungeon", kind = "dungeon", title = "A dungeon", quests = { { "Hides", 71009 } }, wp = { { M, 57, 41, "Entrance" } } }
  ns.route = { st, dungeon }; questLog[#questLog + 1] = { "Hides", 71009 }
  OBJECTIVES[71009] = { { text = "Hide: 0/8", finished = false, numFulfilled = 0, numRequired = 8 } }; fire("QUEST_LOG_UPDATE")
  for _, t in ipairs(ns.Together(st, ns.PlanFor(st), 2, 9)) do assert(t.id ~= 71009, "dungeon quests stay out") end
  dungeon.kind = "class"; local found
  for _, t in ipairs(ns.Together(st, ns.PlanFor(st), 2, 9)) do found = found or t.id == 71009 end
  assert(found, "a class quest there does count")
  ns.route = { st }; OBJECTIVES[71009] = nil; logAll()

  -- The route line: dots on the map, a number per place, gone with the option.
  PLAYER_POS = { M, 0.50, 0.10 }; ns.Invalidate()
  local before = #PIN_LOG.world
  R.Draw(true)
  local badges, dots = {}, 0
  for _, p in ipairs(PIN_LOG.world) do
    if rawget(p.icon, "isBadge") == true then badges[#badges + 1] = p.icon.text._text
    elseif p.x and rawget(p.icon, "info") == nil and p.flag == 0 then dots = dots + 1; assert(p.x > 0 and p.x < 1 and p.y > 0 and p.y < 1, "dots stay on the map") end
  end
  assert(badges[1] == "1, 4" and #badges == 5 and dots > 20 and dots <= 150, ("route line: %d numbers (%s), %d dots"):format(#badges, tostring(badges[1]), dots))
  ns.db.routeLine = false; R.Draw(true); assert(#PIN_LOG.world <= before, "option off: gone"); ns.db.routeLine = true
  R.Clear()
  assert(#R.Line(0.1, 0.5, 0.9, 0.5, 2 / 3, 0.013) == 60 and #R.Line(0.1, 0.5, 0.101, 0.5, 1, 0.013) == 0, "evenly spaced")
  local cx1, cy1, cx2 = R.Clip(0.5, 0.5, 2.5, 0.5); assert(cx1 == 0.5 and cy1 == 0.5 and cx2 == 1, "a leg off the map ends at its edge")
  assert(R.Clip(1.2, 0.5, 2, 0.5) == nil and R.Clip(0.2, 0.2, 0.8, 0.8) == 0.2, "all outside: none of it; all inside: all of it")

  ns.QuestRows, ns.ObjectiveFor = realRows, realObjFor
  ns.PLANS, ns.route, ns.CurrentIndex, ns.ViewIndex, ns.char.plan, PLAYER_POS = realPlans, realRoute, realIndex, realView, savedPlan, nil
  for id = 71001, 71004 do OBJECTIVES[id] = nil end
  questLog = {}; fire("QUEST_LOG_UPDATE"); ns.Fire("Refresh")
  print("router: closest first, same area, route line")
end

ns.QuestItemButton = realItemButton
CoffeyGuide_Binding("check"); CoffeyGuide_Binding("compact"); CoffeyGuide_Binding("waypoint")
ns.db.colorblind = true; ns.db.accentGold = true; ns.Fire("SettingsChanged")
SlashCmdList.COFFEYGUIDE("settings"); g_search = _G.CoffeyGuideSearch
if g_search then g_search._text = "a"; SlashCmdList.COFFEYGUIDE("guide") end
print("HARNESS_OK")
