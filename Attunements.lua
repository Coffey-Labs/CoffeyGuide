-- Coffey's Leveling Guide attunements: progress through each chain (Data/attunements.lua) and
-- the next step to call out while you're on a route step it fits.
local _, ns = ...

local function QuestsDone(s)
  for _, q in ipairs(s.quests or {}) do
    if ns.IsQuestDone(q) then return true end
  end
  return false
end

local function QuestsActive(s)
  for _, q in ipairs(s.quests or {}) do
    if ns.IsQuestActive(q) then return true end
  end
  return false
end
ns.AttuneStepActive = QuestsActive

-- Chains for this character's faction, in data order.
function ns.AttunementsForPlayer()
  local out = {}
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do
    if not a.faction or a.faction == ns.player.faction then out[#out + 1] = a end
  end
  return out
end

-- Returns a set of done step indexes, the done count and the index of the next open step.
-- A chain is done in order, so a finished later step means the earlier ones are done too
-- (covers quest history the client no longer reports). Steps marked parallel (the Test of
-- Skulls drakes) can be done in any order, so they don't imply each other.
function ns.AttuneProgress(a)
  local steps = a.steps
  local doneAt, lastDone = {}, 0
  for i, s in ipairs(steps) do
    if QuestsDone(s) then doneAt[i] = true; lastDone = i end
  end
  -- A finished parallel step says nothing about its siblings; any other finished step does.
  local lastParallel = lastDone > 0 and steps[lastDone].parallel
  for i = 1, lastDone - 1 do
    if not (lastParallel and steps[i].parallel) then doneAt[i] = true end
  end
  local count, nextI = 0, nil
  for i = 1, #steps do
    if doneAt[i] then count = count + 1 elseif not nextI then nextI = i end
  end
  return doneAt, count, nextI
end

local function Fits(s, stepID)
  for _, id in ipairs(s.during or {}) do
    if id == stepID then return true end
  end
  return false
end

-- Route step titles a chain step fits, for the guide page ("Fits: Burning Steppes (Lv 50-53)").
function ns.AttuneFitsText(s)
  local parts = {}
  for _, id in ipairs(s.during or {}) do
    for _, st in ipairs(ns.route) do
      if st.id == id then
        parts[#parts + 1] = ("%s (Lv %d-%d)"):format(st.title or id, st.min or 1, st.max or 60)
        break
      end
    end
  end
  return #parts > 0 and table.concat(parts, ", ") or nil
end

-- The attunement step to call out on this route step: the next open step of a chain that fits
-- here and that your level allows. Chains hidden from the tracker are left out.
function ns.AttunementHint(step)
  if not step then return nil end
  local level = ns.player.level or 1
  local hidden = ns.char and ns.char.attuneHide or {}
  for _, a in ipairs(ns.AttunementsForPlayer()) do
    if not hidden[a.id] and level >= (a.min or 1) then
      local _, _, nextI = ns.AttuneProgress(a)
      local s = nextI and a.steps[nextI]
      if s and level >= (s.lvl or 1) and Fits(s, step.id) then return a, s, nextI end
    end
  end
  return nil
end

-- Waypoint target for one chain step (same shape as a route step).
function ns.AttuneTarget(a, s, i)
  return { id = "attune:" .. a.id .. ":" .. i, title = s.quests[1][1], wp = s.wp and { s.wp } or nil }
end

-- Dungeon route steps list the attunement steps done inside them.
function ns.AttunementsIn(stepID)
  local out = {}
  for _, a in ipairs(ns.AttunementsForPlayer()) do
    local names = {}
    for _, s in ipairs(a.steps) do
      if s.kind == "dungeon" and Fits(s, stepID) then
        local n = s.quests[1][1]
        if names[#names] ~= n then names[#names + 1] = n end
      end
    end
    if #names > 0 then out[#out + 1] = { chain = a, names = names } end
  end
  return out
end
