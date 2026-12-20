-- Coffey's Leveling Guide: Self-Found (a WoW Forever Hardcore option, from February 2027).
--
-- A Self-Found character can't trade, use mail or the Auction House: gear comes from drops, quests,
-- vendors, reputation, or the character's own crafting with mats it gathered. It's chosen at
-- character creation and can be turned off (for good) at a city vendor, so it's watched live.
--
-- Detection: the game's own answer when the client has one, else the Self-Found buff, else the
-- player's choice. On the 1.60.2 PTR (Dec 2026) the client has no Self-Found call for the character
-- (only IsSelfFoundAllowed, and the SelfFoundAllowed game rule, which are on for everyone there);
-- the buff is "Self-Found Adventurer", spell 431567, as in Classic Era. It's also matched by name. /cguide hardcore diag saves the player's buffs and
-- any C_GameRules function named SelfFound in CoffeyGuideCharDB.hcDiag, for checking on the PTR.
-- ns.char.selfFound: nil = automatic, true = on, false = off.
local ADDON, ns = ...

ns.SelfFound = {}
local SF = ns.SelfFound

local BUFF_IDS = { 431567 }
local API_NAMES = { "IsSelfFoundActive", "IsSelfFound" }   -- "...Allowed" says what the realm permits, not the character

local function Try(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
end

local function BuffAt(i)
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    local a = Try(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
    if type(a) == "table" then return a.name, a.spellId end
    return nil
  end
  if UnitBuff then
    local ok, name, _, _, _, _, _, _, _, id = pcall(UnitBuff, "player", i)
    if ok then return name, id end
  end
end

local function HasBuff()
  if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
    for _, id in ipairs(BUFF_IDS) do
      if Try(C_UnitAuras.GetPlayerAuraBySpellID, id) then return true, "buff " .. id end
    end
  end
  for i = 1, 40 do
    local name, id = BuffAt(i)
    if not name then break end
    if name:find("Self%-Found") or ns.Contains(BUFF_IDS, id) then return true, "buff " .. name end
  end
  return false
end

local detected, detectedBy
function SF.Detect()
  detected, detectedBy = nil, nil
  for _, n in ipairs(API_NAMES) do
    local v = C_GameRules and Try(C_GameRules[n])
    if v ~= nil then detected, detectedBy = v and true or false, "C_GameRules." .. n; return detected, detectedBy end
  end
  if Enum and type(Enum.GameRule) == "table" and C_GameRules and C_GameRules.IsGameRuleActive then
    for name, id in pairs(Enum.GameRule) do
      -- (SelfFoundAllowed is on for every character on a Hardcore server: not this character's state.)
      if type(name) == "string" and name:find("SelfFound") and not name:find("Allowed") then
        local v = Try(C_GameRules.IsGameRuleActive, id)
        if v ~= nil then detected, detectedBy = v and true or false, "game rule " .. name; return detected, detectedBy end
      end
    end
  end
  local has, by = HasBuff()
  if has then detected, detectedBy = true, by end
  return detected, detectedBy
end

function SF.Detected() return detected, detectedBy end

function SF.Active()
  local c = ns.char
  if c and c.selfFound ~= nil then return c.selfFound end
  return detected == true
end
ns.IsSelfFound = SF.Active

function SF.Choice()
  local v = ns.char and ns.char.selfFound
  if v == nil then return "auto" end
  return v and "on" or "off"
end

function SF.SetChoice(v)
  if not ns.char then return end
  if v == "on" then ns.char.selfFound = true elseif v == "off" then ns.char.selfFound = false else ns.char.selfFound = nil end
  ns.Fire("SelfFoundChanged", SF.Active())
  ns.Fire("RefreshGuide")
end

-- Re-checked when the player's buffs change (at most once a second): Self-Found can be dropped mid-run.
local pending
local function Recheck()
  pending = nil
  local before = SF.Active()
  SF.Detect()
  if SF.Active() ~= before then ns.Fire("SelfFoundChanged", SF.Active()); ns.Fire("RefreshGuide") end
end
SF.Recheck = Recheck

local ev = CreateFrame("Frame")
if ev.RegisterUnitEvent then ev:RegisterUnitEvent("UNIT_AURA", "player") else ev:RegisterEvent("UNIT_AURA") end
ev:SetScript("OnEvent", function(_, _, unit)
  if unit and unit ~= "player" then return end
  if pending or not ns.char then return end
  pending = true
  if C_Timer and C_Timer.After then C_Timer.After(1, Recheck) else Recheck() end
end)

ns.On("Login", function() SF.Detect() end)

-- For /cguide hardcore diag.
function SF.Diagnose(d)
  d.selfFoundApi = {}
  if type(C_GameRules) == "table" then
    for k, f in pairs(C_GameRules) do
      if type(k) == "string" and k:find("SelfFound") and type(f) == "function" then
        local ok, v = pcall(f)
        d.selfFoundApi[k] = ok and tostring(v) or "error"
      end
    end
  end
  d.buffs = {}
  for i = 1, 40 do
    local name, id = BuffAt(i)
    if not name then break end
    d.buffs[#d.buffs + 1] = tostring(name) .. " (" .. tostring(id) .. ")"
  end
  local got, by = SF.Detect()
  d.selfFound = got == nil and "can't tell" or tostring(got)
  d.selfFoundBy = by
end

function SF.Slash(arg)
  arg = (arg or ""):lower()
  if arg == "on" or arg == "off" or arg == "auto" then
    SF.SetChoice(arg)
  elseif arg ~= "" then
    ns.Print("/cguide selffound [on | off | auto]")
    return
  end
  local got, by = SF.Detect()
  ns.Print(("Self-Found: %s (%s)."):format(SF.Active() and "on" or "off", SF.Choice() == "auto" and "automatic" or "your choice"))
  ns.Print("The game says: " .. (got and ("Self-Found (" .. by .. ")") or "can't tell")
    .. ". /cguide hardcore diag lists your buffs.")
end

---------------------------------------------------------------------------
-- Tips (Gold & Extras tab): a tip that assumes the Auction House, trading or mail can carry a
-- Self-Found version: sfTitle and sfText replace its title and text, sfCut drops phrases from it,
-- and sf = "hide" leaves it out.
---------------------------------------------------------------------------
function SF.TipShown(t) return not (t.sf == "hide" and SF.Active()) end

function SF.TipTitle(t)
  return (SF.Active() and t.sfTitle) or t.title
end

function SF.TipText(t)
  if not SF.Active() then return t.text end
  if t.sfText then return t.sfText end
  local text = t.text or ""
  for _, cut in ipairs(t.sfCut or {}) do
    local a, b = text:find(cut, 1, true)
    if a then text = text:sub(1, a - 1) .. text:sub(b + 1) end
  end
  return text
end

---------------------------------------------------------------------------
-- Professions: the pair a Self-Found character should take. With no Auction House or trading you
-- make your own gear from mats you gather, so the crafting skill comes from your class's gear list
-- (crafted picks by profession, for your spec) and the second skill is the one that feeds it.
-- The armor your class wears is the default; the gear list only overrides it when another craft
-- has clearly more picks (MARGIN), since the counts are small.
---------------------------------------------------------------------------
local ARMOR_CRAFT = { WARRIOR = "Blacksmithing", PALADIN = "Blacksmithing", HUNTER = "Leatherworking",
  SHAMAN = "Leatherworking", ROGUE = "Leatherworking", DRUID = "Leatherworking",
  PRIEST = "Tailoring", MAGE = "Tailoring", WARLOCK = "Tailoring" }
local PARTNER = { Blacksmithing = "Mining", Engineering = "Mining", Leatherworking = "Skinning",
  Alchemy = "Herbalism", Tailoring = "Enchanting", Enchanting = "Tailoring" }
local WHY = {
  Mining = "Mining gives the bars you smith; you can't buy them.",
  Skinning = "Skinning gives the leather you work; you can't buy it.",
  Herbalism = "Herbalism gives the herbs you brew; you can't buy them.",
  Enchanting = "Tailoring needs no gatherer (cloth drops from humanoids), and Enchanting turns the gear you find into enchants for yours: nobody can enchant for you.",
  Tailoring = "Tailoring makes cloth gear and things to disenchant, and nobody can enchant for you.",
}
local MARGIN = 2
-- Classes whose pair stays with their armor whatever the gear list says. Rogues: the list's crafted
-- picks are swords (Blacksmithing), but Leatherworking covers all their armor.
local ARMOR_ONLY = { ROGUE = true }
local SECONDARY = { ["First Aid"] = true, Cooking = true, Fishing = true }
SF.PARTNER = PARTNER

function SF.ProfessionPlan()
  local class = ns.player.class
  local specs = ns.GEAR and ns.GEAR[class] or {}
  local spec = ns.MatchSpec(specs, ns.ActiveSpec and ns.ActiveSpec())
  local lists = {}
  if spec then lists[1] = specs[spec] else for _, l in pairs(specs) do lists[#lists + 1] = l end end
  local counts = {}
  for _, l in ipairs(lists) do
    for _, it in ipairs(l) do
      local prof = SF.Crafted(it.source)
      if prof then counts[prof] = (counts[prof] or 0) + 1 end
    end
  end
  local default = ARMOR_CRAFT[class] or "Tailoring"
  local craft, by = default, "armor"
  if not ARMOR_ONLY[class] then
    for prof, n in pairs(counts) do
      if PARTNER[prof] and n >= (counts[craft] or 0) + MARGIN then craft, by = prof, "gear" end
    end
  end
  local sorted = {}
  for prof, n in pairs(counts) do sorted[#sorted + 1] = { prof, n } end
  table.sort(sorted, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  return { craft = craft, second = PARTNER[craft], by = by, spec = spec, counts = sorted, picks = counts[craft] or 0 }
end

-- The Professions tab's card: title and lines.
function SF.ProfessionCard()
  local p = SF.ProfessionPlan()
  local have = {}
  for _, x in ipairs(ns.profs or {}) do if x.name then have[x.name] = x.rank or 0 end end
  local function mark(name)
    return have[name] and (ns.C("good") .. name .. "|r") or name
  end
  local title = ns.C("warn") .. "Self-Found pair:|r " .. mark(p.craft) .. " + " .. mark(p.second)
  local lines = {}
  local who = p.spec and (p.spec .. " " .. (ns.player.className or "")) or (ns.player.className or "your class")
  if p.picks > 0 then
    lines[#lines + 1] = ("%d of the %s gear picks are %s crafts, and you can only wear crafts you make yourself."):format(p.picks, who, p.craft)
  else
    lines[#lines + 1] = ("%s makes the armor you wear, and you can only wear crafts you make yourself."):format(p.craft)
  end
  if WHY[p.second] then lines[#lines + 1] = WHY[p.second] end
  local others = {}
  for _, c in ipairs(p.counts) do if c[1] ~= p.craft then others[#others + 1] = c[1] .. " " .. c[2] end end
  if #others > 0 then lines[#lines + 1] = "|cff808080Other crafts in your gear list: " .. table.concat(others, ", ") .. ".|r" end
  local off = {}
  for name in pairs(have) do
    if name ~= p.craft and name ~= p.second and ns.PROFESSIONS and ns.PROFESSIONS[name] and not SECONDARY[name] then off[#off + 1] = name end
  end
  table.sort(off)
  if #off > 0 then lines[#lines + 1] = ns.C("warn") .. "You have " .. table.concat(off, " and ") .. ":|r fine, as long as one skill feeds the other." end
  lines[#lines + 1] = "Keep First Aid and Cooking too: in Forever, First Aid makes the bandages and healing potions, and you can't buy either."
  return title, lines, p
end

---------------------------------------------------------------------------
-- Gear: what a Self-Found character can get. Sources in the gear data read "Crafted: Tailoring 310
-- (BoP, crafter only)", "Drop: ...", "Quest: ...", "Vendor: ...", "Rep: ...". Only crafted items
-- depend on you: Self-Found can use what it crafts itself, so it needs that profession.
---------------------------------------------------------------------------
-- source -> profession, skill (nil when it isn't crafted)
function SF.Crafted(source)
  local prof, skill = (source or ""):match("^Crafted:%s*(%a+)%s*(%d*)")
  if prof then return prof, tonumber(skill) end
end

local function MyRank(prof)
  for _, p in ipairs(ns.profs or {}) do
    if p.name and p.name:lower() == prof:lower() then return p.rank or 0 end
  end
end

-- Whether Self-Found can get an item from this source: true, or false and the profession it needs.
function SF.Gettable(source)
  if not source then return nil end   -- unknown
  local prof, skill = SF.Crafted(source)
  if not prof then return true end
  local rank = MyRank(prof)
  if rank then return true, prof, skill, rank end
  return false, prof, skill
end

-- Where an alternative comes from. The gear data's own source when the item is a main pick
-- somewhere (ns.GEAR_SOURCE, every class), else QuestieDB's item record, read live through its
-- public API when it's installed (never copied into this addon): a quest reward your race can get,
-- a vendor on your side, NPC drops, then containers. An item QuestieDB knows but has no source for
-- is most likely crafted. Returns a source string ("Quest: ...", "Vendor: ...", "Drop: ...",
-- "Container: ...", "Crafted or unknown source"), or nil when there's nothing to go on.
local MANY_DROPS = 25   -- more NPCs than this: a world drop
local altCache = {}

local function RaceAllowed(mask)
  if type(mask) ~= "number" or mask == 0 then return true end
  local id = UnitRace and select(3, UnitRace("player"))
  if type(id) ~= "number" or id < 1 then return true end
  return math.floor(mask / 2 ^ (id - 1)) % 2 == 1
end

local function SideAllowed(friendly)
  if type(friendly) ~= "string" or friendly == "" then return true end
  local f = ns.player.faction
  return not f or friendly:find(f:sub(1, 1), 1, true) ~= nil
end

local function FromQuestie(id)
  local S = ns.Spawns
  local lib = S and S.Available() and S.Lib()
  if not lib then return nil end
  local I, Q, N, O = lib.Item, lib.Quest, lib.Npc, lib.Object
  local function list(v) return type(v) == "table" and v or {} end
  for _, q in ipairs(list(S.Call(I, "questRewards", id))) do
    if RaceAllowed(S.Call(Q, "requiredRaces", q)) then
      return "Quest: " .. tostring(S.Call(Q, "name", q) or q)
    end
  end
  for _, n in ipairs(list(S.Call(I, "vendors", id))) do
    if SideAllowed(S.Call(N, "friendlyToFaction", n)) then
      return "Vendor: " .. tostring(S.Call(N, "name", n) or n)
    end
  end
  local drops = list(S.Call(I, "npcDrops", id))
  if #drops > MANY_DROPS then return "Drop: world drop (" .. #drops .. " kinds of mob)" end
  if #drops > 0 then
    return "Drop: " .. tostring(S.Call(N, "name", drops[1]) or drops[1]) .. (#drops > 1 and (" and " .. (#drops - 1) .. " more") or "")
  end
  local objs = list(S.Call(I, "objectDrops", id))
  if #objs > 0 then return "Container: " .. tostring(S.Call(O, "name", objs[1]) or objs[1]) end
  if S.Call(I, "name", id) then return "Crafted or unknown source" end
end

function SF.AltSource(id)
  if not id then return nil end
  local src = ns.GEAR_SOURCE and ns.GEAR_SOURCE[id]
  if src then return src end
  local c = altCache[id]
  if c ~= nil then return c or nil end
  local v = FromQuestie(id)
  -- Only remembered once QuestieDB has answered: before it loads, ask again next time.
  if v or (ns.Spawns and ns.Spawns.Available()) then altCache[id] = v or false end
  return v
end
function SF._reset() wipe(altCache) end

-- Gettable by a Self-Found character, for an alternative's source: crafted ones by your own
-- profession, world drops count but rank last, "unknown" counts as not.
local function AltRank(src)
  if not src then return nil end
  if src == "Crafted or unknown source" then return false end
  local ok = SF.Gettable(src)
  if not ok then return false end
  if src:find("^Drop: world drop") then return 3 end
  if src:find("^Drop:") or src:find("^Container:") then return 2 end
  return 1
end

-- For a gear list entry: a note for the Gear tab, and the best alternative Self-Found can get when
-- the pick itself needs a profession you don't have: quests, vendors, reputation and your own crafts
-- first, then named drops, then world drops.
function SF.GearNote(it)
  local ok, prof, skill, rank = SF.Gettable(it.source)
  if ok == nil then return nil end
  if ok and prof then
    if skill and rank < skill then
      return ns.C("warn") .. ("Self-Found: you can make this at %s %d (you're %d)."):format(prof, skill, rank) .. "|r"
    end
    return ns.C("good") .. ("Self-Found: you can make this (%s)."):format(prof) .. "|r"
  end
  if ok then return nil end
  local note = ns.C("bad") .. ("Self-Found: needs your own %s%s."):format(prof, skill and (" " .. skill) or "") .. "|r"
  local best, bestRank, bestSrc, unknown = nil, nil, nil, 0
  for _, a in ipairs(it.alt or {}) do
    local src = SF.AltSource(a[2])
    local r = AltRank(src)
    if r == nil then unknown = unknown + 1
    elseif r and (not bestRank or r < bestRank) then best, bestRank, bestSrc = a, r, src end
  end
  if best then
    return note .. "\n" .. ns.C("good") .. "Self-Found pick:|r " .. best[1] .. "  |cff808080" .. bestSrc .. "|r", best
  end
  if unknown > 0 then
    local S = ns.Spawns
    if S and not S.Available() then
      return note .. "  |cff808080With the QuestieDB addon enabled, the guide can find an alternative you can get.|r"
    end
    return note .. "  |cff808080Check where the alternatives come from.|r"
  end
  return note .. "  |cff808080None of the alternatives can be had Self-Found either.|r"
end
