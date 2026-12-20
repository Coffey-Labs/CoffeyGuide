-- Coffey's Leveling Guide town services: the nearest vendor, repair, innkeeper, class trainer or
-- flight master, for the arrow, and a tracker heads-up when your bags are nearly full or your
-- gear is badly damaged. The NPCs come from QuestieDB at runtime (as the spawn dots do), looked
-- up the first time one is needed, a few hundred per frame. Without QuestieDB the heads-ups
-- still show, without an NPC to point at.
local ADDON, ns = ...

local V = {}
ns.Services = V

local HBD = LibStub and LibStub("HereBeDragons-2.0", true)

V.KINDS = {
  vendor  = { flag = "VENDOR", label = "Vendor" },
  repair  = { flag = "REPAIR", label = "Repair" },
  inn     = { flag = "INNKEEPER", label = "Innkeeper" },
  trainer = { flag = "TRAINER", label = "Class trainer" },
  flight  = { flag = "FLIGHT_MASTER", label = "Flight master" },
}
local ORDER = { "vendor", "repair", "inn", "trainer", "flight" }
local BATCH = 300          -- NPCs looked at per frame while building
local BAG_WARN = 2         -- free slots
local DURABILITY_WARN = 0.25

local index                -- { { id, flags, map, x, y }, ... } once built
local building             -- the building frame while it runs
local flagOf = {}          -- kind -> QuestieDB flag bit
local afterBuild = {}      -- functions to run when the index is ready
local snooze = {}          -- kind -> true until the condition clears

-- Bitwise and, without the bit library.
local function Band(a, b)
  if bit and bit.band then return bit.band(a, b) end
  local r, p = 0, 1
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + p end
    a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
  end
  return r
end

---------------------------------------------------------------------------
-- The index
---------------------------------------------------------------------------
local function Faction()
  local f = ns.player and ns.player.faction or (UnitFactionGroup and UnitFactionGroup("player"))
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

function V.Status()
  if index then return "ready" end
  if building then return "building" end
  local S = ns.Spawns
  if not (S and S.Lib and S.Lib()) then return "none" end
  return "idle"
end

local function Finish(N)
  building:SetScript("OnUpdate", nil)
  building = nil
  -- QuestieDB keeps every NPC row it decoded for us; we only need our small index.
  if N and N.InvalidateCache then pcall(N.InvalidateCache) end
  local list = afterBuild
  afterBuild = {}
  for _, f in ipairs(list) do pcall(f) end
  ns.Fire("Refresh")
end

-- Start looking the NPCs up (once). then() runs when they're ready.
function V.Build(andThen)
  if index then if andThen then andThen() end return true end
  if andThen then afterBuild[#afterBuild + 1] = andThen end
  if building then return false end
  local S = ns.Spawns
  local lib = S and S.Lib and S.Lib()
  if not lib then afterBuild = {}; return false end
  local E = lib.Enum and lib.Enum.npcFlags or {}
  local mask = 0
  for kind, k in pairs(V.KINDS) do
    local f = E[k.flag]
    if type(f) == "number" and f > 0 then flagOf[kind] = f; mask = mask + f end
  end
  local N = lib.Npc
  local ok, ids = pcall(N.GetAllIds)
  if not ok or type(ids) ~= "table" or mask == 0 then index = {}; return true end
  local me = Faction()
  local out, i = {}, 1
  building = CreateFrame("Frame")
  local function step()
    -- Not in a fight: carry on afterwards.
    if InCombatLockdown and InCombatLockdown() then return end
    local stop = math.min(i + BATCH - 1, #ids)
    for j = i, stop do
      local id = ids[j]
      local flags = S.Call(N, "npcFlags", id)
      if type(flags) == "number" and Band(flags, mask) ~= 0 then
        local fr = S.Call(N, "friendlyToFaction", id)
        if type(fr) == "string" and me and fr:find(me, 1, true) then
          local pts = S.NpcPoints(id)
          -- One spawn per NPC is plenty to point at.
          for map, list in pairs(pts or {}) do
            local p = list[1]
            if p then out[#out + 1] = { id, flags, map, p[1], p[2] }; break end
          end
        end
      end
    end
    i = stop + 1
    if i > #ids then index = out; Finish(N) end
  end
  building:SetScript("OnUpdate", step)
  step()
  return index ~= nil
end

---------------------------------------------------------------------------
-- Nearest
---------------------------------------------------------------------------
-- QuestieDB's subnames are English ("Warrior Trainer"); the game's class name may not be.
local function ClassNames()
  local loc, token = nil, nil
  if UnitClass then loc, token = UnitClass("player") end
  local out = {}
  if type(loc) == "string" then out[#out + 1] = loc:lower() end
  if type(token) == "string" then out[#out + 1] = token:lower() end
  return out
end

local function IsMyTrainer(e)
  if e[6] == nil then
    local sub = ns.Spawns.Call(ns.Spawns.Lib().Npc, "subName", e[1])
    local yes = false
    -- "Warrior Trainer", not "Cooking Trainer" or "Weapon Master".
    if type(sub) == "string" and sub:lower():find("trainer", 1, true) then
      for _, c in ipairs(ClassNames()) do if sub:lower():find(c, 1, true) then yes = true end end
    end
    e[6] = yes
  end
  return e[6]
end

local function World(e)
  if e[7] == nil then
    local wx, wy, inst
    if HBD then wx, wy, inst = HBD:GetWorldCoordinatesFromZone(e[4], e[5], e[3]) end
    e[7] = wx or false; e[8] = wy; e[9] = inst
  end
  return e[7], e[8], e[9]
end

-- The nearest NPC of a kind on your continent: { id, name, map, x, y (0-100) }, yards.
function V.Nearest(kind)
  local bitv = flagOf[kind]
  if not (index and bitv and HBD) then return nil end
  local px, py, pinst = HBD:GetPlayerWorldPosition()
  if not px then return nil end
  local best, bestD
  for _, e in ipairs(index) do
    if Band(e[2], bitv) ~= 0 and (kind ~= "trainer" or IsMyTrainer(e)) then
      local wx, wy, inst = World(e)
      if wx and inst == pinst then
        local d = math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
        if not bestD or d < bestD then best, bestD = e, d end
      end
    end
  end
  if not best then return nil end
  local name = ns.Spawns.Call(ns.Spawns.Lib().Npc, "name", best[1]) or V.KINDS[kind].label
  return { id = best[1], name = name, map = best[3], x = best[4] * 100, y = best[5] * 100 }, math.floor(bestD + 0.5)
end

-- Point the arrow at the nearest one (looking them up first if need be).
function V.Point(kind, quiet)
  local k = V.KINDS[kind]
  if not k then return false end
  local st = V.Status()
  if st == "none" then
    if not quiet then ns.Print("Finding NPCs needs the QuestieDB add-on: " .. (ns.Spawns.StatusText and ns.Spawns.StatusText() or "")) end
    return false
  end
  if not index then
    if not quiet then ns.Print("Looking up NPCs from QuestieDB...") end
    V.Build(function() V.Point(kind, quiet) end)
    return false
  end
  local e, d = V.Nearest(kind)
  if not e then
    if not quiet then ns.Print(("No %s found on this continent."):format(k.label:lower())) end
    return false
  end
  ns.Fire("SetWaypoints", { id = "svc:" .. kind, title = k.label .. ": " .. e.name, wp = { { e.map, e.x, e.y, e.name } } }, not quiet)
  return true, e, d
end

---------------------------------------------------------------------------
-- Bags and durability
---------------------------------------------------------------------------
-- Free slots in your general bags, or nil when the game says nothing about them.
function V.FreeSlots()
  local free, seen = 0, false
  for bag = 0, 4 do
    local n, family
    if C_Container and C_Container.GetContainerNumFreeSlots then n, family = C_Container.GetContainerNumFreeSlots(bag)
    elseif GetContainerNumFreeSlots then n, family = GetContainerNumFreeSlots(bag) end
    -- Only general bags (not a quiver, soul or herb bag).
    if type(n) == "number" then
      seen = true
      if family == nil or family == 0 then free = free + n end
    end
  end
  return seen and free or nil
end

-- The most worn piece you have on: its durability (0-1), or nil when nothing can break.
function V.Durability()
  if not GetInventoryItemDurability then return nil end
  local low
  for slot = 1, 19 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 then
      local r = cur / max
      if not low or r < low then low = r end
    end
  end
  return low
end

-- Who to name in a heads-up: "Grimbooze Thunderbrew, 120 yd", or nil (still looking it up).
local function Who(kind)
  if V.Status() == "idle" and not (InCombatLockdown and InCombatLockdown()) then V.Build() end
  local e, d = V.Nearest(kind)
  if e then return e.name .. (d and (", %d yd"):format(d) or "") end
end

-- The tracker heads-ups: worn gear (before talent advice), full bags (after it). Or nil.
function V.RepairHeadsUp()
  if not (ns.db and ns.db.townServices ~= false) then return nil end
  local dur = V.Durability()
  if not dur or dur > DURABILITY_WARN then snooze.repair = nil end
  if dur and dur <= DURABILITY_WARN and not snooze.repair then
    local who = Who("repair")
    return { icon = "Interface\\Icons\\Trade_BlackSmithing",
      text = ns.C("warn") .. ("Gear at %d%%:|r repair"):format(math.floor(dur * 100 + 0.5)) .. (who and ("  |cffaaaaaa" .. who .. "|r") or ""),
      button = who and "Map" or nil, onClick = who and function() V.Point("repair") end or nil,
      onRightClick = function() snooze.repair = true; ns.Fire("Refresh") end,
      tipTitle = "Your gear is wearing out",
      tipLines = { "Broken gear gives no stats. Map points the arrow at the nearest repair NPC.", "Right-click to stop reminding you until you repair." } }
  end
end

function V.BagsHeadsUp()
  if not (ns.db and ns.db.townServices ~= false) then return nil end
  local free = V.FreeSlots()
  local limit = ns.db.bagWarn or BAG_WARN
  if not free or free > limit then snooze.bags = nil end
  if free and free <= limit and not snooze.bags then
    local who = Who("vendor")
    return { icon = "Interface\\Icons\\INV_Misc_Bag_08",
      text = ns.C("warn") .. (free == 0 and "Bags full:|r sell" or ("Bags: %d free:|r sell"):format(free))
        .. (who and ("  |cffaaaaaa" .. who .. "|r") or ""),
      button = who and "Map" or nil, onClick = who and function() V.Point("vendor") end or nil,
      onRightClick = function() snooze.bags = true; ns.Fire("Refresh") end,
      tipTitle = free == 0 and "Your bags are full" or "Your bags are nearly full",
      tipLines = { "Quest items and loot won't fit. Map points the arrow at the nearest vendor; grey items sell on their own if that setting is on.",
        "Right-click to stop reminding you until you have room again." } }
  end
end

function V.HeadsUp() return V.RepairHeadsUp() or V.BagsHeadsUp() end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY", "MERCHANT_SHOW" }) do pcall(ev.RegisterEvent, ev, e) end
ns.PerfFrame("Services", ev)
local last
ev:SetScript("OnEvent", function(_, event)
  if not ns.db or ns.db.townServices == false then return end
  if event == "MERCHANT_SHOW" then snooze.bags, snooze.repair = nil, nil end
  -- Refresh the tracker only when the heads-up would change.
  local free, dur = V.FreeSlots(), V.Durability()
  local key = ((free and free <= (ns.db.bagWarn or BAG_WARN)) and "b" or "") .. ((dur and dur <= DURABILITY_WARN) and "r" or "")
  if key ~= last then last = key; ns.Fire("Refresh") end
end)

-- For tests.
function V._reset() index, building, afterBuild, snooze, last = nil, nil, {}, {}, nil; wipe(flagOf) end
V.ORDER = ORDER
