-- Coffey's Leveling Guide spell ranks: when you learn a new rank of a spell, the action bar
-- buttons that had your best rank move up to the new one. Buttons you keep on a lower rank on
-- purpose (a cheap rank 1 Frostbolt to slow, a small Heal) are left alone, and so are macros and
-- items. A spell this character has never had goes on the first empty button of the bar you see
-- (then any extra bars you have shown), unless it's already on a bar: once, so one you take off
-- stays off after a respec or a spec swap. Action bars can't change in
-- combat: it waits until the fight ends, and until nothing is on the cursor.
local ADDON, ns = ...

local R = {}
ns.SpellRanks = R

local MAX_SLOT = 180
local best         -- name -> { id, rank, index } of your best rank, as of the last look
local pending      -- { old id -> new id } waiting for combat or the cursor to clear
local fresh        -- { id -> spell } new spells waiting for a button
local learned = {} -- spell IDs the client said you just learned
local maybe = {}   -- { id -> spell } new to the spellbook, not (yet) confirmed as just learned
local loginAt      -- GetTime() at login: early spellbook updates aren't new spells
local holdFresh    -- a moment's wait, so a new stance or form reaches the stance bar first
local SETTLE = 10
local RESYNC = 3   -- more unannounced "new" spells than this at once: the spellbook catching up

local function RankOf(sub)
  return tonumber(type(sub) == "string" and sub:match("(%d+)") or "") or 0
end

local function SpellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function SpellRank(id)
  local sub = (C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id))
    or (GetSpellSubtext and GetSpellSubtext(id))
  return RankOf(sub)
end

-- Every spell in your spellbook (not pets'): { name, id, rank, index }. Older clients use the
-- tab functions, newer ones C_SpellBook.
function R.Spellbook()
  local out = {}
  local SB = C_SpellBook
  if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, SB.GetNumSpellBookSkillLines() or 0 do
      local info = SB.GetSpellBookSkillLineInfo(line)
      if info and not info.shouldHide then
        local first = (info.itemIndexOffset or 0) + 1
        for i = first, first + (info.numSpellBookItems or 0) - 1 do
          local it = SB.GetSpellBookItemInfo(i, bank)
          local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
          -- Only spells you know: not future ranks you haven't learned, flyouts or passives.
          if it and it.spellID and not it.isPassive and not it.isOffSpec and (spellType == nil or it.itemType == spellType) then
            local name = it.name or SpellName(it.spellID)
            local rank = RankOf(it.subName)
            if rank == 0 then rank = SpellRank(it.spellID) end
            if name then out[#out + 1] = { name = name, id = it.spellID, rank = rank, index = i, line = line } end
          end
        end
      end
    end
  elseif GetNumSpellTabs and GetSpellTabInfo then
    for tab = 1, GetNumSpellTabs() or 0 do
      local _, _, offset, num = GetSpellTabInfo(tab)
      for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
        local name, sub, id
        if GetSpellBookItemName then name, sub = GetSpellBookItemName(i, "spell") end
        if GetSpellBookItemInfo then
          local kind, sid = GetSpellBookItemInfo(i, "spell")
          if kind == "SPELL" then id = sid end
        end
        if id and ((IsPassiveSpell and IsPassiveSpell(i, "spell"))
            or (C_Spell and C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(id))) then
          id = nil
        end
        if name and id then out[#out + 1] = { name = name, id = id, rank = RankOf(sub), index = i, line = tab } end
      end
    end
  end
  return out
end

-- Your best rank of each spell by name, and every spell ID you know.
local known = {}
local function Best()
  local b, ids = {}, {}
  for _, s in ipairs(R.Spellbook()) do
    ids[s.id] = true
    local cur = b[s.name]
    if not cur or s.rank > cur.rank then b[s.name] = s end
  end
  return b, ids
end

local function Pickup(s)
  if C_Spell and C_Spell.PickupSpell then C_Spell.PickupSpell(s.id); return true end
  if PickupSpell then PickupSpell(s.id); return true end
  if C_SpellBook and C_SpellBook.PickupSpellBookItem then
    C_SpellBook.PickupSpellBookItem(s.index, Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0)
    return true
  end
  if PickupSpellBookItem then PickupSpellBookItem(s.index, "spell"); return true end
  return false
end

local function CanChange()
  if InCombatLockdown and InCombatLockdown() then return false end
  if GetCursorInfo and GetCursorInfo() then return false end -- you're dragging something
  return PlaceAction ~= nil and GetActionInfo ~= nil
end

-- Move the buttons on old ranks to the new ones: { [old id] = new spell }. Returns how many.
function R.Apply(moves)
  local changed, names = 0, {}
  for slot = 1, MAX_SLOT do
    local kind, id = GetActionInfo(slot)
    local new = kind == "spell" and moves[id]
    if new and Pickup(new) then
      local held = not GetCursorInfo or GetCursorInfo() == "spell"
      if held then
        PlaceAction(slot)
        changed = changed + 1
        names[new.name] = new.rank
      end
      -- The old rank (swapped onto the cursor), or whatever didn't get picked up.
      if ClearCursor then ClearCursor() end
    end
  end
  if changed > 0 then
    local list = {}
    for name, rank in pairs(names) do list[#list + 1] = rank > 0 and (name .. " (rank " .. rank .. ")") or name end
    table.sort(list)
    ns.Print(("Action bars updated: %s."):format(table.concat(list, ", ")))
  end
  return changed
end

-- The buttons a new spell can go on, in order: the main bar as you see it now (its page, or your
-- stance or form bar), then the extra bars you have shown.
local EXTRA = { { "MultiBarBottomLeft", 61 }, { "MultiBarBottomRight", 49 }, { "MultiBarRight", 25 }, { "MultiBarLeft", 37 } }
function R.OpenSlots()
  local page = GetActionBarPage and GetActionBarPage() or 1
  local bonus = GetBonusBarOffset and GetBonusBarOffset() or 0
  if page == 1 and bonus > 0 then page = (NUM_ACTIONBAR_PAGES or 6) + bonus end
  local firsts = { (page - 1) * 12 + 1 }
  for _, b in ipairs(EXTRA) do
    local f = _G[b[1]]
    -- IsVisible: bar add-ons tuck these frames under a hidden parent and keep them "shown".
    local seen = f and (f.IsVisible and f:IsVisible() or (not f.IsVisible and f.IsShown and f:IsShown()))
    if seen and b[2] ~= firsts[1] then firsts[#firsts + 1] = b[2] end
  end
  local out = {}
  for _, first in ipairs(firsts) do
    for slot = first, first + 11 do
      if not GetActionInfo(slot) then out[#out + 1] = slot end
    end
  end
  return out
end

-- Spells on the stance bar (stances, forms, auras) don't need a button.
local function OnStanceBar(name)
  if not (GetNumShapeshiftForms and GetShapeshiftFormInfo) then return false end
  for i = 1, GetNumShapeshiftForms() or 0 do
    local id = select(4, GetShapeshiftFormInfo(i))
    if id and SpellName(id) == name then return true end
  end
  return false
end

-- Names of the spells on any button, any rank, and in macros that cast them.
local function OnBars()
  local on = {}
  for slot = 1, MAX_SLOT do
    local kind, id = GetActionInfo(slot)
    local name
    if kind == "spell" and id then name = SpellName(id)
    elseif kind == "macro" and id and GetMacroSpell then
      local sp = GetMacroSpell(id)
      name = type(sp) == "number" and SpellName(sp) or (type(sp) == "string" and sp or nil)
    end
    if name then on[name] = true end
  end
  return on
end
R.OnBars = OnBars

-- Your best rank of each spell by name, as of the last look (nil before login).
function R.Known() return best end

-- Put new spells on empty buttons: { [id] = spell }. Returns how many.
function R.Place(spells)
  local list = {}
  for _, s in pairs(spells) do list[#list + 1] = s end
  table.sort(list, function(a, b) return (a.index or 0) < (b.index or 0) end)
  local on, open, placed, full, spots = OnBars(), R.OpenSlots(), {}, {}, {}
  for _, s in ipairs(list) do
    -- Learned another rank while it waited: the best one goes on.
    s = best and best[s.name] or s
    if not on[s.name] and not OnStanceBar(s.name) then
      local slot = open[1]
      local done = false
      if slot and Pickup(s) then
        if not GetCursorInfo or GetCursorInfo() == "spell" then
          PlaceAction(slot)
          table.remove(open, 1)
          on[s.name] = true
          placed[#placed + 1] = s.name
          spots[#spots + 1] = { name = s.name, id = s.id, slot = slot }
          done = true
        end
        if ClearCursor then ClearCursor() end
      end
      if not done then full[#full + 1] = s.name end
    end
  end
  if #placed > 0 then
    -- The toast says it (UI/SpellToast.lua); chat when that's off.
    if ns.db.spellToast == false then ns.Print(("Added to your action bars: %s."):format(table.concat(placed, ", "))) end
    ns.Fire("SpellsPlaced", spots)
  end
  if #full > 0 then
    ns.Print(("Couldn't put %s on your action bars (no empty button?): drag it from your spellbook."):format(table.concat(full, ", ")))
  end
  return #placed
end

-- Bars taken over (a vehicle, mind control, a quest's own bar): wait, or the spell lands there.
local function BarsTakenOver()
  return (HasOverrideActionBar and HasOverrideActionBar()) or (HasVehicleActionBar and HasVehicleActionBar())
    or (IsPossessBarVisible and IsPossessBarVisible()) or false
end

local function TryPending()
  if pending and ns.db and ns.db.rankUp == false then pending = nil end
  if fresh and ns.db and ns.db.newSpells == false then fresh = nil end
  if not (pending or fresh) or not CanChange() then return end
  if pending then
    local moves = pending
    pending = nil
    R.Apply(moves)
  end
  if fresh and not holdFresh and not BarsTakenOver() then
    local spells = fresh
    fresh = nil
    R.Place(spells)
  end
end

-- Look at the spellbook again: anything whose best rank went up moves its buttons along.
-- Only a rank you've just learned counts (not one the spellbook simply reported late), and only
-- over a best rank that had a rank number.
function R.Check()
  local now, ids = Best()
  -- A spell this character has never had (no rank of it, by name, remembered across sessions),
  -- from your class's tabs (not General, which holds professions and racials). It counts when
  -- the client says you learned it, or when it shows up well after login. Several at once with
  -- no word from the client is the spellbook catching up (a slow load, a spec swap): none count.
  local seen = R.Seen()
  local settled = loginAt and GetTime and GetTime() - loginAt >= SETTLE
  local wanted = best and seen and ns.db and ns.db.newSpells ~= false
  local added, told, untold = false, {}, {}
  if seen then
    for name, s in pairs(now) do
      if not seen[name] and not maybe[s.id] then
        if wanted and (s.line or 1) > 1 then
          if learned[s.id] then told[#told + 1] = s
          elseif settled then untold[#untold + 1] = s
          else maybe[s.id] = s end -- the client's word may come a moment later
        else
          seen[name] = true
        end
      end
    end
    for id, s in pairs(maybe) do
      if not ids[id] then
        maybe[id] = nil
      elseif learned[id] then
        told[#told + 1] = s
        maybe[id] = nil
      elseif settled then
        seen[s.name] = true -- never confirmed: part of the login fill-in
        maybe[id] = nil
      end
    end
    if #untold > RESYNC then
      for _, s in ipairs(untold) do seen[s.name] = true end
      untold = {}
    end
    for _, list in ipairs({ told, untold }) do
      for _, s in ipairs(list) do
        seen[s.name] = true
        fresh = fresh or {}
        fresh[s.id] = s
        added = true
      end
    end
    for id in pairs(learned) do if ids[id] and not maybe[id] then learned[id] = nil end end
  end
  if best and ns.db and ns.db.rankUp ~= false then
    for name, s in pairs(now) do
      local was = best[name]
      if was and was.id ~= s.id and s.rank > was.rank and was.rank > 0 and not known[s.id] then
        pending = pending or {}
        pending[was.id] = s
        -- A button already queued for the old best now goes straight to this one.
        for old, to in pairs(pending) do if to.id == was.id then pending[old] = s end end
      end
    end
  end
  best, known = now, ids
  if added then holdFresh = true end
  TryPending()
  if added then
    local function go() holdFresh = nil; TryPending() end
    if C_Timer and C_Timer.After then C_Timer.After(1, go) else go() end
  end
end

-- Names of every spell this character has had, saved per character.
function R.Seen()
  if not ns.char then return nil end
  ns.char.spellsSeen = ns.char.spellsSeen or {}
  return ns.char.spellsSeen
end

local queued = false
local function Queue()
  if queued then return end
  queued = true
  local function run() queued = false; R.Check() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_REGEN_ENABLED",
                    "CURSOR_CHANGED", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_POSSESS_BAR" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("SpellRanks", ev)
ev:SetScript("OnEvent", function(_, event, id)
  if not ns.db then return end
  if event == "LEARNED_SPELL_IN_TAB" or event == "LEARNED_SPELL_IN_SKILL_LINE" then
    if type(id) == "number" then learned[id] = true end
    Queue()
  elseif event == "SPELLS_CHANGED" then Queue()
  else TryPending() end
end)

ns.On("Login", function()
  best, known = Best()
  loginAt = GetTime and GetTime() or 0
  -- What you have now isn't new (the first login with this version, too).
  local seen = R.Seen()
  if seen then for name in pairs(best) do seen[name] = true end end
end)

-- For tests.
function R._reset()
  best, pending, fresh, known, learned, maybe, loginAt, holdFresh = nil, nil, nil, {}, {}, {}, nil, nil
  if ns.char then ns.char.spellsSeen = nil end
end
function R._pending() return pending end
function R._fresh() return fresh end
function R._login(t) loginAt = t end
