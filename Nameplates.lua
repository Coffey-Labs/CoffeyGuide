-- Coffey's Leveling Guide nameplate marks: a quest mark and the count you still need on the
-- nameplates of mobs that count for an objective in your quest log, the way the modern client
-- flags quest mobs. Same answers as the mob tooltips (QuestMap.lua): exact with QuestieDB, else by
-- the mob's name. Our own small frame sits on the nameplate; the nameplate itself, and any
-- nameplate add-on's frames, are left alone.
local ADDON, ns = ...

local P = {}
ns.Plates = P

local ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local marks = {}     -- nameplate frame -> our mark
local pending = false

-- What a mob counts for, remembered per creature until the quest log changes (many nameplates
-- show the same few mobs, and UNIT_FLAGS fires often in a fight).
local memo, memoKey = {}, nil
local NONE = {}
-- What the game said each nameplate unit is. It can stop saying so (a fight starts, and the GUID
-- and name become secret): it's still the same mob until the nameplate goes, so its mark stays.
local guids, names = {}, {}
local function Forget(unit) guids[unit], names[unit] = nil, nil end
local function Identity(unit)
  local guid, name = ns.Plain(UnitGUID and UnitGUID(unit)), ns.Plain(UnitName(unit))
  if guid then guids[unit] = guid end
  if name then names[unit] = name end
  return guids[unit], names[unit]
end

local function Lines(unit)
  local Q = ns.QuestMap
  if not Q then return nil end
  local key = ns.MemoKey and ns.MemoKey() or nil
  if key ~= memoKey then wipe(memo); memoKey = key end
  local guid, name = Identity(unit)
  local npc = ns.Spawns and ns.Spawns.NpcID and ns.Spawns.NpcID(guid)
  local k = npc or name
  if k == nil then return nil end -- hidden since it came into view
  local v = memo[k]
  if v == nil then
    v = (Q.NpcLines and Q.NpcLines(guid)) or (Q.MobLines and Q.MobLines(name, guid)) or NONE
    -- "Nothing" without a name to go by isn't an answer for the next one of these.
    if v ~= NONE or name then memo[k] = v end
  end
  return v ~= NONE and v or nil
end
function P._forget() wipe(memo) end

-- "3/8" for the first objective with a count, or "" when none has one.
function P.Text(lines)
  for _, q in ipairs(lines or {}) do
    for _, o in ipairs(q.objectives or {}) do
      if o.need and o.need > 1 then return ("%d/%d"):format(o.have or 0, o.need) end
    end
  end
  return ""
end

local function Mark(plate)
  local m = marks[plate]
  if m then return m end
  m = CreateFrame("Frame", nil, plate)
  m:SetSize(16, 16)
  m:SetPoint("LEFT", plate, "RIGHT", -6, 4)
  m:SetFrameLevel((plate.GetFrameLevel and plate:GetFrameLevel() or 1) + 10)
  m.icon = m:CreateTexture(nil, "OVERLAY")
  m.icon:SetAllPoints()
  m.icon:SetTexture(ICON)
  m.text = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  m.text:SetPoint("LEFT", m, "RIGHT", 1, 0)
  m:Hide()
  marks[plate] = m
  return m
end

local function PlateFor(unit)
  return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
end

-- Show or hide the mark on one unit's nameplate. Returns whether it shows.
function P.Update(unit)
  local plate = unit and PlateFor(unit)
  if not plate then return false end
  local show = ns.db and ns.db.questPlates ~= false and not (UnitIsPlayer and UnitIsPlayer(unit))
    and not (UnitIsDead and UnitIsDead(unit))
  local lines = show and Lines(unit)
  if not lines then
    if marks[plate] then marks[plate]:Hide() end
    return false
  end
  local m = Mark(plate)
  m.text:SetText(P.Text(lines))
  -- Someone else's kill (tapped): it won't count for you.
  local grey = UnitIsTapDenied and UnitIsTapDenied(unit)
  if m.icon.SetDesaturated then m.icon:SetDesaturated(grey and true or false) end
  m:SetAlpha(grey and 0.5 or 1)
  m:Show()
  return true
end

function P.UpdateAll()
  pending = false
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then P.Update(unit) elseif marks[plate] then marks[plate]:Hide() end
  end
end

local function Soon()
  if pending then return end
  pending = true
  if C_Timer and C_Timer.After then C_Timer.After(0.3, P.UpdateAll) else P.UpdateAll() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_FLAGS", "PLAYER_REGEN_ENABLED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("Nameplates", ev)
ev:SetScript("OnEvent", function(_, event, unit)
  if not ns.db then return end
  if event == "NAME_PLATE_UNIT_ADDED" then Forget(unit); P.Update(unit)
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    local plate = PlateFor(unit)
    if plate and marks[plate] then marks[plate]:Hide() end
    Forget(unit)
  elseif event == "UNIT_FLAGS" then
    -- Tapped or died: only nameplate units matter.
    if type(unit) == "string" and unit:find("^nameplate") then P.Update(unit) end
  else Soon() end -- after a fight, the game may tell again what a mob is
end)

ns.On("SettingsChanged", Soon)
-- After the guide has read the quest log (so the counts are the new ones).
ns.On("QuestLogChanged", function() P._forget(); Soon() end)
