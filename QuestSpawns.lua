-- Coffey's Leveling Guide spawn data: where the mobs, objects and item drops for your quest
-- objectives are, read at runtime from QuestieDB when it's installed and enabled (Questie itself
-- can stay off). It goes through QuestieDB's public API (GetLibQuestieDB, contract 6), as a
-- consumer; nothing from QuestieDB is copied into this addon. Without it there are no spawn
-- dots, and everything else works from the guide's own data.
local ADDON, ns = ...

local S = {}
ns.Spawns = S

local CONTRACT = 6
local MAX_SOURCES = 25   -- an item dropped by more NPCs than this is a common drop: show the first ones
local lib, tried
local areaMap
local cache = {}

local function Lib()
  if tried then return lib end
  tried = true
  if type(GetLibQuestieDB) == "function" then
    local ok, l = pcall(GetLibQuestieDB, CONTRACT, ADDON)
    if ok and type(l) == "table" and l.Quest and l.Npc then lib = l end
  end
  return lib
end

-- For tests: look for QuestieDB again.
function S._reset() tried, lib, areaMap = nil, nil, nil; wipe(cache) end

-- Is spawn data there? (QuestieDB installed, enabled and new enough.)
function S.Available() return Lib() ~= nil end

-- Why there are (no) spawns: "ok", "questie" (Questie runs and draws its own), "missing" (not
-- installed), "disabled" (turned off in the AddOns list) or "old" (too old for contract 6).
local function AddOnLoaded(name)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f(name) and true or false
end
S.AddOnLoaded = AddOnLoaded

function S.Status()
  if Lib() then return AddOnLoaded("Questie") and "questie" or "ok" end
  if AddOnLoaded("QuestieDB") then return "old" end
  local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
  if info then
    local ok, name, _, _, _, reason = pcall(info, "QuestieDB")
    if ok and name and reason ~= "MISSING" then return "disabled" end
  end
  return "missing"
end

local STATUS = {
  ok = "|cff4cd94cQuestieDB is enabled: spawn dots are on.|r",
  questie = "|cff9a9a9aQuestie is running, so it draws the spawns itself.|r",
  missing = "|cffffb84dQuestieDB isn't installed.|r Get the QuestieDB addon (its Forever file) from CurseForge, or the QuestieDB folder from Questie's GitHub release. Questie itself isn't needed.",
  disabled = "|cffffb84dQuestieDB is installed but turned off.|r Tick it in the AddOns list on the character screen.",
  old = "|cffffb84dThis QuestieDB is too old.|r Update it to the newest version.",
}
function S.StatusText() return STATUS[S.Status()] end

-- QuestieDB's spawns are by area ID; the map pins want UI map IDs. Its zone table is Lua source
-- in a string (or a table): decode it once, overrides on top.
local function Decode(v)
  if type(v) == "table" then return v end
  if type(v) ~= "string" or not loadstring then return nil end
  local f = loadstring(v)
  if not f then return nil end
  local ok, t = pcall(f)
  return ok and type(t) == "table" and t or nil
end

local function AreaMap()
  if areaMap ~= nil then return areaMap or nil end
  areaMap = false
  local z = lib.Support and lib.Support.Get and lib.Support.Get("ZoneDB")
  local p = z and z.private
  if type(p) ~= "table" then return nil end
  local m = {}
  for k, v in pairs(Decode(p.areaIdToUiMapId) or {}) do m[k] = v end
  for k, v in pairs(Decode(p.areaIdToUiMapIdOverride) or {}) do m[k] = v end
  areaMap = m
  return m
end

-- Add a QuestieDB spawn list ({ [areaID] = { {x, y}, ... } }, 0-100) to points by UI map.
local function AddSpawns(into, list, source)
  local am = AreaMap()
  if type(list) ~= "table" or not am then return end
  for area, coords in pairs(list) do
    local map = am[area]
    if map and map > 0 and type(coords) == "table" then
      local pts = into[map]
      if not pts then pts = {}; into[map] = pts end
      for _, c in ipairs(coords) do
        local x, y = c[1], c[2]
        if type(x) == "number" and type(y) == "number" and x >= 0 and y >= 0 then
          pts[#pts + 1] = { x / 100, y / 100, source }
        end
      end
    end
  end
end

local function Call(db, field, id)
  local f = db and db[field]
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, id)
  return ok and v or nil
end

-- A quest's objectives with where to find them:
-- { kind = "kill"|"item"|"object"|"explore", name, points = { [map] = { {x, y, source}, ... } }, npcs = { [id] = true } }
function S.ForQuest(qid)
  if not (qid and Lib()) then return nil end
  if cache[qid] ~= nil then return cache[qid] or nil end
  local Q, N, I, O = lib.Quest, lib.Npc, lib.Item, lib.Object
  local list = {}
  local objs = Call(Q, "objectives", qid)
  local function npc(into, nid, set)
    local name = Call(N, "name", nid)
    AddSpawns(into, Call(N, "spawns", nid), name)
    if set then set[nid] = true end
  end
  if type(objs) == "table" then
    for _, o in ipairs(objs[1] or {}) do -- creatures to kill
      local e = { kind = "kill", name = o[2] or Call(N, "name", o[1]), points = {}, npcs = {} }
      npc(e.points, o[1], e.npcs)
      list[#list + 1] = e
    end
    for _, o in ipairs(objs[5] or {}) do -- kill credit: any of several creatures
      local e = { kind = "kill", name = o[3] or Call(N, "name", o[2]), points = {}, npcs = {} }
      for _, nid in ipairs(o[1] or {}) do npc(e.points, nid, e.npcs) end
      list[#list + 1] = e
    end
    for _, o in ipairs(objs[2] or {}) do -- objects to use
      local e = { kind = "object", name = o[2] or Call(O, "name", o[1]), points = {}, npcs = {} }
      AddSpawns(e.points, Call(O, "spawns", o[1]), Call(O, "name", o[1]))
      list[#list + 1] = e
    end
    for _, o in ipairs(objs[3] or {}) do -- items: where they drop or lie
      local e = { kind = "item", name = o[2] or Call(I, "name", o[1]), points = {}, npcs = {} }
      local n = 0
      for _, nid in ipairs(Call(I, "npcDrops", o[1]) or {}) do
        n = n + 1
        if n > MAX_SOURCES then break end
        npc(e.points, nid, e.npcs)
      end
      for _, oid in ipairs(Call(I, "objectDrops", o[1]) or {}) do
        n = n + 1
        if n > MAX_SOURCES then break end
        AddSpawns(e.points, Call(O, "spawns", oid), Call(O, "name", oid))
      end
      list[#list + 1] = e
    end
  end
  local trig = Call(Q, "triggerEnd", qid) -- "explore this place"
  if type(trig) == "table" and type(trig[2]) == "table" then
    local e = { kind = "explore", name = trig[1], points = {}, npcs = {} }
    AddSpawns(e.points, trig[2], trig[1])
    list[#list + 1] = e
  end
  cache[qid] = #list > 0 and list or false
  return cache[qid] or nil
end

local function Singular(w)
  if w:sub(-3) == "ies" then return w:sub(1, -4) .. "y" end
  if w:sub(-1) == "s" and w:sub(-2) ~= "ss" then return w:sub(1, -2) end
  return w
end

-- The log's objective for a QuestieDB objective, by name (the log says "Mottled Boar slain" or
-- "Boar Tusk: 3/8"; QuestieDB has the mob or item name).
-- (By name only: QuestieDB lists objectives in its own order, not the log's.)
local function LogObjective(qid, e)
  local list = ns.logObjectives[qid]
  if not list or not e or not e.name or e.name == "" then return nil end
  local n = e.name:lower()
  for _, o in ipairs(list) do
    local on = o.name and o.name:lower()
    if on and on ~= "" and (on == n or on:find(n, 1, true) or n:find(on, 1, true) or Singular(on) == Singular(n)) then return o end
  end
end

-- The log's objective for a quest's index-th QuestieDB objective, as it is now.
function S.LogFor(qid, index)
  local list = qid and S.ForQuest(qid)
  return list and LogObjective(qid, list[index])
end

-- The objectives of quests in your log still to do, with their spawns. Ready, skipped and
-- finished objectives are left out.
function S.Open()
  local out = {}
  if not Lib() then return out end
  local skip = ns.char.skipQuest or {}
  for qid in pairs(ns.logIDs) do
    if not skip[qid] and not ns.QuestReady(qid) then
      local list = S.ForQuest(qid)
      for i, e in ipairs(list or {}) do
        local o = LogObjective(qid, e)
        if not (o and o.done) then out[#out + 1] = { quest = qid, index = i, obj = e, log = o } end
      end
    end
  end
  table.sort(out, function(a, b) if a.quest ~= b.quest then return a.quest < b.quest end return a.index < b.index end)
  return out
end

-- Quest objectives a creature counts for, by its NPC ID (exact, from the unit's GUID).
function S.ForNpc(npcID)
  if not (npcID and Lib()) then return nil end
  local out
  for _, it in ipairs(S.Open()) do
    if it.obj.npcs[npcID] then
      out = out or {}
      out[#out + 1] = it
    end
  end
  return out
end

-- For other modules (Services.lua): the QuestieDB handle, and one NPC's spawns by UI map.
function S.Lib() return Lib() end
function S.NpcPoints(npcID)
  if not (npcID and Lib()) then return nil end
  local into = {}
  AddSpawns(into, Call(lib.Npc, "spawns", npcID), nil)
  return into
end
function S.Call(db, field, id) return Call(db, field, id) end

-- The NPC ID in a creature's GUID ("Creature-0-...-<npcID>-<spawnUID>").
function S.NpcID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end
