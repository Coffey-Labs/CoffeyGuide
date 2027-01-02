-- Coffey's Leveling Guide quest map: pins for your route on the world map and minimap, the way
-- quest addons draw them. A ! where the stop you're on picks up a quest (grey while it waits for a
-- level or an earlier quest), a ? where each quest in your log is handed in (gold when it's
-- ready), and a ring over the area of each objective you still need. With QuestieDB enabled, a
-- dot for every spawn of the mobs and objects your objectives need and a shaded area over each
-- group of them (QuestSpawns.lua). Mob tooltips say which quest objective a mob counts for.
local ADDON, ns = ...

local Pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
local Q = {}
local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
local spawnKey -- set while spawn dots are shown (the spawn section below)
ns.QuestMap = Q

local OWNER = {}  -- the HereBeDragons pin owner for quest pins (waypoint pins have their own)
local AVAIL = "Interface\\GossipFrame\\AvailableQuestIcon"
local TURNIN = "Interface\\GossipFrame\\ActiveQuestIcon"
local AREA = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Arrow\\pin_area"
local SIZES = { accept = { 20, 14 }, turnin = { 20, 14 }, area = { 26, 18 } } -- world map, minimap

---------------------------------------------------------------------------
-- Which pins: for quests in your log, their turn-in and open objectives anywhere on the route;
-- for the stop you're on, its open pickups.
---------------------------------------------------------------------------
local function Title(id, row)
  local t = ns.logIDs[id]
  return type(t) == "string" and t or (row and row.quest and row.quest[1]) or "Quest"
end

function Q.Specs()
  local out = {}
  local function add(kind, wp, id, info)
    if not (wp and wp[1] and wp[2] and wp[3]) then return end
    info.kind, info.map, info.x, info.y, info.id = kind, wp[1], wp[2] / 100, wp[3] / 100, id
    info.key = kind .. ":" .. id .. ":" .. wp[1] .. ":" .. wp[2] .. ":" .. wp[3] .. ":" .. (info.ready and "r" or "") .. (info.grey and "g" or "")
    out[#out + 1] = info
  end
  local skip = ns.char.skipQuest or {}
  for id in pairs(ns.logIDs) do
    if not skip[id] then
      local ready = ns.QuestReady(id)
      local t = ns.TurninFor(id)
      if t and t.wp then
        add("turnin", t.wp, id, { ready = ready, grey = not ready, title = Title(id), npc = t.npc, step = t.step })
      end
      if not ready then
        for _, e in ipairs(ns.QuestRows(id) or {}) do
          local s = e.row
          if (s.act == "kill" or s.act == "collect" or s.act == "use") and s.wp and not ns.SubDone(e.step, s) then
            add("area", s.wp, id, { title = Title(id, s), row = s, step = e.step })
          end
        end
      end
    end
  end
  local step = ns.route[ns.CurrentIndex()]
  local plan, _, _, missed, waiting = ns.PlanProgress(step)
  for i, s in ipairs(plan or {}) do
    local id = s.quest and s.quest[2]
    if s.act == "accept" and id and s.wp and not skip[id] and not ns.SubDone(step, s) and not (missed and missed[i]) then
      add("accept", s.wp, id, { title = s.quest[1], npc = s.npc, row = s, step = step,
        grey = waiting and waiting[i] and true or false, why = type(waiting and waiting[i]) == "string" and waiting[i] or nil })
    end
  end
  return out
end

-- One NPC often has several quests for you, and their pins would sit on top of each other: they
-- become one pin that lists them all. It wears the mark that matters most, as the game does over an
-- NPC's head: a gold ? if anything is ready, then !, then the grey ones.
local SAME_SPOT, SAME_NPC = 0.0015, 0.01 -- of the map's size
local function Rank(sp)
  if sp.kind == "turnin" then return sp.ready and 4 or 1 end
  return sp.grey and 2 or 3
end
function Q.Merge(specs)
  local out, groups = {}, {}
  for _, sp in ipairs(specs) do
    local home
    if sp.kind ~= "area" then
      for _, g in ipairs(groups) do
        local dx, dy = math.abs(g.map - sp.map) > 0 and 1 or math.abs(g.x - sp.x), math.abs(g.y - sp.y)
        local reach = (sp.npc and sp.npc == g.npc) and SAME_NPC or SAME_SPOT
        if dx <= reach and dy <= reach then home = g; break end
      end
    end
    if home then home[#home + 1] = sp
    else
      local g = { sp, map = sp.map, x = sp.x, y = sp.y, npc = sp.npc }
      out[#out + 1] = g
      if sp.kind ~= "area" then groups[#groups + 1] = g end
    end
  end
  for i, g in ipairs(out) do
    table.sort(g, function(a, b)
      local ra, rb = Rank(a), Rank(b)
      if ra ~= rb then return ra > rb end
      return a.key < b.key
    end)
    local top = g[1]
    top.others = nil
    for j = 2, #g do top.others = top.others or {}; top.others[j - 1] = g[j] end
    out[i] = top
  end
  return out
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local pool, shown = {}, {}
local lastKey

local function QuestLines(i)
  GameTooltip:AddLine(i.title or "Quest", 1, 0.82, 0)
  if i.kind == "accept" then
    GameTooltip:AddLine("Pick up" .. (i.npc and (" from " .. i.npc) or ""), 1, 1, 1)
    if i.why then GameTooltip:AddLine("Available " .. i.why, 0.6, 0.6, 0.6) end
  elseif i.kind == "turnin" then
    GameTooltip:AddLine((i.ready and "Ready: hand it in" or "Hand it in") .. (i.npc and (" to " .. i.npc) or ""),
      i.ready and 0.3 or 1, i.ready and 0.9 or 1, i.ready and 0.3 or 1)
  end
  if i.kind ~= "accept" then
    for _, o in ipairs(ns.logObjectives[i.id] or {}) do
      local text = o.name and (o.name:gsub("^%l", string.upper)) or "?"
      if o.need and o.need > 1 then text = text .. (": %d/%d"):format(o.have or 0, o.need) end
      if o.done then GameTooltip:AddLine("  " .. text, 0.5, 0.5, 0.5) else GameTooltip:AddLine("  " .. text, 0.9, 0.9, 0.9) end
    end
  end
  if i.row and i.kind == "area" then
    local text = ns.SubText(i.row):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    GameTooltip:AddLine(text, 0.75, 0.75, 0.75, true)
  end
  if i.step and i.step.title then GameTooltip:AddLine(i.step.title, 0.55, 0.55, 0.55) end
end

local function PinTooltip(pin)
  local i = pin.info
  if not i then return end
  GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
  QuestLines(i)
  for _, o in ipairs(i.others or {}) do QuestLines(o) end
  if pin.world then GameTooltip:AddLine("Click: arrow here", 0.5, 0.5, 0.5) end
  GameTooltip:Show()
end

local function Acquire()
  local pin = table.remove(pool)
  if not pin then
    pin = CreateFrame("Button", nil, UIParent)
    pin.tex = pin:CreateTexture(nil, "ARTWORK")
    pin.tex:SetAllPoints()
    pin:SetScript("OnEnter", PinTooltip)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:SetScript("OnClick", function(self)
      local i = self.info
      if not (self.world and i) then return end
      local label = (i.kind == "turnin" and (i.npc or i.title)) or (i.kind == "accept" and (i.npc or i.title)) or i.title
      ns.Fire("SetWaypoints", { id = "pin:" .. i.key, title = i.title, wp = { { i.map, i.x * 100, i.y * 100, label } } }, true)
    end)
  end
  return pin
end

local function Dress(pin, info, world)
  pin.info, pin.world = info, world
  local size = SIZES[info.kind][world and 1 or 2]
  pin:SetSize(size, size)
  pin:EnableMouse(true)
  local tex = pin.tex
  tex:SetDesaturated(false); tex:SetVertexColor(1, 1, 1, 1)
  if info.kind == "area" then
    tex:SetTexture(AREA)
    local r, g, b = ns.UI.Accent()
    tex:SetVertexColor(r, g, b, 0.9)
  else
    tex:SetTexture(info.kind == "accept" and AVAIL or TURNIN)
    if info.grey then tex:SetDesaturated(true); tex:SetVertexColor(0.85, 0.85, 0.85, 0.9) end
  end
end

function Q.Clear()
  if Pins then Pins:RemoveAllWorldMapIcons(OWNER); Pins:RemoveAllMinimapIcons(OWNER) end
  for _, pin in ipairs(shown) do pin:Hide(); pin.info = nil; pool[#pool + 1] = pin end
  wipe(shown)
  lastKey = nil
end

-- The guide works without QuestieDB, so it's mentioned once (per account), the first time it would
-- have added something: an objective on the map with no spawn dots.
function Q.MentionQuestieDB(specs)
  if ns.db.questieDBTold or ns.db.questSpawns == false or not ns.Spawns then return end
  local st = ns.Spawns.Status()
  if st == "ok" or st == "questie" then return end
  for _, sp in ipairs(specs) do
    if sp.kind == "area" then
      ns.db.questieDBTold = true
      ns.Print("Optional: with the QuestieDB add-on, the map also shows a dot for every spawn your quests need. The guide works without it. "
        .. ns.Spawns.StatusText())
      return
    end
  end
end

function Q.Update(force)
  if not (Pins and ns.db and ns.char) then return end
  if Q.UpdateSpawns then Q.UpdateSpawns(force) end
  if not ns.db.questPins then if lastKey then Q.Clear() end; return end
  local specs = Q.Merge(Q.Specs())
  Q.MentionQuestieDB(specs)
  -- The minimap only gets pins on the map you're on (and ready turn-ins, which sit on its edge
  -- from anywhere): HereBeDragons moves every minimap pin each frame you move.
  local pmap = HBD and HBD:GetPlayerZone()
  local spawned = {}
  if ns.Spawns and spawnKey then for _, it in ipairs(ns.Spawns.Open()) do spawned[it.quest] = true end end
  -- Areas under the ! and ? icons.
  table.sort(specs, function(a, b)
    if (a.kind == "area") ~= (b.kind == "area") then return a.kind == "area" end
    return a.key < b.key
  end)
  local keys = { tostring(pmap) }
  for _, sp in ipairs(specs) do
    keys[#keys + 1] = sp.key .. (spawned[sp.id] and "s" or "")
    for _, o in ipairs(sp.others or {}) do keys[#keys + 1] = "+" .. o.key end
  end
  local key = table.concat(keys, "|")
  if key == lastKey and not force then return end
  Q.Clear()
  lastKey = key
  for _, sp in ipairs(specs) do
    local wpin = Acquire(); Dress(wpin, sp, true)
    Pins:AddWorldMapIconMap(OWNER, wpin, sp.map, sp.x, sp.y, HBD_PINS_WORLDMAP_SHOW_PARENT or 1)
    shown[#shown + 1] = wpin
    local edge = sp.kind == "turnin" and sp.ready
    local mini = edge or (sp.map == pmap and not (sp.kind == "area" and spawned[sp.id]))
    if mini then
      local mpin = Acquire(); Dress(mpin, sp, false)
      -- Ready turn-ins stay on the minimap's edge when far away; the rest only show nearby.
      Pins:AddMinimapIconMap(OWNER, mpin, sp.map, sp.x, sp.y, false, edge)
      shown[#shown + 1] = mpin
    end
  end
end


---------------------------------------------------------------------------
-- Spawns (from QuestieDB when it's enabled): a dot for each place a mob, object or item drop for
-- an open objective spawns, and a shaded area over each group of them, on the zone's map; the
-- nearest dots on the minimap. Questie draws its own when it's running, so then we don't.
---------------------------------------------------------------------------
local DOT = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Arrow\\pin_dot"
local SHADE = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Arrow\\pin_shade"
local SPAWNS = {}           -- HereBeDragons owner for spawn pins
local MAX_DOTS = 120        -- per objective and map (spread evenly over the list)
local MAX_MINI = 20         -- minimap dots, nearest first
local LINK = 70             -- yards: spawns closer than this share a shaded area
local dotPool, shadePool, spawnShown, shades = {}, {}, {}, {}

local function QuestieRunning() return ns.Spawns.AddOnLoaded("Questie") end

local function Sample(pts, max)
  if #pts <= max then return pts end
  local out, step = {}, #pts / max
  for i = 0, max - 1 do out[#out + 1] = pts[math.floor(i * step) + 1] end
  return out
end

-- Group spawns that are close together; each group gets one shaded area around it.
function Q.Clusters(pts, w, h)
  local n, parent = #pts, {}
  local function find(i)
    while parent[i] ~= i do parent[i] = parent[parent[i]]; i = parent[i] end
    return i
  end
  for i = 1, n do parent[i] = i end
  for i = 1, n do
    for j = i + 1, n do
      local dx, dy = (pts[i][1] - pts[j][1]) * w, (pts[i][2] - pts[j][2]) * h
      if dx * dx + dy * dy < LINK * LINK then
        local a, b = find(i), find(j)
        if a ~= b then parent[a] = b end
      end
    end
  end
  local groups, list = {}, {}
  for i = 1, n do local r = find(i); groups[r] = groups[r] or {}; table.insert(groups[r], pts[i]) end
  for _, g in pairs(groups) do
    local cx, cy = 0, 0
    for _, p in ipairs(g) do cx, cy = cx + p[1], cy + p[2] end
    cx, cy = cx / #g, cy / #g
    local r = 0
    for _, p in ipairs(g) do
      local dx, dy = (p[1] - cx) * w, (p[2] - cy) * h
      r = math.max(r, math.sqrt(dx * dx + dy * dy))
    end
    r = math.max(r + 30, 45)
    list[#list + 1] = { x = cx, y = cy, rx = r / w, ry = r / h, n = #g }
  end
  return list
end

local function SpawnTooltip(pin)
  local i = pin.info
  if not i then return end
  GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
  GameTooltip:AddLine(i.title or "Quest", 1, 0.82, 0)
  local verb = (i.kind == "kill" and "Kill") or (i.kind == "item" and "Collect") or (i.kind == "object" and "Use")
    or (i.kind == "explore" and "Go to") or "Objective"
  local text = verb .. ": " .. (i.name or "?")
  local o = ns.Spawns.LogFor(i.quest, i.index) -- counts as of now, not when the dots were drawn
  if o and o.need and o.need > 1 then text = text .. (" %d/%d"):format(o.have or 0, o.need) end
  GameTooltip:AddLine(text, 0.9, 0.9, 0.9)
  if i.source and i.source ~= i.name then
    GameTooltip:AddLine((i.kind == "item" and "From: " or "") .. i.source, 0.7, 0.7, 0.7)
  end
  if pin.world then GameTooltip:AddLine("Click: arrow here", 0.5, 0.5, 0.5) end
  GameTooltip:Show()
end

local function Dot(info, world)
  local pin = table.remove(dotPool)
  if not pin then
    pin = CreateFrame("Button", nil, UIParent)
    pin.tex = pin:CreateTexture(nil, "ARTWORK")
    pin.tex:SetAllPoints()
    pin.tex:SetTexture(DOT)
    pin:SetScript("OnEnter", SpawnTooltip)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:SetScript("OnClick", function(self)
      local i = self.info
      if not (self.world and i) then return end
      ns.Fire("SetWaypoints", { id = "pin:spawn:" .. i.quest .. ":" .. i.map .. ":" .. i.x .. ":" .. i.y, title = i.title,
        wp = { { i.map, i.x * 100, i.y * 100, i.source or i.name } } }, true)
    end)
  end
  pin.info, pin.world, pin.isShade = info, world, false
  local size = world and 10 or 8
  pin:SetSize(size, size)
  pin:EnableMouse(true)
  local r, g, b = ns.UI.Accent()
  pin.tex:SetVertexColor(math.min(1, r * 0.6 + 0.4), math.min(1, g * 0.6 + 0.4), math.min(1, b * 0.6 + 0.4), 1)
  spawnShown[#spawnShown + 1] = pin
  return pin
end

local function Shade(c)
  local f = table.remove(shadePool)
  if not f then
    f = CreateFrame("Frame", nil, UIParent)
    f.tex = f:CreateTexture(nil, "BACKGROUND")
    f.tex:SetAllPoints()
    f.tex:SetTexture(SHADE)
    f:EnableMouse(false)
  end
  f.rx, f.ry = c.rx, c.ry
  f:SetSize(24, 24)
  local r, g, b = ns.UI.Accent()
  f.tex:SetVertexColor(r, g, b, 0.32)
  f.isShade = true
  spawnShown[#spawnShown + 1] = f
  shades[#shades + 1] = f
  return f
end

local function Release(list)
  for _, f in ipairs(list) do
    f:Hide(); f.info = nil
    if f.isShade then shadePool[#shadePool + 1] = f else dotPool[#dotPool + 1] = f end
  end
  wipe(list)
end

local miniShown, miniAt = {}, nil -- minimap dots, and where you were when they were picked
local dotInfos = {}               -- every world dot's info, to pick the minimap's from

local function ClearMini()
  if Pins then Pins:RemoveAllMinimapIcons(SPAWNS) end
  Release(miniShown)
  miniAt = nil
end

local function ClearSpawns()
  if Pins then Pins:RemoveAllWorldMapIcons(SPAWNS) end
  Release(spawnShown); wipe(shades); wipe(dotInfos)
  ClearMini()
  spawnKey = nil
end
Q.ClearSpawns = ClearSpawns

-- Shaded areas are sized in map units, so they grow and shrink as you zoom the world map.
function Q.SizeShades()
  local canvas = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
  if not canvas or #shades == 0 then return end
  local cw, ch = canvas:GetWidth(), canvas:GetHeight()
  if not (cw and ch and cw > 0) then return end
  for _, f in ipairs(shades) do
    local p = f:GetParent()
    if p and p ~= UIParent then
      local s = p:GetScale() or 1
      if s <= 0 then s = 1 end
      f:SetSize(math.max(8, f.rx * 2 * cw / s), math.max(8, f.ry * 2 * ch / s))
    end
  end
end

local sizer = CreateFrame("Frame")
sizer:Hide()
local sinceSize = 0
ns.PerfFrame("MapShades", sizer)
sizer:SetScript("OnUpdate", function(_, e)
  sinceSize = sinceSize + e
  if sinceSize < 0.1 then return end
  sinceSize = 0
  Q.SizeShades()
end)

-- Spawn groups don't depend on where you are: worked out once per objective and map.
local clusterCache = setmetatable({}, { __mode = "k" })
local function ClustersFor(e, map, pts)
  local byMap = clusterCache[e]
  if not byMap then byMap = {}; clusterCache[e] = byMap end
  if not byMap[map] then
    local w, h
    if HBD then w, h = HBD:GetZoneSize(map) end
    if not (w and h and w > 0 and h > 0) then w, h = 1000, 1000 end
    byMap[map] = Q.Clusters(Sample(pts, 300), w, h)
  end
  return byMap[map]
end
Q.ClustersFor = ClustersFor

-- Shaded areas under the dots, when the map knows that pin level.
local function LevelType(name)
  local m = WorldMapFrame and WorldMapFrame.pinFrameLevelsManager
  local types = type(m) == "table" and m.frameLevelTypes
  return type(types) == "table" and types[name] ~= nil and name or nil
end
Q.LevelType = LevelType

-- The minimap shows the dots nearest you: picked again once you've walked a fair way.
local MOVE = 80
function Q.UpdateMiniSpawns(force)
  if not (Pins and HBD) then return end
  local pmap = HBD:GetPlayerZone()
  local px, py = HBD:GetPlayerZonePosition()
  if miniAt and not force and pmap == miniAt[1] and px and miniAt[2] then
    local d = HBD.GetZoneDistance and HBD:GetZoneDistance(pmap, px, py, pmap, miniAt[2], miniAt[3])
    if d and d < MOVE then return end
  end
  ClearMini()
  miniAt = { pmap, px, py }
  if not (pmap and px) then return end
  local w, h = HBD:GetZoneSize(pmap)
  if not (w and h and w > 0 and h > 0) then w, h = 1000, 1000 end
  local near = {}
  for _, info in ipairs(dotInfos) do
    if info.map == pmap then
      local dx, dy = (info.x - px) * w, (info.y - py) * h
      near[#near + 1] = { d = dx * dx + dy * dy, info = info }
    end
  end
  table.sort(near, function(a, b) return a.d < b.d end)
  for i = 1, math.min(MAX_MINI, #near) do
    local info = near[i].info
    local pin = Dot(info, false)
    table.remove(spawnShown) -- Dot() listed it with the world pins; it belongs with the minimap's
    miniShown[#miniShown + 1] = pin
    Pins:AddMinimapIconMap(SPAWNS, pin, info.map, info.x, info.y, false, false)
  end
end

function Q.UpdateSpawns(force)
  local S = ns.Spawns
  local want = Pins and ns.db.questPins and ns.db.questSpawns ~= false and S and S.Available() and not QuestieRunning()
  if not want then if spawnKey then ClearSpawns() end; return end
  local open = S.Open()
  local keys = {}
  for _, it in ipairs(open) do keys[#keys + 1] = it.quest .. ":" .. it.index end
  local key = table.concat(keys, ",")
  if key == spawnKey and not force then Q.UpdateMiniSpawns(); return end
  ClearSpawns()
  spawnKey = key
  local shadeLevel = LevelType("PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
  for _, it in ipairs(open) do
    local e = it.obj
    local title = ns.logIDs[it.quest]
    title = type(title) == "string" and title or "Quest"
    for map, pts in pairs(e.points) do
      for _, c in ipairs(ClustersFor(e, map, pts)) do
        Pins:AddWorldMapIconMap(SPAWNS, Shade(c), map, c.x, c.y, 0, shadeLevel)
      end
      for _, p in ipairs(Sample(pts, MAX_DOTS)) do
        local info = { quest = it.quest, index = it.index, title = title, kind = e.kind, name = e.name, source = p[3],
          map = map, x = p[1], y = p[2] }
        dotInfos[#dotInfos + 1] = info
        Pins:AddWorldMapIconMap(SPAWNS, Dot(info, true), map, p[1], p[2], 0)
      end
    end
  end
  Q.UpdateMiniSpawns(true)
  Q.SizeShades()
end

---------------------------------------------------------------------------
-- Mob tooltips: "Threat from Below  Naga Spinefin 3/9"
---------------------------------------------------------------------------
local function Singular(word)
  if word:sub(-3) == "ves" then return word:sub(1, -4) .. "f" end
  if word:sub(-3) == "ies" then return word:sub(1, -4) .. "y" end
  if word:sub(-1) == "s" and word:sub(-2) ~= "ss" then return word:sub(1, -2) end
  return word
end

-- Does a plan row's place label ("Young wolves", "Spitelash naga") name this mob? "exact" when it's
-- the mob's whole name, "part" when it's only in it ("Panthers" and a Young Panther): a guess.
local function LabelNames(label, mob)
  if not label or label == "" then return nil end
  local l = label:lower()
  local s = Singular(l)
  if l == mob or s == mob then return "exact" end
  if mob:find(l, 1, true) or (#s >= 4 and mob:find(s, 1, true)) then return "part" end
end

-- The quests and objectives in your log a mob counts for: by the objective's name, else when the
-- route's row for it names the mob in its place. A name that only fits in part is a guess, so it
-- doesn't count for a kill objective ("Panther slain": the log names its mob), nor for one whose mobs
-- QuestieDB knows when the guid says which mob this is (NpcLines had the answer).
function Q.MobLines(mobName, guid)
  mobName = ns.Plain(mobName)
  if not mobName then return nil end
  local S = ns.Spawns
  local byID = S and S.Known and S.Available() and S.NpcID(guid) ~= nil
  local mob = mobName:lower()
  local out
  for id, list in pairs(ns.logObjectives) do
    if not ns.QuestReady(id) then
      local hits = {}
      for _, o in ipairs(list) do
        if not o.done and o.name and o.name ~= "" and (o.name == mob or o.name == Singular(mob) or Singular(o.name) == mob) then
          hits[#hits + 1] = o
        end
      end
      if #hits == 0 then
        for _, e in ipairs(ns.QuestRows(id) or {}) do
          local s = e.row
          local fits = (s.act == "collect" or s.act == "kill") and s.wp and LabelNames(s.wp[4], mob)
          if fits then
            local known = fits == "part" and byID and S.Known(id) or {}
            for _, o in ipairs(list) do
              if not (o.done or (fits == "part" and o.slain) or known[o]) then
                local named = not s.obj
                for _, n in ipairs(s.obj or {}) do if o.name and o.name:find(n:lower(), 1, true) then named = true end end
                if named then hits[#hits + 1] = o end
              end
            end
            if #hits > 0 then break end
          end
        end
      end
      if #hits > 0 then
        out = out or {}
        out[#out + 1] = { title = Title(id), objectives = hits }
      end
    end
  end
  return out
end

-- By the creature's ID, when QuestieDB knows which objectives it counts for (exact, also for
-- item drops).
function Q.NpcLines(guid)
  local S = ns.Spawns
  local npc = S and S.NpcID(guid)
  local hits = S and S.Available() and S.ForNpc(npc)
  if not hits then return nil end
  local out, byQuest = {}, {}
  for _, it in ipairs(hits) do
    local q = byQuest[it.quest]
    if not q then
      q = { title = Title(it.quest), objectives = {} }
      byQuest[it.quest] = q
      out[#out + 1] = q
    end
    local o = it.log or { name = it.obj.name }
    q.objectives[#q.objectives + 1] = o
    if ns.db.dropChance and it.obj.item then
      q.drops = q.drops or {}
      q.drops[o] = S.DropText(S.DropChance(it.obj.item, npc))
    end
  end
  return out
end

local function TooltipHas(tt, text)
  local name = tt.GetName and tt:GetName()
  if not name then return false end
  for i = 2, tt:NumLines() or 0 do
    local fs = _G[name .. "TextLeft" .. i]
    local t = ns.Plain(fs and fs:GetText())
    if t and t:find(text, 1, true) then return true end
  end
  return false
end

local function OnUnitTooltip(tt)
  if not (ns.db and ns.db.mobTooltips and tt and tt.GetUnit) then return end
  local _, unit = tt:GetUnit()
  unit = ns.Plain(unit)
  if not unit or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local lines = Q.NpcLines(UnitGUID and UnitGUID(unit)) or Q.MobLines(UnitName(unit), UnitGUID and UnitGUID(unit))
  if not lines then return end
  local added = false
  for _, q in ipairs(lines) do
    -- The game may already list the quest (newer clients do): then leave it be.
    if not TooltipHas(tt, q.title) then
      tt:AddLine(q.title, 1, 0.82, 0)
      for _, o in ipairs(q.objectives) do
        local text = (o.name or "?"):gsub("^%l", string.upper)
        if o.need and o.need > 1 then text = text .. (": %d/%d"):format(o.have or 0, o.need) end
        local drop = q.drops and q.drops[o]
        tt:AddLine("  - " .. text .. (drop and ("  |cff9a9a9a(" .. drop .. " drop)|r") or ""), 0.85, 0.85, 0.85)
      end
      added = true
    elseif q.drops then
      for _, o in ipairs(q.objectives) do
        local drop = q.drops[o]
        if drop then tt:AddLine("  " .. (o.name or "?"):gsub("^%l", string.upper) .. ": " .. drop .. " drop", 0.6, 0.6, 0.6); added = true end
      end
    end
  end
  if added then tt:Show() end
end

Q._tooltip = OnUnitTooltip -- for the test harness

local function InstallTooltip()
  local done = false
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    done = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit,
      ns.PerfWrap("tooltip: mob", function(tt) pcall(OnUnitTooltip, tt) end))
  end
  if not done and GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(t) pcall(OnUnitTooltip, t) end)
  end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(2, ns.PerfWrap("ticker: minimap spawns", function() if spawnKey then pcall(Q.UpdateMiniSpawns) end end))
end

ns.On("Login", function()
  InstallTooltip()
  if WorldMapFrame and WorldMapFrame.HookScript then
    WorldMapFrame:HookScript("OnShow", function() sinceSize = 1; sizer:Show() end)
    WorldMapFrame:HookScript("OnHide", function() sizer:Hide() end)
  end
end)
ns.On("Refresh", function() Q.Update() end)
ns.On("SettingsChanged", function() Q.Update(true) end)
