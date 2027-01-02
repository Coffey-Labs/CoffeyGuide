-- Coffey's Leveling Guide quest plans: quest-by-quest checklists attached to route steps, live quest-log
-- tracking, and optional Questie database lookups for NPC locations (never required).
local ADDON, ns = ...
local HBD = LibStub and LibStub("HereBeDragons-2.0", true)

ns.logComplete = {}   -- questID -> true when objectives are complete (ready to turn in)
ns.logObjectives = {} -- questID -> { { name, done, have, need, slain }, ... } for quests in the log

ns.ACT_ICONS = {
  accept  = "Interface\\GossipFrame\\AvailableQuestIcon",
  turnin  = "Interface\\GossipFrame\\ActiveQuestIcon",
  kill    = "Interface\\Icons\\Ability_DualWield",
  collect = "Interface\\Icons\\INV_Misc_Bag_08",
  use     = "Interface\\Icons\\INV_Misc_Gear_01",
  go      = "Interface\\Icons\\Ability_Tracking",
  fp      = "Interface\\Icons\\Ability_Hunter_EagleEye",
  hs      = "Interface\\Icons\\INV_Misc_Rune_01",
  note    = "Interface\\Icons\\INV_Misc_Note_01",
}
local ACT_VERB = { accept = "Accept", turnin = "Turn in", kill = "", collect = "", use = "", go = "", fp = "", hs = "", note = "" }

---------------------------------------------------------------------------
-- Optional Questie lookups
---------------------------------------------------------------------------
local function QuestieModules()
  if not QuestieLoader or not QuestieLoader.ImportModule then return end
  local ok, qdb = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
  local ok2, zdb = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
  if ok and qdb and qdb.GetQuest then return qdb, ok2 and zdb or nil end
end

local function NPCWaypoint(qdb, zdb, npcId)
  local npc = qdb.GetNPC and qdb:GetNPC(npcId)
  if not npc or not npc.spawns then return end
  for areaId, list in pairs(npc.spawns) do
    local first = list[1]
    local map = zdb and zdb.GetUiMapIdByAreaId and zdb:GetUiMapIdByAreaId(areaId)
    if first and map then return { map, first[1], first[2], npc.name or "NPC" } end
  end
end

-- which = "finish" | "start"
local wpCache = {}
function ns.QuestieWaypoint(questID, which)
  if not questID or not ns.db.useQuestie then return end
  local key = questID .. which
  if wpCache[key] ~= nil then return wpCache[key] or nil end
  local result = false
  local ok = pcall(function()
    local qdb, zdb = QuestieModules()
    if not qdb then return end
    local q = qdb.GetQuest(questID)
    if not q then return end
    local npcs = which == "finish" and (q.Finisher and q.Finisher.NPC) or (q.Starts and q.Starts.NPC)
    if npcs and npcs[1] then result = NPCWaypoint(qdb, zdb, npcs[1]) or false end
  end)
  if not ok then result = false end
  wpCache[key] = result
  return result or nil
end

---------------------------------------------------------------------------
-- Plan state
---------------------------------------------------------------------------
local function QuestID(s) return s.quest and s.quest[2] end

local function PlayerMatches(s)
  if s.races and not ns.Contains(s.races, ns.player.race) then return false end
  if s.classes and not ns.Contains(s.classes, ns.player.class) then return false end
  if s.notClasses and ns.Contains(s.notClasses, ns.player.class) then return false end
  return true
end

-- Sub-steps of a route step for this player's race and class (cached; neither changes).
local planCache, planCacheWho = {}, nil
function ns.PlanFor(step)
  local plan = step and ns.PLANS[step.id]
  if not plan then return nil end
  local who = tostring(ns.player.race) .. ":" .. tostring(ns.player.class)
  if planCacheWho ~= who then planCache, planCacheWho = {}, who end
  local out = planCache[step.id]
  if out then return out end
  out = {}
  for i, s in ipairs(plan) do
    if PlayerMatches(s) then s._i = i; out[#out + 1] = s; s._pos = #out end
  end
  planCache[step.id] = out
  return out
end

local AutoDone -- defined below: flight paths, hearthstone and travel steps

---------------------------------------------------------------------------
-- Objectives: a quest split over several plan rows ticks off row by row.
-- Rows name their objectives (obj = { "Hexed Troll", "Voodoo Troll" }), matched against
-- the objective text in the quest log, so the order the game lists them in doesn't matter.
---------------------------------------------------------------------------
-- "Hexed Troll slain: 3/8", "3/8 Hexed Troll slain" or "Zalazane's Head: 0/1"
-- -> "hexed troll", 3, 8
local function ParseObjective(text)
  local t = (text or ""):lower()
  local have, need = t:match("(%d+)%s*/%s*(%d+)")
  t = t:gsub("^%s*%d+%s*/%s*%d+%s*", "")
  t = t:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "")
  t = t:gsub("%s*%(%d+%s*/%s*%d+%)%s*$", "")
  local bare = t:gsub("%s+slain%s*$", "") -- "Stranglethorn Tiger slain": the mob's own name
  local slain = bare ~= t
  t = bare:gsub("^%s+", ""):gsub("%s+$", "")
  return t, tonumber(have), tonumber(need), slain
end

ns.ParseObjective = ParseObjective

-- The log objective a row names: an exact name first, else the only one containing it.
local function FindObjective(list, want)
  want = want:lower()
  for _, o in ipairs(list) do if o.name == want then return o end end
  local hit
  for _, o in ipairs(list) do
    if o.name:find(want, 1, true) then
      if hit then return nil end
      hit = o
    end
  end
  return hit
end

-- The objectives a row covers, or nil when the log can't tell (quest not in the log, or a
-- name that doesn't match): then the row falls back to the whole quest. An empty list
-- (obj = {}) marks a preparation row that has no objective of its own.
local function RowObjectives(s)
  local id = QuestID(s)
  local list = id and ns.logObjectives[id]
  if not list or #list == 0 then return nil end
  if not s.obj then return list end
  if #s.obj == 0 then return nil end
  local out = {}
  for _, n in ipairs(s.obj) do
    local o = FindObjective(list, n)
    if not o then return nil end
    out[#out + 1] = o
  end
  return out
end

ns.RowObjectives = RowObjectives

-- Live counts for a row in progress, e.g. "3/8" or "8/8, 2/4"; nil when there are none.
function ns.SubProgress(s)
  if not s or not (s.act == "kill" or s.act == "collect" or s.act == "use") then return nil end
  if s.obj and #s.obj == 0 then return nil end
  local objs = RowObjectives(s)
  if not objs then return nil end
  local parts = {}
  for _, o in ipairs(objs) do
    if o.have and o.need and o.need > 1 then parts[#parts + 1] = o.have .. "/" .. o.need end
  end
  return #parts > 0 and table.concat(parts, ", ") or nil
end

function ns.SubDone(step, s)
  local mark = ns.char.plan[step.id]
  if mark and mark[s._i] then return true end
  local q = s.quest
  if q and q[2] and ns.char.skipQuest and ns.char.skipQuest[q[2]] then return true end
  local id = QuestID(s)
  if s.act == "note" then return true end
  if s.act == "fp" or s.act == "hs" or s.act == "go" then return AutoDone(step, s) end
  if q then
    if ns.IsQuestDone(q) then return true end
    if s.act == "accept" then return ns.IsQuestActive(q) and true or false end
    if s.act == "kill" or s.act == "collect" or s.act == "use" then
      if not id then return false end
      if ns.logComplete[id] then return true end
      if s.obj then
        local objs = RowObjectives(s)
        if objs then
          for _, o in ipairs(objs) do if not o.done then return false end end
          return true
        end
      end
      return false
    end
    return false
  end
  return false
end

function ns.MarkSub(step, s, value)
  if not value and s.quest and s.quest[2] and ns.char.skipQuest then ns.char.skipQuest[s.quest[2]] = nil end
  ns.char.plan[step.id] = ns.char.plan[step.id] or {}
  -- An untick is remembered (false), so arrival doesn't tick the row again.
  ns.char.plan[step.id][s._i] = value and true or false
  ns.Invalidate()
  ns.Fire("Refresh")
end

-- Skip every row of one quest (accept, objectives and turn-in): an elite or group quest you
-- won't do solo. Unticking any of its rows in the Quest Log tab takes the skip back.
-- The skip holds for the quest's rows in every step (one accepted here may be turned in later).
function ns.SkipQuest(step, id)
  ns.char.skipQuest = ns.char.skipQuest or {}
  ns.char.skipQuest[id] = true
  ns.Invalidate()
  ns.Fire("Refresh")
end

-- A row that can't be done yet returns a short reason: its quest needs a higher level (lvl),
-- or a quest that has to be turned in first (after = { questID, ... }). The data takes both
-- from QuestieDB. The tracker moves on to the next row and comes back when it opens up.
-- maybe = true marks a quest that may not be in Forever (or not yet): it stays listed but never
-- holds the tracker, and its rows count as usual once the player has it.
function ns.SubWaiting(s, names)
  if not s then return nil end
  if s.maybe then return "if it's offered" end
  if s.lvl and (ns.player.level or 1) < s.lvl then return ("from level %d"):format(s.lvl) end
  if s.after then
    for _, id in ipairs(s.after) do
      if not ns.IsQuestDone({ nil, id }) then
        return "after " .. ((names and names[id]) or "an earlier quest")
      end
    end
  end
end

-- How many different quests past a sub-step must show progress before an untouched
-- quest is treated as passed by (never picked up, or abandoned).
local MISSED_AFTER = 3

-- Returns plan list, index of the first open sub-step (nil when finished), done count, and a
-- set of indexes the player has moved past.
--
-- A quest counts as passed by when it is untouched (not in the log, not completed) and at
-- least MISSED_AFTER other quests whose *first* row comes later in the plan have been picked
-- up or finished. Only a quest's first row counts: the objectives and turn-ins of quests you
-- accepted earlier always sit further down the list, and counting those would flag the next
-- hub's quests while you're simply following the plan. An accept that comes after the turn-in
-- of a quest still in your log is never flagged either, since it may be that quest's follow-up.
-- If more than 40% of the plan would be passed by, nothing is: that's a different route
-- through the zone, not a few skipped quests, so the plan is followed as written.
-- Passed-by rows stay listed (dimmed) but no longer hold the cursor.
local memo = {}
local Compute
function ns.PlanProgress(step)
  if not step then return nil end
  local key = ns.MemoKey()
  local m = memo[step.id]
  if m and m.key == key then return m.plan, m.first, m.done, m.missed, m.waiting end
  local plan, first, done, missed, waiting = Compute(step)
  memo[step.id] = { key = key, plan = plan, first = first, done = done, missed = missed, waiting = waiting }
  return plan, first, done, missed, waiting
end

Compute = function(step)
  local plan = ns.PlanFor(step)
  if not plan then return nil end
  local n = #plan
  local doneAt, keyAt, firstPos, touched = {}, {}, {}, {}
  local done = 0
  for i, s in ipairs(plan) do
    if ns.SubDone(step, s) then doneAt[i] = true; done = done + 1 end
    local k = s.quest and (s.quest[2] or s.quest[1])
    if k then
      keyAt[i] = k
      if not firstPos[k] then
        firstPos[k] = i
        touched[k] = (ns.IsQuestActive(s.quest) or ns.IsQuestDone(s.quest)) and true or false
      end
    end
  end
  -- Rows not available yet: an accept that needs a higher level or an earlier turn-in, and the
  -- other rows of that quest while it waits.
  -- A wait is "soon" when it should clear while the player is still here: one level to go, or
  -- every quest it needs is already in the log. Only those keep the plan open and are never
  -- counted as passed by; anything further off is treated like any other untouched quest.
  local names, waitQ, waiting = {}, {}, {}
  for _, s in ipairs(plan) do
    if s.quest and s.quest[2] then names[s.quest[2]] = s.quest[1] end
  end
  local level = ns.player.level or 1
  local turninAt = {}
  for i, s in ipairs(plan) do
    if s.act == "turnin" and keyAt[i] then turninAt[keyAt[i]] = i end
  end
  for i, s in ipairs(plan) do
    if s.act == "accept" and not doneAt[i] and keyAt[i] then
      local why = ns.SubWaiting(s, names)
      if why then
        -- An unfinished prerequisite only clears "soon" if it's in the log and this plan has
        -- its open turn-in; otherwise nothing here would ever clear the wait.
        local soon = not s.maybe and not (s.lvl and level < s.lvl - 1)
        for _, id in ipairs(s.after or {}) do
          if not ns.IsQuestDone({ nil, id }) then
            local t = turninAt[id]
            if not (ns.IsQuestActive({ nil, id }) and t and not doneAt[t]) then soon = false end
          end
        end
        waitQ[keyAt[i]] = soon and "soon" or "later"
        waiting[i] = why
      end
    end
  end
  for i = 1, n do
    if keyAt[i] and waitQ[keyAt[i]] and not doneAt[i] and not waiting[i] then
      local acc
      for j = 1, n do if keyAt[j] == keyAt[i] and plan[j].act == "accept" then acc = j; break end end
      waiting[i] = acc and waiting[acc] or true
    end
  end
  -- Where each quest really opens up: after the last turn-in of any quest it needs.
  local effPos = {}
  for k, p in pairs(firstPos) do effPos[k] = p end
  for i, s in ipairs(plan) do
    if s.act == "accept" and s.after and keyAt[i] then
      for _, id in ipairs(s.after) do
        local t = turninAt[id]
        if t and t > effPos[keyAt[i]] then effPos[keyAt[i]] = t end
      end
    end
  end
  -- Open turn-ins of quests in the log, by position: accepts after them may be follow-ups.
  local openTurninBefore, open = {}, false
  for i, s in ipairs(plan) do
    openTurninBefore[i] = open
    if s.act == "turnin" and s.quest and not doneAt[i] and ns.IsQuestActive(s.quest) then open = true end
  end
  -- Quests are counted at the place they open up (effPos), so a quest that waits for an earlier
  -- turn-in isn't passed by while the player is still working toward it.
  -- Closest first (Router.lua) takes the quests between two trips in any order, so there only
  -- quests from beyond the next trip say the player has moved on.
  local anyOrder, aheadHere = ns.db.closestFirst, 0
  local byPos = {}
  for k, p in pairs(effPos) do byPos[p] = byPos[p] or {}; table.insert(byPos[p], k) end
  local missed, missedKey, ahead = {}, {}, 0
  for i = n, 1, -1 do
    local act = plan[i].act
    if act == "go" or act == "fp" or act == "hs" then aheadHere = 0 end
    for _, k in ipairs(byPos[i] or {}) do
      local fp = firstPos[k]
      if touched[k] then
        ahead, aheadHere = ahead + 1, aheadHere + 1
      elseif not doneAt[fp] and waitQ[k] ~= "soon" and ahead - (anyOrder and aheadHere or 0) >= MISSED_AFTER and not openTurninBefore[fp] then
        missedKey[k] = true
      end
    end
    if not keyAt[i] and not doneAt[i] and (plan[i].act == "fp" or plan[i].act == "hs") and ahead >= MISSED_AFTER + 1 then
      missed[i] = true
    end
  end
  -- Every row of a passed-by quest goes together (accept, objectives and turn-in).
  for i = 1, n do
    if keyAt[i] and missedKey[keyAt[i]] and not doneAt[i] then missed[i] = true end
  end
  if ns.MissedCount(missed) > n * 0.4 then missed = {} end
  local first
  for i = 1, n do
    if not doneAt[i] and not missed[i] and not waiting[i] then first = i; break end
  end
  -- Only waiting rows left: show the first that should open up soon rather than calling the
  -- plan finished. Rows waiting on something further off don't hold the step open.
  if not first then
    for i = 1, n do
      if not doneAt[i] and not missed[i] and keyAt[i] and waitQ[keyAt[i]] == "soon" then first = i; break end
    end
  end
  return plan, first, done, missed, waiting
end

function ns.MissedCount(missed)
  local c = 0
  for _ in pairs(missed or {}) do c = c + 1 end
  return c
end

function ns.SubText(s)
  local verb = ACT_VERB[s.act] or ""
  local name = s.quest and s.quest[1]
  if s.text and s.text ~= "" then
    if (s.act == "accept" or s.act == "turnin") and name then
      return verb .. " |cffffd100" .. name .. "|r" .. (s.npc and (" (" .. s.npc .. ")") or "") .. " - " .. s.text
    end
    return s.text
  end
  if name then return verb .. " |cffffd100" .. name .. "|r" .. (s.npc and (" from " .. s.npc) or "") end
  return s.act
end

-- Waypoints for the tracker: the current sub-step's location, or Questie's NPC location.
function ns.SubWaypoints(s)
  if not s then return nil end
  if s.wp then return { s.wp } end
  local id = QuestID(s)
  if id and s.act == "turnin" then local wp = ns.QuestieWaypoint(id, "finish"); if wp then return { wp } end end
  if id and s.act == "accept" then local wp = ns.QuestieWaypoint(id, "start"); if wp then return { wp } end end
end

---------------------------------------------------------------------------
-- Turn-ins: where a quest that's ready goes, and which way that is from here
---------------------------------------------------------------------------
-- questID -> { { step, row }, ... } for every row of that quest on this character's route (accept,
-- objectives, turn-in), in route order. Built once: the route and plans don't change during a
-- session.
local rowIndex
function ns.QuestRows(id)
  if not rowIndex then
    rowIndex = {}
    for _, step in ipairs(ns.route or {}) do
      for _, s in ipairs(ns.PlanFor(step) or {}) do
        local q = QuestID(s)
        if q then
          rowIndex[q] = rowIndex[q] or {}
          table.insert(rowIndex[q], { step = step, row = s })
        end
      end
    end
  end
  return id and rowIndex[id] or nil
end

-- Where to hand in a quest: the guide's own turn-in row (the first one not yet done, from the
-- step you're on), else Questie's or QuestieDB's turn-in NPC, else its place on a class quest step.
-- Returns { npc, wp, step, listed } or nil (listed: a step without a plan that names the quest).
function ns.TurninFor(id)
  if not id then return nil end
  local list = ns.QuestRows(id)
  local turnins
  for _, e in ipairs(list or {}) do
    if e.row.act == "turnin" then turnins = turnins or {}; turnins[#turnins + 1] = e end
  end
  if turnins then
    list = turnins
    local cur = ns.route[ns.CurrentIndex()]
    local pick
    for _, e in ipairs(list) do
      if not ns.SubDone(e.step, e.row) then
        pick = pick or e
        if e.step == cur then pick = e; break end
      end
    end
    pick = pick or list[#list]
    local wps = ns.SubWaypoints(pick.row)
    return { npc = pick.row.npc or (wps and wps[1] and wps[1][4]), wp = wps and wps[1], step = pick.step }
  end
  local place, listed = ns.StepPlace(id, true)
  local wp = ns.QuestieWaypoint(id, "finish") or (ns.Spawns and ns.Spawns.Finisher(id)) or (ns.QuestReady(id) and place)
  if wp then return { npc = wp[4], wp = wp, listed = listed } end
end

-- A quest listed on a route step that has no quest-by-quest plan (class quests, mounts, dungeons):
-- the quest's own place (wp on its entry) while you work on it, else the step's place for it. The
-- step's places only count when it's clear which one is meant: one per quest in the same order, or
-- just one. Also returns that step.
function ns.StepPlace(id, ready)
  for _, step in ipairs(ns.route or {}) do
    if not ns.PLANS[step.id] then
      for i, q in ipairs(step.quests or {}) do
        if type(q) == "table" and q[2] == id then
          if q.wp and not ready then return q.wp, step end
          local wps = step.wp or {}
          return #wps == #step.quests and wps[i] or (#wps == 1 and wps[1]) or nil, step
        end
      end
    end
  end
end

-- Where to work on a quest in the log that isn't finished: the first open objective row on the
-- route that has a place. Returns the row and its step, or nil.
function ns.ObjectiveFor(id)
  for _, e in ipairs(ns.QuestRows(id) or {}) do
    local a = e.row.act
    if (a == "kill" or a == "collect" or a == "use") and e.row.wp and not ns.SubDone(e.step, e.row) then
      return e.row, e.step
    end
  end
end

local COMPASS = { "north", "northwest", "west", "southwest", "south", "southeast", "east", "northeast" }
local function MapName(map)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return info and info.name or nil
end

-- Which way a waypoint { map, x, y } is from the player: distance in yards, a compass word, and
-- the zone's name when it isn't the one you're in. All nil when the game can't say (no
-- HereBeDragons, no position, an instance). Same continent only for the distance.
function ns.WaypointDirection(wp)
  if not (wp and wp[1] and wp[2] and wp[3]) then return nil end
  local zone
  local pmap = HBD and HBD.GetPlayerZone and HBD:GetPlayerZone()
  -- Name the zone only when you're somewhere else. Not before the game knows where you are,
  -- and a cave or building inside the zone (a child map of it) counts as being there.
  if pmap and pmap ~= wp[1] then
    local m, inside = pmap, false
    for _ = 1, 4 do
      local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
      m = info and info.parentMapID
      if not m or m == 0 then break end
      if m == wp[1] then inside = true; break end
    end
    if not inside then zone = MapName(wp[1]) end
  end
  if not HBD then return nil, nil, zone end
  local px, py, pinst = HBD:GetPlayerWorldPosition()
  local tx, ty, tinst = HBD:GetWorldCoordinatesFromZone(wp[2] / 100, wp[3] / 100, wp[1])
  if not (px and tx) or pinst ~= tinst then return nil, nil, zone end
  local angle, dist = HBD:GetWorldVector(pinst, px, py, tx, ty)
  if not angle then return nil, nil, zone end
  -- HereBeDragons angles run counterclockwise from north, like GetPlayerFacing.
  local word = COMPASS[math.floor((angle + math.pi / 8) / (math.pi / 4)) % 8 + 1]
  return math.floor(dist + 0.5), word, zone
end

-- "230 yd northeast", "in Orgrimmar", "in Orgrimmar, 900 yd east", or nil.
function ns.DirectionText(wp)
  local dist, word, zone = ns.WaypointDirection(wp)
  local where = dist and (dist < 15 and "right here" or ("%d yd %s"):format(dist, word)) or nil
  if zone and where then return "in " .. zone .. ", " .. where end
  return zone and ("in " .. zone) or where
end

-- A quest in the log that can be handed in: the log says complete, or it has no objectives at
-- all (a delivery or "go talk to" quest, which the log may not flag as complete).
function ns.QuestReady(id)
  if not (id and ns.logIDs[id]) then return false end
  if ns.logComplete[id] then return true end
  local objs = ns.logObjectives[id]
  return objs ~= nil and #objs == 0
end

-- A turn-in row whose quest is ready in the log (true), still being worked on (false), or not
-- in the log at all (nil).
function ns.TurninReady(s)
  local id = s and s.act == "turnin" and QuestID(s)
  if not id or not ns.logIDs[id] then return nil end
  return ns.QuestReady(id)
end

---------------------------------------------------------------------------
-- Quest log snapshot (objectives + completion), used by the Quest Log tab
---------------------------------------------------------------------------
function ns.QuestLogSnapshot()
  local groups, header = {}, nil
  for _, e in ipairs(ns.QuestLogEntries()) do
    local i, title, level, isHeader, id = e.index, e.title, e.level, e.header, e.id
    if isHeader then
      header = { name = title, quests = {} }
      groups[#groups + 1] = header
    elseif title then
      if not header then header = { name = "Quests", quests = {} }; groups[#groups + 1] = header end
      local objectives = {}
      if id and C_QuestLog and C_QuestLog.GetQuestObjectives then
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
          objectives[#objectives + 1] = { text = o.text, done = o.finished }
        end
      elseif GetNumQuestLeaderBoards then
        for j = 1, GetNumQuestLeaderBoards(i) do
          local text, _, finished = GetQuestLogLeaderBoard(j, i)
          objectives[#objectives + 1] = { text = text, done = finished }
        end
      end
      header.quests[#header.quests + 1] = { title = title, level = level, id = id,
        complete = e.complete, failed = e.failed, objectives = objectives }
    end
  end
  return groups
end

function ns.ScanLogCompletion()
  ns.Invalidate()
  wipe(ns.logComplete); wipe(ns.logObjectives)
  for _, e in ipairs(ns.QuestLogEntries()) do
    local i, id = e.index, e.id
    if not e.header and id then
      if e.complete then ns.logComplete[id] = true end
      local list = {}
      local objs = C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
      if type(objs) == "table" and #objs > 0 then
        for _, o in ipairs(objs) do
          local name, have, need, slain = ParseObjective(o.text)
          list[#list + 1] = { name = name, done = o.finished and true or false, slain = slain,
                              have = o.numFulfilled or have, need = o.numRequired or need }
        end
      elseif GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        for j = 1, GetNumQuestLeaderBoards(i) or 0 do
          local text, _, finished = GetQuestLogLeaderBoard(j, i)
          local name, have, need, slain = ParseObjective(text)
          list[#list + 1] = { name = name, done = finished and true or false, slain = slain, have = have, need = need }
        end
      end
      ns.logObjectives[id] = list
    end
  end
end

-- Ticks are saved by row number, so a plan whose rows changed in an update would tick the wrong
-- rows. Each plan's layout (row types and quest IDs) is fingerprinted; when it changes, that
-- plan's saved ticks are dropped. Quest rows re-tick from quest history and travel rows from
-- known flight paths, the bind point and later progress, so little is lost.
local function LayoutSig(plan)
  local h = 5381
  for _, s in ipairs(plan) do
    local part = (s.act or "") .. ((s.quest and (s.quest[2] or s.quest[1])) or "") .. ";"
    for c = 1, #part do h = (h * 33 + part:byte(c)) % 2147483647 end
  end
  return h
end

ns.PlanLayoutSig = LayoutSig

-- Plans whose rows moved in the release that started fingerprinting: characters with no
-- fingerprints yet keep their other ticks and only lose these.
local CHANGED_BEFORE_SIGS = { h_valley_of_trials = true, a_darkshore = true, a_hyjal = true,
  a_dustwallow = true, h_alterac_arathi = true, h_stv_swamp = true }

-- Plans reordered since: when a character's fingerprint is the layout before the reorder,
-- its ticks move with their rows (old row number -> new) instead of being dropped.
local REMAPS = {
  -- 3.4.0: XP-aware route pass (walk through level-appropriate mobs, not empty ground).
  a_azshara = { from = 1020693871, rows = { [57] = 60, [58] = 57, [59] = 58, [60] = 59, [61] = 62, [62] = 61 } },
  h_winterspring = { from = 550047373, rows = { [34] = 35, [35] = 36, [36] = 39, [37] = 34, [38] = 37, [39] = 38 } },
  h_silithus = { from = 1880285409, rows = { [51] = 56, [52] = 51, [53] = 52, [54] = 53, [55] = 54, [56] = 55 } },
  a_loch_redridge = { from = 27296045, rows = { [52] = 55, [53] = 52, [54] = 53, [55] = 54, [56] = 57, [57] = 56,
    [70] = 71, [71] = 70 } },
  -- 3.9.2: Twisted Tools added, Blackthorne Blackout moved after the quests it needs.
  h_mount_hyjal = { from = 831718364, rows = { [115] = 125, [116] = 115, [117] = 128, [118] = 117, [120] = 129,
    [121] = 120, [122] = 126, [125] = 127, [126] = 121, [127] = 130, [128] = 131, [129] = 132, [130] = 133,
    [131] = 134 } },
}

function ns.CheckPlanLayouts()
  local c = ns.char
  local first = c.planSig == nil
  c.plan, c.planSig = c.plan or {}, c.planSig or {}
  for id, plan in pairs(ns.PLANS) do
    local sig = LayoutSig(plan)
    if c.planSig[id] ~= sig then
      local r = REMAPS[id]
      if r and c.planSig[id] == r.from and c.plan[id] then
        local moved = {}
        for i, v in pairs(c.plan[id]) do moved[r.rows[i] or i] = v end
        c.plan[id] = moved
      elseif not first or CHANGED_BEFORE_SIGS[id] then
        c.plan[id] = nil
      end
      c.planSig[id] = sig
    end
  end
end

ns.On("Login", function()
  ns.CheckPlanLayouts()
  if ns.db.useQuestie == nil then ns.db.useQuestie = true end
  ns.ScanLogCompletion()
end)
ns.On("QuestLogChanged", ns.ScanLogCompletion)

---------------------------------------------------------------------------
-- Flight paths, hearthstone and travel steps tick off by themselves:
--  fp: the flight path shows up as known on any flight map you open, or you
--      open a flight map / discover a path next to the step's flight master.
--  hs: your hearthstone is bound there (GetBindLocation), or you bind it next
--      to the step's innkeeper. "Hearth to X" ticks when you use the hearthstone.
--  go: done once you have done anything later in the same plan (or, for the
--      last step of a plan, in the next route step that has a plan).
---------------------------------------------------------------------------
local HEARTHSTONE = 8690

local function Lower(t) return (t or ""):lower() end

-- The part of a step's text that names the place: drop "(...)" and ", then ..."
local function Place(s)
  local t = Lower(s.text)
  t = t:gsub("%(.*", ""):gsub(", then .*", "")
  return t
end

local function IsHearthTo(s) return s.act == "hs" and Lower(s.text):find("^hearth to") ~= nil end

local function Mark(step, s)
  ns.char.plan[step.id] = ns.char.plan[step.id] or {}
  ns.char.plan[step.id][s._i] = true
  ns.Invalidate()
end

local function NodeShort(name) return Lower((name or ""):match("^%s*([^,]+)")):gsub("%s+$", "") end

-- Remember every flight path the taxi map lists as known.
function ns.RecordTaxiNodes()
  ns.Invalidate()
  ns.char.taxi = ns.char.taxi or {}
  local known, n = ns.char.taxi, 0
  if NumTaxiNodes and TaxiNodeName then
    for i = 1, NumTaxiNodes() or 0 do
      local kind = TaxiNodeGetType and TaxiNodeGetType(i)
      local name = TaxiNodeName(i)
      if name and (kind == "CURRENT" or kind == "REACHABLE" or not TaxiNodeGetType) then
        known[NodeShort(name)] = true; n = n + 1
      end
    end
  end
  if n == 0 and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID then
    local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID())
    for _, node in ipairs(ok and nodes or {}) do
      if node.name and (node.state == 0 or node.state == 1) then known[NodeShort(node.name)] = true; n = n + 1 end
    end
  end
  return n
end

local function KnowsFlightPath(s)
  local place = Place(s)
  for short in pairs(ns.char.taxi or {}) do
    if #short >= 4 and place:find(short, 1, true) then return true end
  end
  return false
end

local function BoundHere(s)
  local bind = GetBindLocation and Lower(GetBindLocation())
  return bind ~= nil and #bind >= 4 and Place(s):find(bind, 1, true) ~= nil
end

local function Near(s, yards)
  if not (HBD and s.wp and s.wp[1]) then return false end
  local px, py, pmap = HBD:GetPlayerZonePosition()
  if not px then return false end
  local d = HBD:GetZoneDistance(pmap, px, py, s.wp[1], s.wp[2] / 100, s.wp[3] / 100)
  return d ~= nil and d <= yards
end

local routeIndex, routeIndexFor = {}, nil
local function NextStep(step)
  if routeIndexFor ~= ns.route then
    routeIndex, routeIndexFor = {}, ns.route
    for i, st in ipairs(ns.route or {}) do routeIndex[st.id] = i end
  end
  -- The next route step that has a quest plan (class quest and dungeon steps in between have none).
  local i = routeIndex[step.id]
  if not i then return nil end
  for j = i + 1, math.min(i + 6, #ns.route) do
    local st = ns.route[j]
    if ns.PLANS[st.id] and not st.optional then return st end
  end
end

-- Anything after sub-step s (quest steps, flight paths, hearthstone binds) done?
local function LaterDone(step, s, plan)
  for i = (s._pos or 0) + 1, #plan do
    local o = plan[i]
    if o.act ~= "go" and o.act ~= "note" and not IsHearthTo(o) and ns.SubDone(step, o) then return true end
  end
  return false
end

AutoDone = function(step, s)
  if s.act == "fp" then
    return KnowsFlightPath(s)
  elseif s.act == "hs" and not IsHearthTo(s) then
    return BoundHere(s)
  end
  -- "go" and "Hearth to X": done once you have moved on.
  local plan = ns.PlanFor(step)
  if not plan then return false end
  if LaterDone(step, s, plan) then return true end
  if s._pos == #plan then
    local nxt = NextStep(step)
    local nplan = nxt and ns.PlanFor(nxt)
    if nplan then
      for _, o in ipairs(nplan) do
        if o.act ~= "go" and o.act ~= "note" and not IsHearthTo(o) and ns.SubDone(nxt, o) then return true end
      end
    end
  end
  return false
end

-- Steps the player is working on: the current one and the one being viewed.
local function ActiveSteps()
  local out = {}
  for _, i in ipairs({ ns.CurrentIndex(), ns.ViewIndex() }) do
    local st = ns.route[i]
    if st and st ~= out[1] then out[#out + 1] = st end
  end
  return out
end

-- Mark undone sub-steps of the active steps that match; true if any changed.
local function MarkActive(match)
  local hit = false
  for _, step in ipairs(ActiveSteps()) do
    for _, s in ipairs(ns.PlanFor(step) or {}) do
      local marks = ns.char.plan[step.id]
      if not (marks and marks[s._i]) and match(s) then Mark(step, s); hit = true end
    end
  end
  return hit
end

local function FirstHearthTo()
  for _, step in ipairs(ActiveSteps()) do
    for _, s in ipairs(ns.PlanFor(step) or {}) do
      if IsHearthTo(s) and not ns.SubDone(step, s) then Mark(step, s); return true end
    end
  end
  return false
end

-- A bind only counts while it lasts, so save it on the steps you are working on;
-- otherwise moving your hearthstone later would undo them.
local function SaveBinds()
  if ns.char and ns.char.plan and ns.route then
    MarkActive(function(s) return s.act == "hs" and not IsHearthTo(s) and BoundHere(s) end)
  end
end
ns.On("Refresh", SaveBinds)

-- Travel rows ("go") tick off when you arrive within ARRIVE yards of their waypoint. Only the
-- current row of the step you are on counts (not one you are browsing ahead to), so riding
-- past a later stop doesn't. Not while flying, not on rows whose waypoint is where you set
-- off (arrive = false, e.g. a zeppelin tower), and not on a row you unticked by hand.
local ARRIVE = 50
function ns.CheckArrival()
  if not (ns.char and ns.char.plan and ns.route and HBD) then return false end
  if UnitOnTaxi and UnitOnTaxi("player") then return false end
  local before = ns.CurrentIndex()
  local step = ns.route[before]
  local plan, first = ns.PlanProgress(step)
  local s = plan and first and plan[first]
  if not (s and s.act == "go" and s.wp and s.arrive ~= false) then return false end
  local marks = ns.char.plan[step.id]
  if marks and marks[s._i] == false then return false end
  if not Near(s, ARRIVE) then return false end
  Mark(step, s)
  local after = ns.CurrentIndex()
  if after ~= before then ns.Fire("StepAdvanced", ns.route[before], ns.route[after]) end
  ns.Fire("Refresh")
  return true
end
---------------------------------------------------------------------------
-- NOW: the row the tracker, the Done key and the arrow work on
---------------------------------------------------------------------------
-- Usually the plan's first open row. A quest that is ready to hand in, whose turn-in comes later
-- in this zone's plan and whose NPC is within NEARBY yards, goes first while you're close: you're
-- passing by, so hand it in now. The plan order and saved progress don't change. "Later" snoozes
-- one until you move AWAY yards off or the plan reaches it. With closest first on, Router.lua picks
-- the row when no turn-in is that close.
local NEARBY, AWAY = 100, 150
local snoozed = {}
local shownKey   -- the nearby turn-in in NOW stays until AWAY yards, so it doesn't flicker at NEARBY

local function RowDistance(s)
  if not HBD then return nil end
  local wps = ns.SubWaypoints(s)
  local wp = wps and wps[1]
  if not (wp and wp[1]) then return nil end
  local px, py, pmap = HBD:GetPlayerZonePosition()
  if not px then return nil end
  return HBD:GetZoneDistance(pmap, px, py, wp[1], wp[2] / 100, wp[3] / 100)
end

local function NearbyTurnin(step, plan, first)
  if not (ns.db and ns.db.nearbyTurnin ~= false) then return nil end
  local best, bestD, count = nil, nil, 0
  for i = first + 1, #plan do
    local s = plan[i]
    local id = s.act == "turnin" and QuestID(s)
    if id and ns.QuestReady(id) and not ns.SubDone(step, s) then
      local key = step.id .. ":" .. s._i
      local d = RowDistance(s)
      if d and d > AWAY then snoozed[key] = nil end
      if d and d <= (key == shownKey and AWAY or NEARBY) and not snoozed[key] then
        count = count + 1
        if not bestD or d < bestD then best, bestD = i, d end
      end
    end
  end
  if best then
    shownKey = step.id .. ":" .. plan[best]._i
    return best, { dist = bestD, more = count - 1, key = shownKey }
  end
  shownKey = nil
end

-- Returns plan, the NOW row index (nil when the plan is finished) and, when NOW is a nearby
-- turn-in, { dist, more, key }. Only the step you are on gets nearby turn-ins, not one you browse.
function ns.NowRow(step)
  local plan, first = ns.PlanProgress(step)
  if not (plan and first) then return plan, first end
  if step == ns.route[ns.CurrentIndex()] and ns.ViewIndex() == ns.CurrentIndex() then
    local i, near = NearbyTurnin(step, plan, first)
    if i then return plan, i, near end
    if ns.Router then return plan, ns.Router.Now(step, plan, first) or first end
  end
  return plan, first
end

function ns.SnoozeNearby()
  local step = ns.route[ns.CurrentIndex()]
  local _, _, near = ns.NowRow(step)
  if near then snoozed[near.key] = true; ns.Fire("Refresh") end
end

-- Refresh when the nearby turn-in shown in NOW changes as you walk.
local lastNear, lastPick
function ns.CheckNearby()
  if not (ns.char and ns.route and HBD) then return end
  local step = ns.route[ns.CurrentIndex()]
  if not step then return end
  local _, _, near = ns.NowRow(step)
  local key = near and near.key or false
  if key ~= lastNear then lastNear = key; ns.Fire("Refresh"); return end
  if near then ns.Fire("NearbyMoved", near.dist); return end
  -- Closest first: another objective, or another group of its mobs, took over as you walked.
  if ns.db.closestFirst then
    local plan, i = ns.NowRow(step)
    local pick = plan and i and (step.id .. ":" .. plan[i]._i) or false
    local wps = pick and ns.RowWaypoints(step, plan, i)
    if wps and wps[1] then pick = ("%s:%s:%s:%s"):format(pick, tostring(wps[1][1]), tostring(wps[1][2]), tostring(wps[1][3])) end
    if pick ~= lastPick then lastPick = pick; ns.Fire("Refresh"); return end
  end
  -- A ready turn-in in NOW shows which way to go: keep that current too.
  local plan, now = ns.NowRow(ns.route[ns.ViewIndex()])
  if plan and now and ns.TurninReady(plan[now]) then ns.Fire("NearbyMoved") end
end

if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(2, ns.PerfWrap("ticker: arrival + nearby", function() pcall(ns.CheckArrival); pcall(ns.CheckNearby) end))
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TAXIMAP_OPENED", "UI_INFO_MESSAGE", "HEARTHSTONE_BOUND", "UNIT_SPELLCAST_SUCCEEDED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("Plans", ev)
ev:SetScript("OnEvent", function(_, e, a1, a2, a3)
  if not ns.char or not ns.char.plan or not ns.route then return end
  local changed = false
  if e == "TAXIMAP_OPENED" then
    ns.RecordTaxiNodes()
    MarkActive(function(s) return s.act == "fp" and Near(s, 60) end)
    changed = true
  elseif e == "UI_INFO_MESSAGE" then
    if ERR_NEWTAXIPATH and (a1 == ERR_NEWTAXIPATH or a2 == ERR_NEWTAXIPATH) then
      changed = MarkActive(function(s) return s.act == "fp" and Near(s, 100) end) or true
    end
  elseif e == "HEARTHSTONE_BOUND" then
    MarkActive(function(s) return s.act == "hs" and not IsHearthTo(s) and (BoundHere(s) or Near(s, 60)) end)
    changed = true
  elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
    local spell = a3 or a2
    if a1 == "player" and spell == HEARTHSTONE then changed = FirstHearthTo() end
  end
  if changed then ns.Fire("Refresh") end
end)
