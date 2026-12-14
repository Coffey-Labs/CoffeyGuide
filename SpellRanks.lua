-- Coffey's Leveling Guide spell ranks: when you learn a new rank of a spell, the action bar
-- buttons that had your best rank move up to the new one. Buttons you keep on a lower rank on
-- purpose (a cheap rank 1 Frostbolt to slow, a small Heal) are left alone, and so are macros and
-- items. Action bars can't change in combat: it waits until the fight ends, and until nothing is
-- on the cursor.
local ADDON, ns = ...

local R = {}
ns.SpellRanks = R

local MAX_SLOT = 180
local best         -- name -> { id, rank, index } of your best rank, as of the last look
local pending      -- { old id -> new id } waiting for combat or the cursor to clear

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
            if name then out[#out + 1] = { name = name, id = it.spellID, rank = rank, index = i } end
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
        if name and id then out[#out + 1] = { name = name, id = id, rank = RankOf(sub), index = i } end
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

local function TryPending()
  if pending and ns.db and ns.db.rankUp == false then pending = nil end
  if not pending or not CanChange() then return end
  local moves = pending
  pending = nil
  R.Apply(moves)
end

-- Look at the spellbook again: anything whose best rank went up moves its buttons along.
-- Only a rank you've just learned counts (not one the spellbook simply reported late), and only
-- over a best rank that had a rank number.
function R.Check()
  local now, ids = Best()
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
  TryPending()
end

local queued = false
local function Queue()
  if queued then return end
  queued = true
  local function run() queued = false; R.Check() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_REGEN_ENABLED", "CURSOR_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("SpellRanks", ev)
ev:SetScript("OnEvent", function(_, event)
  if not ns.db then return end
  if event == "PLAYER_REGEN_ENABLED" or event == "CURSOR_CHANGED" then TryPending() else Queue() end
end)

ns.On("Login", function() best, known = Best() end)

-- For tests.
function R._reset() best, pending, known = nil, nil, {} end
function R._pending() return pending end
