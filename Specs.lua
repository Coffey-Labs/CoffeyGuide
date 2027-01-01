-- Coffey's Leveling Guide: your own spec profiles. A profile is a talent plan written as plain text, so
-- it can be kept in a file, posted, edited by hand and pasted back in. (Add-ons can't open files while
-- the game runs: the text goes in and out through the box in UI/SpecBox.lua.)
-- Imported specs are saved for the account, by class, and then work like the built-in plans: tracker,
-- talent window, Learn button, level-up popup and auto-detect.
--
--   CoffeyGuide spec 1
--   Class: Mage
--   Name: Fire
--   10-14: Incineration           one line per level or run of levels, one rank per level
--   15: Ignite
--
-- Optional: Tree, Role, Summary, Author, Source; "Respec at: 40" with "Respec: Ice Lance 1, Shatter 3"
-- (everything you take at the respec). Lines starting with # are comments.
local _, ns = ...
local Specs = {}
ns.Specs = Specs

local HEAD, VERSION = "CoffeyGuide spec", 1
local FIRST, LAST = 10, 60 -- talent levels
local MAX_TEXT = 20000
local FIELD_MAX = { name = 32, role = 60, summary = 200, author = 40, source = 160 }
local CLASS_NAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
                      SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }

-- Text from other people: no color codes, textures or links ("|"), plain quotes and dashes.
local function Clean(text)
  return (tostring(text or ""):gsub("|", ""):gsub("\239\187\191", ""):gsub("\r\n?", "\n"):gsub("\t", " "):gsub("\194\160", " ")
    :gsub("\226\128[\152\153]", "'"):gsub("\226\128[\147\148]", "-"))
end

-- At most n bytes, without cutting a letter in half.
local function Short(s, n)
  if #s <= n then return s end
  s = s:sub(1, n)
  return ns.Trim((s:gsub("[\192-\255][\128-\191]*$", "")))
end

-- The class's talents by lower-case name: { name, tree (1-3), row, max, needs = { name, ranks } }.
local function TalentIndex()
  local byName = {}
  local trees = ns.TALENT_TREES and ns.TALENT_TREES[ns.player.class] or {}
  for t, tree in ipairs(trees) do
    for i, name in ipairs(tree) do
      byName[name:lower()] = { name = name, tree = t, row = tonumber(tree.rows:sub(i, i)), max = tonumber(tree.ranks:sub(i, i)),
                               needs = tree.needs and tree.needs[name] }
    end
  end
  return byName, trees
end

-- Why the next rank of a talent can't be taken with these ranks and points per tree, or nil if it can.
local function Blocked(x, have, spent, trees)
  if (have[x.name] or 0) >= x.max then return ("%s only has %d rank%s"):format(x.name, x.max, x.max == 1 and "" or "s") end
  local want = 5 * (x.row - 1)
  if spent[x.tree] < want then
    return ("%s needs %d points in %s first, and the plan has %d"):format(x.name, want, trees[x.tree].name, spent[x.tree])
  end
  if x.needs and (have[x.needs[1]] or 0) < x.needs[2] then
    return ("%s needs %s %d first"):format(x.name, x.needs[1], x.needs[2])
  end
end

local function Split(ranks, index)
  local n = { 0, 0, 0 }
  for name, r in pairs(ranks) do
    local x = index[name:lower()]
    if x then n[x.tree] = n[x.tree] + r end
  end
  return n
end

-- Take talents one legal rank at a time until `want` (name = ranks) is reached: the tree with the most
-- points first, each from the top. Returns the order, and what's left over if the set isn't possible.
local function LegalOrder(want, index, trees)
  local n = Split(want, index)
  local order = { 1, 2, 3 }
  table.sort(order, function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return a < b end)
  local have, spent, picks = {}, { 0, 0, 0 }, {}
  local moved = true
  while moved do
    moved = false
    for _, t in ipairs(order) do
      for _, name in ipairs(trees[t] or {}) do
        local x = index[name:lower()]
        while (have[name] or 0) < (want[name] or 0) and not Blocked(x, have, spent, trees) do
          have[name] = (have[name] or 0) + 1
          spent[t] = spent[t] + 1
          picks[#picks + 1] = name
          moved = true
        end
      end
    end
  end
  for name, r in pairs(want) do
    if (have[name] or 0) < r then return picks, name end
  end
  return picks
end

---------------------------------------------------------------------------
-- Text to spec
---------------------------------------------------------------------------
-- "Improved Frostbolt 5, Precision 2" -> { ["Improved Frostbolt"] = 5, ["Precision"] = 2 }
local function ParseRespec(text, at, index, trees)
  local set, total = {}, 0
  for part in text:gmatch("[^,]+") do
    local name, r = ns.Trim(part):match("^(.-)%s+(%d+)$")
    local x = name and index[name:lower()]
    if not x then return nil, ('Respec: "%s" should be a talent and its ranks, like "Shatter 3".'):format(ns.Trim(part)) end
    r = tonumber(r)
    if r < 1 or r > x.max then return nil, ("Respec: %s has 1 to %d ranks."):format(x.name, x.max) end
    if set[x.name] then return nil, ("Respec: %s is listed twice."):format(x.name) end
    set[x.name] = r; total = total + r
  end
  if total ~= at - FIRST + 1 then
    return nil, ("The respec at level %d should place %d points; it places %d."):format(at, at - FIRST + 1, total)
  end
  local _, stuck = LegalOrder(set, index, trees)
  if stuck then return nil, ("The respec can't reach %s: the talents above it need more points."):format(stuck) end
  return set
end

-- Read a spec. Returns the plan (same shape as ns.BUILDS entries), or nil and what's wrong with it.
function Specs.Parse(text)
  text = Clean(text)
  if #text > MAX_TEXT then return nil, "That's too long to be a spec." end
  local version
  local f, picks, first, last = {}, {}, nil, nil
  for line in (text .. "\n"):gmatch("(.-)\n") do
    line = ns.Trim(line)
    if not version then
      -- Anything above the first line is skipped (a post's greeting, a code fence).
      version = tonumber(line:lower():match("^" .. HEAD:lower() .. "%s+(%d+)"))
      if version and version > VERSION then
        return nil, "This spec was made with a newer version of the guide. Update the addon to import it."
      end
    elseif line ~= "" and line:sub(1, 1) ~= "#" and line:sub(1, 3) ~= "```" then
      local a, b, name = line:match("^(%d+)%s*%-%s*(%d+)%s*:?%s*(.+)$")
      if not a then a, name = line:match("^(%d+)%s*:?%s*(.+)$"); b = a end
      if a then
        a, b = tonumber(a), tonumber(b)
        if a < FIRST or b > LAST or b < a then
          return nil, ('"%s": talents go from level %d to %d.'):format(Short(line, 60), FIRST, LAST)
        end
        for L = a, b do
          if picks[L] then return nil, ("Level %d is listed twice."):format(L) end
          picks[L] = name
        end
        first, last = math.min(first or a, a), math.max(last or b, b)
      else
        local key, value = line:match("^([%a ]-)%s*:%s*(.*)$")
        if not key then return nil, ('Can\'t read the line "%s".'):format(Short(line, 60)) end
        if value ~= "" then f[key:lower()] = value end
      end
    end
  end
  if not version then return nil, ('A spec starts with the line "%s %d".'):format(HEAD, VERSION) end

  local class
  for token, name in pairs(CLASS_NAMES) do
    if f.class and (f.class:lower() == name:lower()) then class = token end
  end
  if not class then return nil, 'Add the class, like "Class: Mage".' end
  if class ~= ns.player.class then
    return nil, ("This spec is for the %s class. Import it on a character of that class."):format(CLASS_NAMES[class])
  end
  if not f.name then return nil, 'Give it a name, like "Name: My spec".' end
  if not first then return nil, 'No talents yet. Add lines like "10-14: Talent name".' end

  local index, trees = TalentIndex()
  local respecAt, respec = tonumber(f["respec at"]), nil
  if f["respec at"] or f.respec then
    if not respecAt or respecAt <= FIRST or respecAt > LAST or respecAt % 1 ~= 0 or not f.respec then
      return nil, 'A respec needs both lines: "Respec at: 40" and "Respec: Talent 5, Other talent 2".'
    end
    local err
    respec, err = ParseRespec(f.respec, respecAt, index, trees)
    if not respec then return nil, err end
  end

  local talents, have, spent = {}, {}, { 0, 0, 0 }
  for L = FIRST, last do
    if not picks[L] then return nil, ("Level %d has no talent."):format(L) end
    local x = index[picks[L]:lower()]
    if not x then return nil, ('Level %d: %s has no talent called "%s".'):format(L, CLASS_NAMES[class], Short(picks[L], 40)) end
    if L == respecAt then
      -- This level's line names one of the talents the respec takes.
      if not respec[x.name] then return nil, ("Level %d: %s isn't in the respec."):format(L, x.name) end
      have = {}
      for name, r in pairs(respec) do have[name] = r end
      spent = Split(respec, index)
    else
      local why = Blocked(x, have, spent, trees)
      if why then return nil, ("Level %d: %s."):format(L, why) end
      have[x.name] = (have[x.name] or 0) + 1
      spent[x.tree] = spent[x.tree] + 1
    end
    talents[L] = { x.name, have[x.name], trees[x.tree].name }
  end
  if respecAt and last < respecAt then return nil, ("The talents stop before the respec at level %d."):format(respecAt) end

  local main = 1
  for t = 2, 3 do if spent[t] > spent[main] then main = t end end
  local tree = trees[main].name
  if f.tree then
    tree = nil
    for _, t in ipairs(trees) do if t.name:lower() == f.tree:lower() then tree = t.name end end
    if not tree then
      return nil, ('"Tree: %s" should be %s, %s or %s.'):format(Short(f.tree, 30), trees[1].name, trees[2].name, trees[3].name)
    end
  end
  local points = table.concat(spent, "/")
  local function Field(key) return f[key] and Short(f[key], FIELD_MAX[key]) end
  local name = Field("name")
  return { key = "my:" .. name:lower(), custom = true, name = name, tree = tree, role = Field("role") or "Your own spec",
           summary = Field("summary") or points, author = Field("author"), source = Field("source"),
           respecAt = respecAt, respec = respec, talents = talents, points = points, last = last }
end

---------------------------------------------------------------------------
-- Spec to text
---------------------------------------------------------------------------
local function Write(b)
  local out = { ("%s %d"):format(HEAD, VERSION), "Class: " .. CLASS_NAMES[ns.player.class], "Name: " .. b.name }
  local function add(label, value) if value and value ~= "" then out[#out + 1] = label .. ": " .. Clean(value) end end
  add("Tree", b.tree); add("Role", b.role); add("Summary", b.summary)
  out[#out + 1] = "Author: " .. Clean(b.author or "") -- kept when empty: there to fill in
  add("Source", b.source)
  if b.respecAt and b.respec then
    out[#out + 1] = "Respec at: " .. b.respecAt
    local list = {}
    for _, tree in ipairs(ns.TALENT_TREES[ns.player.class]) do
      for _, name in ipairs(tree) do if b.respec[name] then list[#list + 1] = name .. " " .. b.respec[name] end end
    end
    out[#out + 1] = "Respec: " .. table.concat(list, ", ")
  end
  out[#out + 1] = "# The level, or levels, and the talent to take: one rank per level."
  local L = FIRST
  while L <= LAST do
    local p = b.talents[L]
    if p then
      local to = L
      while b.talents[to + 1] and b.talents[to + 1][1] == p[1] do to = to + 1 end
      out[#out + 1] = (to > L and (L .. "-" .. to) or tostring(L)) .. ": " .. p[1]
      L = to
    end
    L = L + 1
  end
  return table.concat(out, "\n") .. "\n"
end

-- A talent plan (built-in or your own) as text.
function Specs.Text(build) return build and build.talents and Write(build) or nil end

-- The talents this character has now, as text, in an order the game allows (it doesn't say which order
-- you took them in). Nil before the first point, or when no talent's name is known (other languages).
function Specs.MyTalents()
  ns.ScanTalents()
  local index, trees = TalentIndex()
  local want, any = {}, false
  for name, info in pairs(ns.talents.byName) do
    local x = index[name:lower()]
    if x and (info.rank or 0) > 0 then want[x.name] = math.min(info.rank, x.max); any = true end
  end
  if not any then return nil end
  local picks = LegalOrder(want, index, trees)
  local talents, main, n = {}, 1, Split(want, index)
  for i, name in ipairs(picks) do
    if FIRST + i - 1 <= LAST then talents[FIRST + i - 1] = { name } end
  end
  for t = 2, 3 do if n[t] > n[main] then main = t end end
  return Write({ name = "My " .. trees[main].name, tree = trees[main].name, summary = table.concat(n, "/"), talents = talents })
end

---------------------------------------------------------------------------
-- Saved specs
---------------------------------------------------------------------------
-- Put this class's saved specs after the built-in plans.
function Specs.Load()
  local class = ns.player.class
  if not class then return end
  local list = ns.BUILDS[class] or {}
  ns.BUILDS[class] = list
  for i = #list, 1, -1 do if list[i].custom then table.remove(list, i) end end
  local mine = {}
  for _, b in pairs(ns.db.specs and ns.db.specs[class] or {}) do
    if type(b) == "table" and b.key and b.name and type(b.talents) == "table" then mine[#mine + 1] = b end
  end
  table.sort(mine, function(a, b) return a.key < b.key end)
  for _, b in ipairs(mine) do list[#list + 1] = b end
end

function Specs.Saved(key)
  local mine = ns.db.specs and ns.db.specs[ns.player.class]
  return mine and mine[key] or nil
end

-- Save a parsed spec (one with the same name is replaced) and follow it on this character.
function Specs.Save(b)
  local class = ns.player.class
  ns.db.specs = ns.db.specs or {}
  ns.db.specs[class] = ns.db.specs[class] or {}
  ns.db.specs[class][b.key] = b
  Specs.Load()
  ns.PickBuild(b.key)
end

-- Forget one. Characters that followed it go back to auto-detect.
function Specs.Delete(key)
  if not Specs.Saved(key) then return false end
  ns.db.specs[ns.player.class][key] = nil
  Specs.Load()
  ns.PickBuild(ns.char.build ~= key and ns.char.build or nil)
  return true
end
