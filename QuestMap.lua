-- Coffey's Leveling Guide quest map: pins for your route on the world map and minimap, the way
-- quest addons draw them. A ! where the stop you're on picks up a quest (grey while it waits for a
-- level or an earlier quest), a ? where each quest in your log is handed in (gold when it's
-- ready), and a ring over the area of each objective you still need. Mob tooltips say which
-- quest objective a mob counts for. Everything comes from the guide's own route data; Questie,
-- when installed, adds turn-ins for quests off the route.
local ADDON, ns = ...

local Pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
local Q = {}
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

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local pool, shown = {}, {}
local lastKey

local function PinTooltip(pin)
  local i = pin.info
  if not i then return end
  GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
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

function Q.Update(force)
  if not (Pins and ns.db and ns.char) then return end
  if not ns.db.questPins then if lastKey then Q.Clear() end; return end
  local specs = Q.Specs()
  -- Areas under the ! and ? icons.
  table.sort(specs, function(a, b)
    if (a.kind == "area") ~= (b.kind == "area") then return a.kind == "area" end
    return a.key < b.key
  end)
  local keys = {}
  for i, sp in ipairs(specs) do keys[i] = sp.key end
  local key = table.concat(keys, "|")
  if key == lastKey and not force then return end
  Q.Clear()
  lastKey = key
  for _, sp in ipairs(specs) do
    local wpin = Acquire(); Dress(wpin, sp, true)
    Pins:AddWorldMapIconMap(OWNER, wpin, sp.map, sp.x, sp.y, HBD_PINS_WORLDMAP_SHOW_PARENT or 1)
    shown[#shown + 1] = wpin
    local mpin = Acquire(); Dress(mpin, sp, false)
    -- Ready turn-ins stay on the minimap's edge when far away; the rest only show nearby.
    Pins:AddMinimapIconMap(OWNER, mpin, sp.map, sp.x, sp.y, false, sp.kind == "turnin" and sp.ready)
    shown[#shown + 1] = mpin
  end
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

-- Does a plan row's place label ("Young wolves", "Spitelash naga") name this mob?
local function LabelNames(label, mob)
  if not label or label == "" then return false end
  local l = label:lower()
  if l == mob or mob:find(l, 1, true) then return true end
  local s = Singular(l)
  return #s >= 4 and mob:find(s, 1, true) ~= nil
end

-- The quests and objectives in your log a mob counts for: kill objectives by name, item
-- objectives when the route's row for them names the mob in its place.
function Q.MobLines(mobName)
  if not mobName then return nil end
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
          if (s.act == "collect" or s.act == "kill") and s.wp and LabelNames(s.wp[4], mob) then
            for _, o in ipairs(list) do
              if not o.done then
                local named = not s.obj
                for _, n in ipairs(s.obj or {}) do if o.name and o.name:find(n:lower(), 1, true) then named = true end end
                if named then hits[#hits + 1] = o end
              end
            end
            break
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

local function TooltipHas(tt, text)
  local name = tt.GetName and tt:GetName()
  if not name then return false end
  for i = 2, tt:NumLines() or 0 do
    local fs = _G[name .. "TextLeft" .. i]
    local t = fs and fs:GetText()
    if t and t:find(text, 1, true) then return true end
  end
  return false
end

local function OnUnitTooltip(tt)
  if not (ns.db and ns.db.mobTooltips and tt and tt.GetUnit) then return end
  local _, unit = tt:GetUnit()
  if not unit or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local lines = Q.MobLines(UnitName(unit))
  if not lines then return end
  local added = false
  for _, q in ipairs(lines) do
    -- The game may already list the quest (newer clients do): then leave it be.
    if not TooltipHas(tt, q.title) then
      tt:AddLine(q.title, 1, 0.82, 0)
      for _, o in ipairs(q.objectives) do
        local text = (o.name or "?"):gsub("^%l", string.upper)
        if o.need and o.need > 1 then text = text .. (": %d/%d"):format(o.have or 0, o.need) end
        tt:AddLine("  - " .. text, 0.85, 0.85, 0.85)
      end
      added = true
    end
  end
  if added then tt:Show() end
end

local function InstallTooltip()
  local done = false
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    done = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit,
      function(tt) pcall(OnUnitTooltip, tt) end)
  end
  if not done and GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(t) pcall(OnUnitTooltip, t) end)
  end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
ns.On("Login", InstallTooltip)
ns.On("Refresh", function() Q.Update() end)
ns.On("SettingsChanged", function() Q.Update(true) end)
