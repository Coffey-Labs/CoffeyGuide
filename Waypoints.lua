-- Coffey's Leveling Guide waypoints: world map + minimap pins (HereBeDragons) and the guide's own
-- direction arrow, dressed in the colors of the tracker theme you picked. No other addon is needed:
-- /way works like TomTom's when nothing else has claimed it.
local ADDON, ns = ...

local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
local Pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true)

local W = {}
ns.Waypoints = W

local pinPool, activePins = {}, {}
local targets = {}      -- current list of { map, x, y, label }
local targetIndex = 1
local shownID           -- id of what the arrow points at now
local shownStep         -- and the target table it was set from
local autoID            -- the last objective the guide pointed at by itself

local ART = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Arrow\\"
local NEXT_POINT = 15   -- yards: close enough to move on to a target's next point
local ARRIVED = 10      -- yards: close enough to call it arrived

---------------------------------------------------------------------------
-- Pins
---------------------------------------------------------------------------
local function AcquirePin(size)
  local pin = table.remove(pinPool)
  if not pin then
    pin = CreateFrame("Frame", nil, UIParent)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    pin.icon:SetTexture("Interface\\Minimap\\ObjectIcons")
    pin.icon:SetTexCoord(0.5, 0.625, 0, 0.125) -- yellow "!"-style object icon
    pin.num = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.num:SetPoint("BOTTOM", pin, "TOP", 0, -2)
    pin:EnableMouse(true)
    pin:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(self.label or "", 1, 0.82, 0)
      if self.stepTitle then GameTooltip:AddLine(self.stepTitle, 1, 1, 1) end
      GameTooltip:AddLine("Coffey's Leveling Guide", 0.5, 0.5, 0.5)
      GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  pin:SetSize(size, size)
  return pin
end

local function ClearPins()
  if Pins then
    Pins:RemoveAllWorldMapIcons(W)
    Pins:RemoveAllMinimapIcons(W)
  end
  for _, pin in ipairs(activePins) do pin:Hide(); pinPool[#pinPool + 1] = pin end
  wipe(activePins)
end

function W.Set(step, announce)
  ClearPins()
  wipe(targets)
  targetIndex = 1
  shownID, shownStep = step and step.id, step
  if not step or not step.wp then W.UpdateArrowVisibility(); return end

  for i, wp in ipairs(step.wp) do
    local map, x, y, label = wp[1], wp[2], wp[3], wp[4] or step.title
    if map and x and y then
      targets[#targets + 1] = { map = map, x = x / 100, y = y / 100, label = label }
      if ns.db.pins and Pins then
        local wpin = AcquirePin(18)
        wpin.label, wpin.stepTitle = label, step.title
        wpin.num:SetText(#step.wp > 1 and i or "")
        Pins:AddWorldMapIconMap(W, wpin, map, x / 100, y / 100, HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2)
        activePins[#activePins + 1] = wpin
        local mpin = AcquirePin(14)
        mpin.label, mpin.stepTitle = label, step.title
        mpin.num:SetText("")
        Pins:AddMinimapIconMap(W, mpin, map, x / 100, y / 100, true, true)
        activePins[#activePins + 1] = mpin
      end
    end
  end
  if announce and targets[1] then
    ns.Print(("Waypoint: %s (%.1f, %.1f)"):format(targets[1].label or "?", targets[1].x * 100, targets[1].y * 100))
  end
  W.UpdateArrowVisibility()
end

-- What the arrow points at: { label, map, x, y } or nil.
function W.Target() return targets[targetIndex] end

---------------------------------------------------------------------------
-- The arrow
---------------------------------------------------------------------------
-- It wears the tracker theme you picked (Automatic, the class look or a tree): the arrow's facets
-- in the look's glow, rim in its metal, a gem in the middle. Facing the target, it shines and
-- the halo pulses; turning away, it darkens toward the look's deep glow. The gold accent setting
-- turns it gold. With painted frames on, a talent tree has an arrow painted to match its frame
-- instead (Art/Frames, drawn by tools/frames/arrows.py); it darkens and shines the same way.
local arrow
local SIZE, PAINTED_SIZE = 68, 84
local HALO = 1.3 -- the painted arrow's halo texture is this much wider than the arrow
local PAINTED_ART = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Frames\\"
local GOLD = { metal = { 0.78, 0.70, 0.52 }, metalHi = { 1, 0.95, 0.8 }, metalLo = { 0.35, 0.28, 0.15 },
               glow = { 1, 0.82, 0.1 }, glowDeep = { 0.5, 0.32, 0.04 }, gem = { 1, 0.9, 0.45 } }

local function Colors()
  if ns.db and ns.db.accentGold then return GOLD end
  local p, T = ns.player or {}, ns.Theme
  local look = T and T.Look and p.class and T.Look(p.class, (T.CurrentTab()), p.faction)
  return look and look.c or GOLD
end

-- The key of the tree whose painted arrow shows, or false for the plain one.
local function PaintedKey()
  if ns.db and ns.db.accentGold then return false end
  local look = ns.Theme and ns.Theme.Framed and ns.player and ns.player.class and ns.Theme.Framed()
  return look and look.key or false
end

local function Mix(a, b, f) return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f end

local function MapName(map)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return (info and info.name) or (HBD and HBD.GetLocalizedMap and HBD:GetLocalizedMap(map)) or nil
end

-- Paint the parts that don't change while you walk (the look can change on a talent point).
local function Paint()
  if not arrow then return end
  local c = Colors()
  arrow.colors = c
  arrow.rim:SetVertexColor(c.metalHi[1], c.metalHi[2], c.metalHi[3])
  arrow.gem:SetVertexColor(c.gem[1], c.gem[2], c.gem[3])
  arrow.ring:SetVertexColor(c.glow[1], c.glow[2], c.glow[3])
  arrow.label:SetTextColor(c.metalHi[1], c.metalHi[2], c.metalHi[3])
  local key = PaintedKey()
  if key == arrow.painted then return end
  arrow.painted = key
  for _, t in ipairs(arrow.spin) do t:Hide() end
  arrow.spin = key and arrow.paintedLayers or arrow.plainLayers
  if key then
    arrow.art:SetTexture(PAINTED_ART .. key .. "_arrow", "CLAMP", "CLAMP", "TRILINEAR")
    arrow.artShine:SetTexture(PAINTED_ART .. key .. "_arrow", "CLAMP", "CLAMP", "TRILINEAR")
    arrow.halo:SetTexture(PAINTED_ART .. key .. "_arrowglow", "CLAMP", "CLAMP", "TRILINEAR")
  end
  for _, t in ipairs(arrow.spin) do t:SetShown(not arrow.ring:IsShown()) end
  local size = key and PAINTED_SIZE or SIZE
  arrow:SetSize(size + 8, size + 30)
  arrow.ring:SetSize(size, size)
  arrow.label:ClearAllPoints(); arrow.label:SetPoint("TOP", 0, -size)
end
W.Paint = Paint
W.Colors = Colors

local function Tracker() return _G.CoffeyGuideTracker end
local function Docked()
  local t = Tracker()
  return ns.db.arrowDock ~= false and t or nil
end

-- Docked: beside the tracker (on the side with more room), as its child, so it fades, scales
-- and hides with it (hidden tracker, raid, battleground). Floating: where you dragged it, or
-- top center, shown on its own.
function W.Place()
  if not arrow then return end
  arrow:ClearAllPoints()
  local t = Docked()
  if t then
    arrow:SetParent(t)
    arrow:SetScale(1)
    arrow:SetClampedToScreen(false)
    local ratio = (t:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local roomLeft = (t:GetLeft() or 0) * ratio
    local roomRight = (UIParent:GetWidth() or 0) - (t:GetRight() or 0) * ratio
    -- (The label is wider than the arrow: leave room so it doesn't run onto the tracker.)
    -- A painted frame reaches past the tracker's edge.
    local gap = 20 + (ns.UI.FrameReach and ns.UI.FrameReach(t) or 0)
    if roomLeft >= roomRight then arrow:SetPoint("TOPRIGHT", t, "TOPLEFT", -gap, -8)
    else arrow:SetPoint("TOPLEFT", t, "TOPRIGHT", gap, -8) end
  else
    arrow:SetParent(UIParent)
    arrow:SetScale(ns.db.scale or 1)
    arrow:SetClampedToScreen(true)
    local p = ns.db.arrowPos
    if p then arrow:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else arrow:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  end
  arrow:SetFrameStrata("MEDIUM")
  W.UpdateArrowVisibility()
end

-- Follow the tracker: pick the side again when it shows or moves.
local hooked = false
local function HookTracker()
  local t = Tracker()
  if hooked or not t then return end
  hooked = true
  t:HookScript("OnShow", W.Place)
  t:HookScript("OnDragStop", W.Place)
end

ns.On("TrackerEdge", function() if arrow and Docked() then W.Place() end end)

local function Undock(self)
  local s, cx, cy = self:GetEffectiveScale(), self:GetCenter()
  ns.db.arrowDock = false
  self:SetParent(UIParent)
  self:SetScale(ns.db.scale or 1)
  local u = self:GetEffectiveScale()
  self:ClearAllPoints()
  if cx then self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * s / u, cy * s / u) end
end

local function CreateArrow()
  arrow = CreateFrame("Button", "CoffeyGuideArrow", UIParent)
  arrow:SetSize(SIZE + 8, SIZE + 30)
  arrow:SetMovable(true); arrow:EnableMouse(true); arrow:RegisterForDrag("LeftButton")
  arrow:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  arrow:SetClampedToScreen(true)
  arrow:SetScript("OnDragStart", function(self)
    if ns.db.lock then ns.LockedHint(); return end
    if Docked() then Undock(self) end
    self:StartMoving()
  end)
  arrow:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(); ns.db.arrowPos = { p, rp, x, y }
  end)

  local function Layer(file, layer, sub, size)
    local t = arrow:CreateTexture(nil, layer, nil, sub)
    t:SetSize(size or SIZE, size or SIZE)
    t:SetPoint("TOP", 0, -2)
    if file then t:SetTexture(ART .. file) end
    return t
  end
  arrow.glow = Layer("arrow_glow", "BACKGROUND", 0)
  arrow.glow:SetBlendMode("ADD")
  arrow.body = Layer("arrow_body", "ARTWORK", 0)
  arrow.rim = Layer("arrow_rim", "ARTWORK", 1)
  arrow.gem = Layer("arrow_gem", "OVERLAY", 0)
  arrow.shine = Layer("arrow_shine", "OVERLAY", 1)
  arrow.ring = Layer("arrow_ring", "ARTWORK", 2)
  arrow.ring:SetBlendMode("ADD")
  arrow.ring:Hide()
  arrow.plainLayers = { arrow.glow, arrow.body, arrow.rim, arrow.gem, arrow.shine }
  -- The painted arrow: a halo in its outline, the art, and the art again as added light.
  arrow.halo = Layer(nil, "BACKGROUND", 1, PAINTED_SIZE * HALO)
  arrow.halo:SetBlendMode("ADD")
  arrow.art = Layer(nil, "ARTWORK", 0, PAINTED_SIZE)
  arrow.halo:ClearAllPoints(); arrow.halo:SetPoint("CENTER", arrow.art)
  arrow.artShine = Layer(nil, "ARTWORK", 1, PAINTED_SIZE)
  arrow.artShine:SetBlendMode("ADD")
  arrow.paintedLayers = { arrow.halo, arrow.art, arrow.artShine }
  for _, t in ipairs(arrow.paintedLayers) do t:Hide() end
  arrow.spin, arrow.painted = arrow.plainLayers, false -- what's in use; Paint picks

  arrow.label = arrow:CreateFontString(nil, "OVERLAY")
  arrow.label:SetFontObject(ns.UI and ns.UI.Font("GameFontNormalSmall") or "GameFontNormalSmall")
  arrow.label:SetPoint("TOP", 0, -SIZE)
  arrow.label:SetWidth(110); arrow.label:SetWordWrap(false)
  arrow.dist = arrow:CreateFontString(nil, "OVERLAY")
  arrow.dist:SetFontObject(ns.UI and ns.UI.Font("GameFontHighlightSmall") or "GameFontHighlightSmall")
  arrow.dist:SetPoint("TOP", arrow.label, "BOTTOM", 0, -1)

  arrow:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      ns.db.arrowDock = ns.db.arrowDock == false
      W.Place()
      ns.Print(ns.db.arrowDock and "arrow docked beside the tracker." or "arrow floats; drag it where you like.")
    else
      ns.Fire("ToggleTracker", true)
    end
  end)
  arrow:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    local t = targets[targetIndex]
    GameTooltip:AddLine(t and t.label or "Coffey's Leveling Guide", 1, 0.82, 0)
    if t then
      GameTooltip:AddLine(("%s (%.1f, %.1f)"):format(MapName(t.map) or "?", t.x * 100, t.y * 100), 1, 1, 1)
      if #targets > 1 then GameTooltip:AddLine(("Point %d of %d"):format(targetIndex, #targets), 0.7, 0.7, 0.7) end
    end
    GameTooltip:AddLine("Click: show the tracker. Right-click: " .. (Docked() and "let the arrow float (it then shows without the tracker)"
      or "dock it to the tracker") .. ". Drag: move it.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  arrow:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Text is only set when it changes: this runs 25 times a second.
  local shownLabel, shownDist
  local function Texts(label, dist)
    if label ~= shownLabel then shownLabel = label; arrow.label:SetText(label) end
    if dist ~= shownDist then shownDist = dist; arrow.dist:SetText(dist) end
  end
  local function Spin(rot) for _, t in ipairs(arrow.spin) do t:SetRotation(rot) end end
  local function ShowArrow(on)
    for _, t in ipairs(arrow.spin) do t:SetShown(on) end
    arrow.ring:SetShown(not on)
  end

  -- Closing speed (yards per second toward the target), smoothed, for the ETA.
  local lastDist, lastT, speed, speedFor
  local arrivedAt -- when you reached a waypoint you set yourself
  local acc, clock = 0, 0
  ns.PerfFrame("Arrow", arrow)
  arrow:SetScript("OnUpdate", function(self, elapsed)
    acc = acc + elapsed; clock = clock + elapsed
    if acc < 0.04 then return end
    local dt = acc
    acc = 0
    local t = targets[targetIndex]
    if not t or not HBD then self:Hide(); return end
    local c = self.colors or Colors()
    local label = t.label or ""
    local px, py, pinst = HBD:GetPlayerWorldPosition()
    local tx, ty, tinst = HBD:GetWorldCoordinatesFromZone(t.x, t.y, t.map)
    local angle, dist
    if px and tx and pinst == tinst then angle, dist = HBD:GetWorldVector(pinst, px, py, tx, ty) end
    local facing = GetPlayerFacing and GetPlayerFacing()
    if not (angle and facing) then
      -- Another continent, or no position (an instance): a dim arrow and where it is.
      ShowArrow(true); Spin(0)
      if self.painted then
        self.art:SetVertexColor(0.45, 0.45, 0.45); self.artShine:SetAlpha(0); self.halo:SetAlpha(0)
      else
        self.body:SetVertexColor(Mix(c.metalLo, c.metal, 0.4)); self.glow:SetAlpha(0)
      end
      if t.zoneName == nil then t.zoneName = MapName(t.map) or false end
      Texts(label, tx and t.zoneName and ("in " .. t.zoneName) or "")
      lastDist = nil
      return
    end
    if dist < NEXT_POINT and targets[targetIndex + 1] then targetIndex = targetIndex + 1; lastDist = nil; return end
    if dist < ARRIVED then
      if W.Manual() and not arrivedAt then arrivedAt = clock end
      -- A waypoint you set yourself is done once you're there (after a moment to see it).
      if arrivedAt and clock - arrivedAt > 3 then arrivedAt = nil; W.Resume(); return end
      ShowArrow(false)
      local pulse = ns.db.motion == "off" and 1 or (0.7 + 0.3 * math.sin(clock * 5))
      self.ring:SetAlpha(pulse)
      Texts(label, "|cff8cff8cArrived|r")
      lastDist = nil
      return
    end
    arrivedAt = nil
    ShowArrow(true)
    local rot = angle - facing
    Spin(rot)
    -- How squarely you face it: 1 straight ahead, 0 straight behind.
    local delta = math.abs(((rot + math.pi) % (2 * math.pi)) - math.pi)
    local f = 1 - delta / math.pi
    local halo = f > 0.92 and 0.9 or (0.1 + 0.6 * f ^ 4)
    if f > 0.92 and ns.db.motion ~= "off" then
      halo = halo * (ns.db.motion == "calm" and 0.9 or (0.75 + 0.25 * math.sin(clock * 4)))
    end
    if self.painted then
      local light = 0.5 + 0.5 * f * f
      self.art:SetVertexColor(light, light, light)
      self.artShine:SetAlpha(0.3 * math.max(0, (f - 0.7) / 0.3))
      self.halo:SetVertexColor(c.glow[1], c.glow[2], c.glow[3])
      self.halo:SetAlpha(halo)
    else
      self.body:SetVertexColor(Mix(c.glowDeep, c.glow, f * f))
      self.glow:SetVertexColor(c.glow[1], c.glow[2], c.glow[3])
      self.glow:SetAlpha(halo)
      self.shine:SetAlpha(0.4 + 0.6 * f)
    end
    -- ETA from how fast the distance is shrinking.
    if speedFor ~= t then speedFor, speed, lastDist = t, nil, nil end
    if lastDist and lastT then
      local v = (lastDist - dist) / math.max(dt, 0.01)
      speed = speed and (speed * 0.9 + v * 0.1) or v
    end
    lastDist, lastT = dist, true
    local yd = math.floor(dist + 0.5)
    local eta = speed and speed > 1.5 and dist / speed or nil
    local text = yd .. " yd"
    if eta and eta < 3600 and ns.FormatClock then text = ("%d yd  |cff9a9a9a%s|r"):format(yd, ns.FormatClock(eta)) end
    Texts(label, text)
  end)
  Paint()
end

function W.UpdateArrowVisibility()
  if not arrow then return end
  arrow:SetShown(ns.db.arrow and #targets > 0 or false)
end

---------------------------------------------------------------------------
-- /way: a waypoint anywhere, like TomTom's
---------------------------------------------------------------------------
-- "/way 45.2 60.1", "/way 45,60 Mankrik's wife", "/way Durotar 52 43 Sen'jin", "/way clear".
local function FindMap(name)
  if not (name and name ~= "" and HBD and HBD.GetAllMapIDs) then return nil end
  local want, partial = name:lower(), nil
  for _, id in ipairs(HBD:GetAllMapIDs() or {}) do
    local n = MapName(id)
    if n then
      local l = n:lower()
      if l == want then return id end
      if not partial and l:find(want, 1, true) == 1 then partial = id end
    end
  end
  return partial
end

function W.Way(msg)
  msg = ns.Trim(msg or "")
  if msg == "" or msg:lower() == "clear" or msg:lower() == "reset" then
    W.Set(nil); ns.Print("waypoint cleared. The guide points at its next objective when that changes.")
    return true
  end
  local before, x, y, after = msg:match("^(.-)%s*([%d%.]+)[%s,]+([%d%.]+)%s*(.-)$")
  x, y = tonumber(x), tonumber(y)
  if not (x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100) then
    ns.Print("usage: /way [zone] x y [note]   e.g. /way 52.1 43.8 or /way Durotar 52 43 Sen'jin Village; /way clear")
    return false
  end
  local map = before ~= "" and FindMap(before) or (HBD and HBD:GetPlayerZone())
  if not map then ns.Print(before ~= "" and ("no zone called \"" .. before .. "\".") or "can't tell which zone you're in."); return false end
  local note = after ~= "" and after or ("%s %.1f, %.1f"):format(MapName(map) or "", x, y)
  ns.Fire("SetWaypoints", { id = ("way:%d:%.1f:%.1f"):format(map, x, y), title = note, wp = { { map, x, y, note } } }, true)
  return true
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
ns.On("Login", function()
  -- 3.7.0: the guide's own arrow replaces TomTom.
  ns.db.useTomTom = nil
  CreateArrow()
  W.Place()
  -- Claim /way only when nothing else has (TomTom and others bring their own).
  local taken = SlashCmdList.TOMTOM_WAY ~= nil
  if not taken then
    for k, v in pairs(_G) do
      if type(v) == "string" and type(k) == "string" and k:find("^SLASH_") and v:lower() == "/way" then taken = true; break end
    end
  end
  if not taken then
    SLASH_COFFEYGUIDEWAY1 = "/way"
    SlashCmdList.COFFEYGUIDEWAY = W.Way
  end
end)

-- The target is the objective in the tracker's NOW card when the step has a plan (the plan's
-- current row, or a ready turn-in close by), else the step itself.
-- A sub-step with no known location clears the arrow rather than falling back to the step's
-- own waypoints, which are the zone's hubs and would point somewhere unrelated.
local function CurrentTarget()
  local step = ns.route[ns.ViewIndex()]
  if not step then return nil end
  local plan, now = ns.NowRow(step)
  if plan and now then
    return { id = step.id .. ":" .. now, title = ns.SubText(plan[now]), wp = ns.RowWaypoints(step, plan, now) }
  end
  return step
end

-- Is the arrow on a waypoint you set yourself (Map, the quest list, a map pin, /way)?
function W.Manual() return shownID ~= nil and shownID ~= autoID end

-- Back to the guide's own objective (or nothing, with automatic waypoints off).
function W.Resume()
  autoID = nil
  if ns.db.autoWaypoint then
    local target = CurrentTarget()
    autoID = target and target.id
    W.Set(target, false)
  else
    W.Set(nil)
  end
end

-- A waypoint you set for a quest goes stale when the quest leaves the log (handed in,
-- abandoned) or becomes ready (the objective area is no longer where to go).
local manualReady
local function QuestOf(id)
  if type(id) ~= "string" then return nil end
  return tonumber(id:match("^ql:(%d+)$") or id:match("^ready:(%d+)$") or id:match("^pin:%a+:(%d+):"))
end
local function StaleManual()
  local qid = QuestOf(shownID)
  if not qid then return false end
  if not ns.logIDs[qid] then return true end
  local ready = ns.QuestReady(qid)
  if manualReady == nil or manualReady[1] ~= shownID then manualReady = { shownID, ready }; return false end
  if manualReady[2] ~= ready then
    manualReady = nil
    if ready and ns.QuestList then ns.QuestList.Arrow(qid, ns.logIDs[qid]); return false end
    return true
  end
  return false
end

-- The guide moves the arrow when its objective changes. A waypoint you set yourself stays
-- until then, until you reach it, or until its quest moves on.
ns.On("Refresh", function()
  HookTracker()
  -- A talent point can change the look.
  if arrow and (arrow.colors ~= Colors() or arrow.painted ~= PaintedKey()) then Paint() end
  if arrow and arrow:GetParent() ~= (Docked() or UIParent) then W.Place() end
  if W.Manual() and StaleManual() then W.Resume(); return end
  if not ns.db.autoWaypoint then return end
  local target = CurrentTarget()
  if not target then return end
  if target.id ~= autoID then autoID = target.id; W.Set(target, false); return end
  -- The same objective, somewhere closer (closest first).
  local a, b = shownStep and shownStep.wp and shownStep.wp[1], target.wp and target.wp[1]
  if ns.db.closestFirst and not W.Manual() and a and b and (a[1] ~= b[1] or a[2] ~= b[2] or a[3] ~= b[3]) then W.Set(target, false) end
end)

ns.On("ResetPosition", function()
  ns.db.arrowPos = nil
  W.Place()
end)

ns.On("SetWaypoints", function(step, announce) W.Set(step, announce) end)
ns.On("WaypointCurrent", function(announce)
  local target = CurrentTarget()
  if target then autoID = target.id; W.Set(target, announce ~= false) end
end)
-- Settings: redraw what's shown (pins on or off, the arrow's look), keeping a waypoint you set
-- yourself. The tracker may change size or scale in the same change: place the arrow after it.
ns.On("SettingsChanged", function()
  if W.Manual() then W.Set(shownStep, false)
  elseif ns.db.autoWaypoint then
    local target = CurrentTarget()
    autoID = target and target.id
    W.Set(target, false)
  else
    W.Set(nil)
  end
  Paint()
  if C_Timer and C_Timer.After then C_Timer.After(0, W.Place) else W.Place() end
end)
