-- Coffey's Leveling Guide routing: what to do next from where you stand (closest first, by choice),
-- which quests in your log are done in the same area as the current objective, and the route drawn on
-- the world map.
local ADDON, ns = ...

local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
local Pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
local R = {}
ns.Router = R

local TRAVEL = { go = true, fp = true, hs = true }
local OBJECTIVE = { kill = true, collect = true, use = true }

local function QuestID(s) return s.quest and s.quest[2] end

-- Yards between two waypoints ({ map, x, y }, 0-100), nil across continents.
local function Dist(a, b)
  if not HBD then return nil end
  return HBD:GetZoneDistance(a[1], a[2] / 100, a[3] / 100, b[1], b[2] / 100, b[3] / 100)
end

local function Me()
  if not HBD then return nil end
  local x, y, map = HBD:GetPlayerZonePosition()
  return x and map and { map, x * 100, y * 100 } or nil
end

---------------------------------------------------------------------------
-- Where things are
---------------------------------------------------------------------------
-- The groups of spawns worth going to for one QuestieDB objective on one map: stragglers don't count
-- when there are real groups. { wp, r } with r the group's radius in yards.
local groupCache = setmetatable({}, { __mode = "k" })
local function Groups(e, map, pts)
  local byMap = groupCache[e]
  if not byMap then byMap = {}; groupCache[e] = byMap end
  if byMap[map] then return byMap[map] end
  local list, most = ns.QuestMap.ClustersFor(e, map, pts), 0
  for _, c in ipairs(list) do most = math.max(most, c.n) end
  local w, h = HBD:GetZoneSize(map)
  if not (w and h and w > 0 and h > 0) then w, h = 1000, 1000 end
  local out = {}
  for _, c in ipairs(list) do
    if c.n >= most * 0.25 then out[#out + 1] = { { map, c.x * 100, c.y * 100, e.name }, math.max(c.rx * w, c.ry * h) } end
  end
  byMap[map] = out
  return out
end

-- The closest group of spawns to `from` for what a quest still needs. only = the log objectives that
-- count (all of them when nil), zone = stay on this map. Returns waypoint, radius, yards to its edge
-- and which of QuestieDB's objectives it is.
local function SpawnPlace(id, from, only, zone)
  local S = ns.Spawns
  if not (S and from and S.Available()) then return nil end
  local best, bestR, bestD, bestI
  for i, e in ipairs(S.ForQuest(id) or {}) do
    local o = S.LogFor(id, i)
    local counts
    if o then counts = not o.done and (not only or ns.Contains(only, o))
    -- Not matched by name (QuestieDB's names are English): clear enough when there's just one.
    else counts = not only or #(ns.logObjectives[id] or {}) == 1 end
    if counts then
      for map, pts in pairs(e.points) do
        if not zone or map == zone then
          for _, g in ipairs(Groups(e, map, pts)) do
            local d = Dist(from, g[1])
            d = d and math.max(0, d - g[2])
            if d and (not bestD or d < bestD) then best, bestR, bestD, bestI = g[1], g[2], d, i end
          end
        end
      end
    end
  end
  return best, bestR, bestD, bestI
end

-- Where a plan row is done, seen from `from`: the closest group of its mobs or items when QuestieDB
-- knows them (in the zone the plan does it in), else the plan's own place. Returns waypoint, radius,
-- yards to go and QuestieDB's objective (nil for the plan's place); nil when the row has no place or
-- it's on another continent.
local function RowPlace(s, from)
  local wps = ns.SubWaypoints(s)
  local wp = wps and wps[1]
  if s.act == "kill" or s.act == "collect" then
    local only = ns.RowObjectives(s)
    if only then
      local p, r, d, i = SpawnPlace(QuestID(s), from, only, wp and wp[1])
      if p then return p, r, d, i end
    end
  end
  if not (wp and wp[1]) then return nil end
  local d = from and Dist(from, wp)
  if not d then return nil end
  return wp, 0, d
end

---------------------------------------------------------------------------
-- Closest first
---------------------------------------------------------------------------
-- What can be reordered is what you can do now, up to the plan's next trip (a "go", flight path or
-- hearthstone row): pickups that are open to you, and objectives and turn-ins of quests in your log.
-- A quest's own rows keep their order, quests well above your level and group quests wait for their
-- turn, and nothing jumps ahead unless it saves a real amount of walking: the plan's order is
-- worked out for XP.
local MAX_STOPS = 8        -- places weighed against each other (the closest ones)
local SAME_STOP = 40       -- yards: rows this close are one stop
local LEVELS_UP = 2
local PLAN_SLACK, PLAN_YARDS = 1.10, 50   -- the plan's next stop wins unless another start beats this
local KEEP_SLACK, KEEP_YARDS = 1.15, 100  -- and so does the one you're already on
local AT_GROUP = 30        -- yards from a group's edge that count as being there (a lone spawn has no size)

-- A row that stands on its own: part of a quest whose parts can be done in any order.
local function Part(s) return (s.act == "kill" or s.act == "collect") and s.obj and #s.obj > 0 end

local function Candidates(step, plan, first, missed, waiting)
  local out, before = {}, {}
  local level = ns.player.level or 1
  for i = first, #plan do
    local s = plan[i]
    if not ns.SubDone(step, s) and not missed[i] then
      if TRAVEL[s.act] then break end
      local id = QuestID(s)
      local part = Part(s)
      local ok = id and not waiting[i] and not (before[id] and not (part and before[id] == "part"))
      if id then before[id] = part and before[id] ~= "row" and "part" or "row" end
      if ok then
        if s.act == "accept" then ok = true
        elseif s.act == "turnin" then ok = ns.QuestReady(id)
        elseif OBJECTIVE[s.act] then ok = ns.logIDs[id] ~= nil
        else ok = false end
      end
      if ok and i ~= first and s.act ~= "turnin" then
        local info = ns.logInfo[id]
        if (info and info.level and info.level > level + LEVELS_UP) or ns.SoloSkippable(id) then ok = false end
      end
      if ok then out[#out + 1] = i end
    end
  end
  return out
end

-- The shortest way round n stops from where you are: cost[i] is the whole round when it starts at i,
-- order(i) that round. start[i] = yards to i, d[i][j] = yards between. Exact: n is at most 8.
local function Rounds(n, start, d)
  local memo, pick = {}, {}
  local function rest(i, seen)
    local key = seen * 8 + i - 1
    if memo[key] then return memo[key] end
    local best, bestJ
    for j = 1, n do
      local bit = 2 ^ (j - 1)
      if math.floor(seen / bit) % 2 == 0 then
        local c = d[i][j] + rest(j, seen + bit)
        if not best or c < best then best, bestJ = c, j end
      end
    end
    memo[key], pick[key] = best or 0, bestJ
    return memo[key]
  end
  local cost = {}
  for i = 1, n do cost[i] = start[i] + rest(i, 2 ^ (i - 1)) end
  return cost, function(i)
    local out, seen = { i }, 2 ^ (i - 1)
    while true do
      local j = pick[seen * 8 + i - 1]
      if not j then return out end
      out[#out + 1] = j
      i, seen = j, seen + 2 ^ (j - 1)
    end
  end
end
R._Rounds = Rounds -- tests

local kept            -- the row in NOW and where it's done: { step, row, wp, obj }
local solved          -- the last answer: { key, order = { plan indexes }, places = { [index] = wp },
                      --   objs = { [index] = QuestieDB's objective, when the place is one of its spawn groups } }

local function Solve(step, plan, first)
  local _, _, _, missed, waiting = ns.PlanProgress(step)
  local me = Me()
  if not me or TRAVEL[plan[first].act] or (UnitOnTaxi and UnitOnTaxi("player")) then return nil end
  local list = Candidates(step, plan, first, missed or {}, waiting or {})
  if #list == 0 then return nil end
  -- The plan's next row has to be comparable, or there's no telling whether anything beats it.
  if list[1] == first and not RowPlace(plan[first], me) then return nil end
  local stops, places, objs = {}, {}, {}
  for _, i in ipairs(list) do
    local wp, _, d, obj = RowPlace(plan[i], me)
    if wp and d then
      places[i], objs[i] = wp, obj
      local home
      for _, st in ipairs(stops) do
        local gap = Dist(st.wp, wp)
        if gap and gap <= SAME_STOP then home = st; break end
      end
      if home then home.rows[#home.rows + 1] = i; home.d = math.min(home.d, d)
      else stops[#stops + 1] = { wp = wp, d = d, rows = { i }, at = #stops + 1 } end
    end
  end
  if #stops == 0 then return nil end
  -- Too many: the plan's next stop, the one you're on, and the closest others.
  local function mine(st)
    for _, i in ipairs(st.rows) do if kept and kept.step == step.id and kept.row == plan[i]._i then return true end end
  end
  if #stops > MAX_STOPS then
    table.sort(stops, function(a, b)
      local ka, kb = (a.at == 1 or mine(a)) and 0 or 1, (b.at == 1 or mine(b)) and 0 or 1
      if ka ~= kb then return ka < kb end
      if a.d ~= b.d then return a.d < b.d end
      return a.at < b.at
    end)
    for j = #stops, MAX_STOPS + 1, -1 do stops[j] = nil end
    table.sort(stops, function(a, b) return a.at < b.at end)
  end
  local start, d = {}, {}
  for i, a in ipairs(stops) do
    start[i], d[i] = a.d, {}
    for j, b in ipairs(stops) do d[i][j] = i == j and 0 or Dist(a.wp, b.wp) or 1e6 end
  end
  local cost, order = Rounds(#stops, start, d)
  local best, on = 1, nil
  for i, st in ipairs(stops) do
    if cost[i] < cost[best] then best = i end
    if mine(st) then on = i end
  end
  local go = best
  if on and cost[on] <= cost[best] * KEEP_SLACK + KEEP_YARDS then go = on
  elseif cost[1] <= cost[best] * PLAN_SLACK + PLAN_YARDS then go = 1 end
  local out = { order = {}, places = places, objs = objs }
  for _, j in ipairs(order(go)) do
    -- The row you're on stays in front of the others at its stop.
    local rows = stops[j].rows
    for _, i in ipairs(rows) do
      if kept and kept.step == step.id and kept.row == plan[i]._i then out.order[#out.order + 1] = i end
    end
    for _, i in ipairs(rows) do
      if not (kept and kept.step == step.id and kept.row == plan[i]._i) then out.order[#out.order + 1] = i end
    end
  end
  return out
end

-- The answer for the step you're on, or nil: the option is off, or the plan's order stands.
local function Answer(step, plan, first)
  if not (ns.db and ns.db.closestFirst and plan and first) or step ~= ns.route[ns.CurrentIndex()] then return nil end
  local key = ns.MemoKey() .. ":" .. step.id .. ":" .. first
  if solved and solved.key == key then return solved.order and solved or nil end
  solved = Solve(step, plan, first) or {}
  solved.key = key
  if not solved.order then kept = nil; return nil end
  local i = solved.order[1]
  local s, wp, obj = plan[i], solved.places[i], solved.objs[i]
  if kept and kept.step == step.id and kept.row == s._i and kept.obj and obj then
    -- Keep pointing at the same group of mobs until you're done with them or walk into another one.
    local o = ns.Spawns.LogFor(QuestID(s), kept.obj)
    local _, _, gap = RowPlace(s, Me())
    if gap and gap > AT_GROUP and kept.wp[1] == wp[1] and not (o and o.done) then
      solved.places[i], solved.objs[i] = kept.wp, kept.obj
      return solved
    end
  end
  kept = { step = step.id, row = s._i, wp = wp, obj = obj }
  return solved
end

-- The plan row to do now, or nil for the plan's own.
function R.Now(step, plan, first)
  local a = Answer(step, plan, first)
  return a and a.order[1] or nil
end

function ns.ToggleClosest()
  ns.db.closestFirst = not ns.db.closestFirst
  kept, solved = nil, nil
  ns.Fire("SettingsChanged"); ns.Fire("Refresh")
  ns.Print(ns.db.closestFirst and "closest objectives first." or "back to the plan's order (worked out for XP).")
end

-- Where a row of the step you're on is done: the spawns closest-first chose, else the plan's places.
function ns.RowWaypoints(step, plan, i)
  local s = plan and plan[i]
  if not s then return nil end
  if ns.db.closestFirst then
    local _, first = ns.PlanProgress(step)
    local a = Answer(step, plan, first)
    if a and a.objs[i] then return { a.places[i] } end
  end
  return ns.SubWaypoints(s)
end

---------------------------------------------------------------------------
-- What comes next, and what goes together
---------------------------------------------------------------------------
-- The plan rows after NOW, as indexes: the round closest-first worked out, then the plan's open rows.
-- skip = plan indexes to leave out.
function ns.UpNext(step, plan, now, near, max, skip)
  local out = {}
  local _, first, _, missed, waiting = ns.PlanProgress(step)
  if not (plan and first and now) then return out end
  local seen = { [now] = true }
  for i in pairs(skip or {}) do seen[i] = true end
  local function add(i)
    if #out < max and not seen[i] and not ns.SubDone(step, plan[i]) and not (missed and missed[i]) and not (waiting and waiting[i]) then
      seen[i] = true; out[#out + 1] = i
    end
  end
  local a = Answer(step, plan, first)
  for _, i in ipairs(a and a.order or {}) do add(i) end
  for i = (near or a) and first or (now + 1), #plan do
    if #out >= max then break end
    add(i)
  end
  return out
end

-- Other quests in your log that are done where NOW is: { id, title, row, step, wp, count }, closest
-- first. Any quest counts, on the route or not, as long as it's known where.
local TOGETHER = 300 -- yards from NOW's place to the edge of the other's

-- The open part of a quest that's closest to `from`: row, step, waypoint, yards.
local function ClosestPart(id, from)
  local row, step, wp, gap
  for _, e in ipairs(ns.QuestRows(id) or {}) do
    if OBJECTIVE[e.row.act] and e.row.wp and not ns.SubDone(e.step, e.row) then
      local p, _, d = RowPlace(e.row, from)
      if not row or (d and (not gap or d < gap)) then row, step, wp, gap = e.row, e.step, p, d end
    end
  end
  return row, step, wp, gap
end

-- Done inside a dungeon or raid: the entrance being close by doesn't make it part of the area.
local function Inside(id)
  local tag = ns.QuestTag(id)
  if tag == "Dungeon" or tag == "Raid" then return true end
  local _, step = ns.StepPlace(id)
  return step ~= nil and step.kind == "dungeon"
end

function ns.Together(step, plan, now, max)
  local out = {}
  local s = plan and plan[now]
  if not (s and OBJECTIVE[s.act] and ns.db.showTogether ~= false) then return out end
  local wps = ns.RowWaypoints(step, plan, now)
  local here = wps and wps[1]
  if not here then return out end
  local mine, skip, level = QuestID(s), ns.char.skipQuest or {}, ns.player.level or 1
  for id, title in pairs(ns.logIDs) do
    local info = ns.logInfo[id]
    if id ~= mine and not skip[id] and not ns.QuestReady(id) and not ns.SoloSkippable(id)
      and not (info and info.level and info.level > level + LEVELS_UP + 1) then
      local row, st, wp, gap = ClosestPart(id, here)
      local _
      if not row and not Inside(id) then
        wp, _, gap = SpawnPlace(id, here, nil, here[1])
        if not wp then
          wp = ns.StepPlace(id)
          gap = wp and Dist(here, wp)
        end
      end
      if wp and gap and gap <= TOGETHER then
        local count = row and ns.SubProgress(row)
        if not row then
          local parts = {}
          for _, o in ipairs(ns.logObjectives[id] or {}) do
            if not o.done and o.need and o.need > 1 then parts[#parts + 1] = (o.have or 0) .. "/" .. o.need end
          end
          count = #parts > 0 and table.concat(parts, ", ") or nil
        end
        out[#out + 1] = { id = id, title = type(title) == "string" and title or "Quest", row = row, step = st, wp = wp, gap = gap, count = count }
      end
    end
  end
  table.sort(out, function(a, b) if a.gap ~= b.gap then return a.gap < b.gap end return a.id < b.id end)
  for i = #out, max + 1, -1 do out[i] = nil end
  return out
end

---------------------------------------------------------------------------
-- The route on the world map: a dotted line from you through the next stops, numbered
---------------------------------------------------------------------------
local ROUTE = {}            -- HereBeDragons owner for these pins
local DOT = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Arrow\\pin_dot"
local ROUTE_STOPS = 6
local SPACING = 0.013       -- of the map's width
local MAX_LINE = 150        -- dots per map: a longer route has them further apart
local ONE_PLACE = 25        -- yards: rows this close share a number
local dotPool, badgePool, shown = {}, {}, {}
local drawnKey

-- The next stops: { { wp, n = "1" }, ... }, from NOW on. Rows in one place are one stop.
function R.Stops(step, max)
  local plan, now, near = ns.NowRow(step)
  local out = {}
  if not (plan and now) then return out end
  local rows = ns.UpNext(step, plan, now, near, 14)
  table.insert(rows, 1, now)
  for _, i in ipairs(rows) do
    local wps = ns.RowWaypoints(step, plan, i)
    local wp = wps and wps[1]
    if wp and wp[1] then
      local last = out[#out]
      local gap = last and Dist(last.wp, wp)
      if not (gap and gap <= ONE_PLACE) then
        if #out >= max then break end
        out[#out + 1] = { wp = wp }
      end
    end
  end
  return out
end

-- A waypoint on a map (0-1), which may be off its edge; nil when it can't be placed there.
local function On(map, wp)
  if wp[1] == map then return wp[2] / 100, wp[3] / 100 end
  return HBD:TranslateZoneCoordinates(wp[2] / 100, wp[3] / 100, wp[1], map, true)
end

-- The part of a line that's on the map (0-1), or nil when none of it is.
function R.Clip(x1, y1, x2, y2)
  local from, to = 0, 1
  local dx, dy = x2 - x1, y2 - y1
  for _, c in ipairs({ { -dx, x1 }, { dx, 1 - x1 }, { -dy, y1 }, { dy, 1 - y1 } }) do
    local p, q = c[1], c[2]
    if p == 0 then
      if q < 0 then return nil end
    elseif p < 0 then from = math.max(from, q / p)
    else to = math.min(to, q / p) end
  end
  if from >= to then return nil end
  return x1 + dx * from, y1 + dy * from, x1 + dx * to, y1 + dy * to
end

-- The dots between two points on a map, evenly spaced, without the two ends. ratio = height / width.
local function Length(x1, y1, x2, y2, ratio) return math.sqrt((x2 - x1) ^ 2 + ((y2 - y1) * ratio) ^ 2) end
function R.Line(x1, y1, x2, y2, ratio, spacing)
  local out = {}
  local dx, dy = x2 - x1, y2 - y1
  local n = math.floor(Length(x1, y1, x2, y2, ratio) / spacing)
  for k = 1, n - 1 do
    local x, y = x1 + dx * k / n, y1 + dy * k / n
    if x > 0 and x < 1 and y > 0 and y < 1 then out[#out + 1] = { x, y } end
  end
  return out
end

local function Dot()
  local f = table.remove(dotPool)
  if not f then
    f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(5, 5)
    f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture(DOT)
    f:EnableMouse(false)
  end
  local r, g, b = ns.UI.Accent()
  f.tex:SetVertexColor(r, g, b, 0.85)
  shown[#shown + 1] = f
  return f
end

-- The number sits beside the place, so it doesn't cover the ! or ? there.
local function Badge(text)
  local f = table.remove(badgePool)
  if not f then
    f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(16, 16)
    f.back = f:CreateTexture(nil, "ARTWORK"); f.back:SetTexture(DOT); f.back:SetVertexColor(0.05, 0.05, 0.08, 0.9)
    f.back:SetPoint("CENTER", 12, 10)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.text:SetPoint("CENTER", f.back, "CENTER", 0, 0)
    f:EnableMouse(false)
    f.isBadge = true
  end
  f.text:SetText(text)
  f.back:SetSize(math.max(18, 12 + 5 * #text), 18)
  shown[#shown + 1] = f
  return f
end

function R.Clear()
  if Pins then Pins:RemoveAllWorldMapIcons(ROUTE) end
  for _, f in ipairs(shown) do
    f:Hide()
    if rawget(f, "isBadge") then badgePool[#badgePool + 1] = f else dotPool[#dotPool + 1] = f end
  end
  wipe(shown)
  drawnKey = nil
end

function R.Draw(force)
  if not (Pins and HBD and ns.db and ns.char and ns.route) then return end
  local step = ns.route[ns.ViewIndex()]
  local stops = ns.db.routeLine ~= false and step and R.Stops(step, ROUTE_STOPS) or {}
  if #stops == 0 then if drawnKey then R.Clear() end; return end
  -- From you, when it's the step you're on.
  local me = step == ns.route[ns.CurrentIndex()] and Me() or nil
  local points = {}
  if me then points[1] = { wp = me, you = true } end
  for i, st in ipairs(stops) do st.n = i; points[#points + 1] = st end
  local keys = {}
  for _, p in ipairs(points) do
    local f = p.you and "%d:%.0f:%.0f" or "%d:%.1f:%.1f" -- redrawn once you've walked 1% of the map
    keys[#keys + 1] = f:format(p.wp[1], p.wp[2], p.wp[3])
  end
  local key = table.concat(keys, "|")
  if key == drawnKey and not force then return end
  R.Clear()
  drawnKey = key
  local level = ns.QuestMap.LevelType("PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
  local maps, done = {}, {}
  for _, p in ipairs(points) do if not done[p.wp[1]] then done[p.wp[1]] = true; maps[#maps + 1] = p.wp[1] end end
  for _, map in ipairs(maps) do
    local w, h = HBD:GetZoneSize(map)
    local ratio = w and h and w > 0 and h > 0 and h / w or 2 / 3
    local legs, total = {}, 0
    for i = 2, #points do
      local a, b = points[i - 1].wp, points[i].wp
      if a[1] == map or b[1] == map then
        local x1, y1 = On(map, a)
        local x2, y2 = On(map, b)
        if x1 and y1 and x2 and y2 then x1, y1, x2, y2 = R.Clip(x1, y1, x2, y2) else x1 = nil end
        if x1 then
          legs[#legs + 1] = { x1, y1, x2, y2 }
          total = total + Length(x1, y1, x2, y2, ratio)
        end
      end
    end
    local spacing = math.max(SPACING, total / MAX_LINE)
    for _, l in ipairs(legs) do
      for _, p in ipairs(R.Line(l[1], l[2], l[3], l[4], ratio, spacing)) do
        Pins:AddWorldMapIconMap(ROUTE, Dot(), map, p[1], p[2], 0, level)
      end
    end
    -- One number per place: a place you come back to shows both ("1, 4").
    local spots = {}
    for _, st in ipairs(stops) do
      if st.wp[1] == map then
        local home
        for _, sp in ipairs(spots) do
          local gap = Dist(sp.wp, st.wp)
          if gap and gap <= ONE_PLACE then home = sp; break end
        end
        if home then home.text = home.text .. ", " .. st.n else spots[#spots + 1] = { wp = st.wp, text = tostring(st.n) } end
      end
    end
    for _, sp in ipairs(spots) do
      Pins:AddWorldMapIconMap(ROUTE, Badge(sp.text), map, sp.wp[2] / 100, sp.wp[3] / 100, 0)
    end
  end
end

-- Only while the map is open: it follows you as you walk, and nobody sees it otherwise.
local function Update()
  if WorldMapFrame and WorldMapFrame.IsShown and not WorldMapFrame:IsShown() then return end
  R.Draw()
end

ns.On("Login", function()
  if WorldMapFrame and WorldMapFrame.HookScript then
    WorldMapFrame:HookScript("OnShow", function() R.Draw(true) end)
  end
end)
ns.On("Refresh", Update)
ns.On("SettingsChanged", function() drawnKey = drawnKey and "" or nil; Update() end)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(2, ns.PerfWrap("ticker: route line", function()
    if WorldMapFrame and WorldMapFrame:IsShown() then pcall(R.Draw) end
  end))
end
