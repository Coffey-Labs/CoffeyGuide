-- Coffey's Leveling Guide flight times: how long a flight takes, on the flight map's tooltips and
-- as a countdown on the tracker while you fly.
--
-- The game doesn't say how long a flight takes, so every flight you finish is timed and kept for
-- all your characters (CoffeyGuideDB.flights, by "from>to"). A route you haven't flown yet is
-- estimated from its length on the flight map: at the speed your own flights averaged once there
-- are some, else at a typical flight speed. Estimates show with a "~".
local ADDON, ns = ...
local HBD = LibStub and LibStub("HereBeDragons-2.0", true)

local DEFAULT_SPEED = 32   -- yards per second, a typical flight in the old world
local PATH_FACTOR = 1.15   -- the drawn route is straight hops; the real flight curves a little

local F = {}
ns.Flight = F

local function Short(name) return ((name or ""):match("^%s*([^,]+)") or ""):lower():gsub("%s+$", "") end
local function Display(name) return ((name or ""):match("^%s*([^,]+)") or name or ""):gsub("%s+$", "") end
local function Now() return GetTime and GetTime() or 0 end

local function Store()
  ns.db.flights = ns.db.flights or {}
  return ns.db.flights
end

-- The flight map this taxi frame shows, for grouping speeds (one continent's map scale).
local function MapKey()
  local id = GetTaxiMapID and GetTaxiMapID()
  return id and tostring(id) or "map"
end

-- Route length to node i along its hops, or nil. In flight map units (0-1 across the map), or in
-- yards when the map's width and height in yards are given.
local function PathLength(i, w, h)
  if not (GetNumRoutes and TaxiGetSrcX and TaxiGetSrcY and TaxiGetDestX and TaxiGetDestY) then return nil end
  local hops = GetNumRoutes(i)
  if not hops or hops < 1 then return nil end
  w, h = w or 1, h or 1
  local len = 0
  for hop = 1, hops do
    local sx, sy = TaxiGetSrcX(i, hop), TaxiGetSrcY(i, hop)
    local dx, dy = TaxiGetDestX(i, hop), TaxiGetDestY(i, hop)
    if not (sx and sy and dx and dy) then return nil end
    len = len + math.sqrt(((dx - sx) * w) ^ 2 + ((dy - sy) * h) ^ 2)
  end
  return len
end

-- The flight map's size in yards, when HereBeDragons knows it.
local function MapSize()
  local id = GetTaxiMapID and GetTaxiMapID()
  if not (id and HBD and HBD.GetZoneSize) then return nil end
  local w, h = HBD:GetZoneSize(id)
  if not (w and h and w > 0 and h > 0) then return nil end
  return w, h
end

local function CurrentNode()
  if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType) then return nil end
  for i = 1, NumTaxiNodes() or 0 do
    if TaxiNodeGetType(i) == "CURRENT" then return TaxiNodeName(i) end
  end
end

-- Seconds a flight to node i takes, and whether it's an estimate.
function F.TimeTo(i)
  local from, to = CurrentNode(), TaxiNodeName and TaxiNodeName(i)
  if not (from and to) then return nil end
  local key = Short(from) .. ">" .. Short(to)
  local known = Store()[key]
  if known and known.t then return known.t, false end
  local len = PathLength(i)
  if not len then return nil end
  -- Your own flights on this map set the speed (map units per second) once there are some.
  local mk, sumLen, sumT = MapKey(), 0, 0
  for _, f in pairs(Store()) do
    if f.map == mk and f.len and f.t and f.t > 0 then sumLen = sumLen + f.len; sumT = sumT + f.t end
  end
  if sumT >= 60 then return len / (sumLen / sumT), true end
  local w, h = MapSize()
  local yards = w and PathLength(i, w, h)
  if not yards then return nil end
  return yards * PATH_FACTOR / DEFAULT_SPEED, true
end

function F.Text(sec, estimate)
  if not sec then return nil end
  return (estimate and "~" or "") .. ns.FormatClock(sec)
end

---------------------------------------------------------------------------
-- Timing flights
---------------------------------------------------------------------------
local flight -- { from, to, key, len, map, start, eta, estimate }

local function OnTaxi() return UnitOnTaxi and UnitOnTaxi("player") end

local function Begin(i)
  local from, to = CurrentNode(), TaxiNodeName and TaxiNodeName(i)
  if not (from and to) then return end
  local eta, estimate = F.TimeTo(i)
  flight = { from = from, to = to, key = Short(from) .. ">" .. Short(to), len = PathLength(i), map = MapKey(),
             start = Now(), eta = eta, estimate = estimate, airborne = false }
end

local function Finish()
  local f = flight
  flight = nil
  if not (f and f.airborne) then return end
  local t = Now() - f.start
  if t < 5 or t > 1800 then return end
  local store = Store()
  local prev = store[f.key]
  -- Keep a running average so one odd flight (a lag spike) doesn't stick.
  local n = prev and prev.n or 0
  local avg = prev and prev.t and ((prev.t * n + t) / (n + 1)) or t
  store[f.key] = { t = math.floor(avg + 0.5), n = math.min(n + 1, 5), len = f.len or (prev and prev.len), map = f.map }
  ns.Fire("Refresh")
end

-- While flying: where to and the time left. nil on the ground.
function F.Active()
  if not (flight and flight.airborne) then return nil end
  local left = flight.eta and (flight.eta - (Now() - flight.start)) or nil
  if left and left < 0 then left = 0 end
  return Display(flight.to), left, flight.estimate
end

if hooksecurefunc and TakeTaxiNode then
  hooksecurefunc("TakeTaxiNode", function(i) if ns.db and ns.db.flightTimes ~= false then Begin(i) end end)
end

-- Notice take-off and landing; tick the countdown while in the air.
local acc = 0
local watch = CreateFrame("Frame")
ns.PerfFrame("FlightWatch", watch)
watch:SetScript("OnUpdate", function(_, elapsed)
  if not flight then return end
  acc = acc + elapsed
  if acc < 0.5 then return end
  acc = 0
  if OnTaxi() then
    if not flight.airborne then flight.airborne = true; flight.start = Now(); ns.Fire("Refresh") end
    ns.Fire("FlightTick")
  elseif flight.airborne then
    Finish()
  elseif Now() - flight.start > 10 then
    flight = nil -- never took off
  end
end)

---------------------------------------------------------------------------
-- Flight map tooltips
---------------------------------------------------------------------------
local hooked = false
local function HookTaxiMap()
  if hooked or not hooksecurefunc then return end
  if type(TaxiNodeOnButtonEnter) == "function" then
    hooked = true
    hooksecurefunc("TaxiNodeOnButtonEnter", function(button)
      if not (ns.db and ns.db.flightTimes ~= false and button and button.GetID and GameTooltip) then return end
      local i = button:GetID()
      if not i or (TaxiNodeGetType and TaxiNodeGetType(i) ~= "REACHABLE") then return end
      local sec, estimate = F.TimeTo(i)
      if not sec then return end
      GameTooltip:AddLine(("Flight time: %s%s"):format(F.Text(sec, estimate), estimate and " (estimate)" or ""), 0.6, 0.8, 1)
      GameTooltip:Show()
    end)
  end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "TAXIMAP_OPENED", "PLAYER_CONTROL_GAINED" }) do pcall(ev.RegisterEvent, ev, e) end
ns.PerfFrame("Flight", ev)
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_CONTROL_GAINED" then
    if flight and flight.airborne and not OnTaxi() then Finish() end
  else
    HookTaxiMap()
  end
end)
