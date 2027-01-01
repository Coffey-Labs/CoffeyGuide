-- Coffey's Leveling Guide gear advisor: scores items with spec stat weights, flags bag upgrades,
-- annotates tooltips and recommends quest rewards.
local ADDON, ns = ...
ns.WEIGHTS = ns.WEIGHTS or {}
local G = {}
ns.Gear = G

-- GetItemStats key (with _SHORT removed) -> weight key
local STATMAP = {
  ITEM_MOD_STRENGTH = "STR", ITEM_MOD_AGILITY = "AGI", ITEM_MOD_STAMINA = "STA", ITEM_MOD_INTELLECT = "INT",
  ITEM_MOD_SPIRIT = "SPI", ITEM_MOD_ATTACK_POWER = "AP", ITEM_MOD_RANGED_ATTACK_POWER = "RAP",
  ITEM_MOD_FERAL_ATTACK_POWER = "AP", ITEM_MOD_SPELL_DAMAGE_DONE = "SP", ITEM_MOD_SPELL_POWER = "SP",
  ITEM_MOD_SPELL_HEALING_DONE = "HEAL", ITEM_MOD_HIT_RATING = "HIT", ITEM_MOD_HIT_MELEE_RATING = "HIT",
  ITEM_MOD_HIT_RANGED_RATING = "HIT", ITEM_MOD_CRIT_RATING = "CRIT", ITEM_MOD_CRIT_MELEE_RATING = "CRIT",
  ITEM_MOD_CRIT_RANGED_RATING = "CRIT", ITEM_MOD_HIT_SPELL_RATING = "SPELLHIT", ITEM_MOD_CRIT_SPELL_RATING = "SPELLCRIT",
  ITEM_MOD_MANA_REGENERATION = "MP5", ITEM_MOD_HEALTH_REGENERATION = "HP5", ITEM_MOD_DAMAGE_PER_SECOND = "DPS",
  RESISTANCE0_NAME = "ARMOR", ITEM_MOD_DEFENSE_SKILL_RATING = "DEF", ITEM_MOD_DODGE_RATING = "DODGE",
  ITEM_MOD_PARRY_RATING = "PARRY", ITEM_MOD_BLOCK_RATING = "BLOCK", ITEM_MOD_BLOCK_VALUE = "BLOCKVALUE",
}

-- Fallback weights when no research data exists for the spec.
local FALLBACK = {
  WARRIOR = { STR = 1, AGI = 0.6, STA = 0.5, AP = 0.45, HIT = 10, CRIT = 10, DPS = 3, ARMOR = 0.01 },
  PALADIN = { STR = 1, AGI = 0.5, STA = 0.5, INT = 0.35, SPI = 0.2, AP = 0.45, HIT = 10, CRIT = 10, DPS = 3, ARMOR = 0.01 },
  ROGUE   = { AGI = 1, STR = 0.5, STA = 0.4, AP = 0.45, HIT = 12, CRIT = 10, DPS = 3, ARMOR = 0.01 },
  HUNTER  = { AGI = 1, STA = 0.4, INT = 0.3, RAP = 0.45, AP = 0.2, HIT = 12, CRIT = 10, DPS = 2.5, ARMOR = 0.01 },
  SHAMAN  = { STR = 1, AGI = 0.6, INT = 0.5, STA = 0.5, SPI = 0.2, AP = 0.45, SP = 0.6, CRIT = 10, DPS = 3 },
  DRUID   = { AGI = 1, STR = 0.8, STA = 0.6, INT = 0.4, SPI = 0.3, AP = 0.45, CRIT = 10, HIT = 10 },
  PRIEST  = { INT = 1, SPI = 0.9, STA = 0.5, SP = 0.9, HEAL = 0.5, SPELLCRIT = 8, MP5 = 1.5 },
  MAGE    = { INT = 1, SPI = 0.6, STA = 0.5, SP = 1.1, SPELLHIT = 10, SPELLCRIT = 8, MP5 = 1.2 },
  WARLOCK = { INT = 0.8, SPI = 0.7, STA = 1, SP = 1.1, SPELLHIT = 10, SPELLCRIT = 6, MP5 = 1 },
}

-- Armor types: classID 4 subclasses 1 cloth, 2 leather, 3 mail, 4 plate.
local ARMOR_BEST = {
  WARRIOR = function(l) return l >= 40 and 4 or 3 end, PALADIN = function(l) return l >= 40 and 4 or 3 end,
  HUNTER = function(l) return l >= 40 and 3 or 2 end, SHAMAN = function(l) return l >= 40 and 3 or 2 end,
  ROGUE = function() return 2 end, DRUID = function() return 2 end,
  PRIEST = function() return 1 end, MAGE = function() return 1 end, WARLOCK = function() return 1 end,
}
-- Weapon subclasses (classID 2) each class can use.
local WEAPONS = {
  WARRIOR = { [0]=1, [1]=1, [2]=1, [3]=1, [4]=1, [5]=1, [6]=1, [7]=1, [8]=1, [10]=1, [13]=1, [15]=1, [16]=1, [18]=1 },
  PALADIN = { [0]=1, [1]=1, [4]=1, [5]=1, [6]=1, [7]=1, [8]=1 },
  HUNTER  = { [0]=1, [1]=1, [2]=1, [3]=1, [6]=1, [7]=1, [8]=1, [10]=1, [13]=1, [15]=1, [16]=1, [18]=1 },
  ROGUE   = { [2]=1, [3]=1, [4]=1, [7]=1, [13]=1, [15]=1, [16]=1, [18]=1 },
  SHAMAN  = { [0]=1, [1]=1, [4]=1, [5]=1, [10]=1, [13]=1, [15]=1 },
  DRUID   = { [4]=1, [5]=1, [6]=1, [10]=1, [13]=1, [15]=1 },
  PRIEST  = { [4]=1, [10]=1, [15]=1, [19]=1 },
  MAGE    = { [7]=1, [10]=1, [15]=1, [19]=1 },
  WARLOCK = { [7]=1, [10]=1, [15]=1, [19]=1 },
}
local CAN_SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELIC = { PALADIN = 7, DRUID = 8, SHAMAN = 9 } -- libram / idol / totem subclass

local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_SHIELD = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

function G.Weights()
  local class = ns.player.class
  local byClass = ns.WEIGHTS[class]
  local spec = byClass and ns.MatchSpec(byClass, ns.ActiveSpec())
  local w = spec and byClass[spec]
  if w then
    local t = ((ns.player.level or 1) >= 60 and w.endgame) or w.leveling or w.endgame
    if t then return t, spec end
  end
  return FALLBACK[class] or FALLBACK.WARRIOR, spec or "general"
end

local function GetStats(link)
  if C_Item and C_Item.GetItemStats then return C_Item.GetItemStats(link) end
  if GetItemStats then return GetItemStats(link) end
end

local function ItemInstant(link)
  if C_Item and C_Item.GetItemInfoInstant then return C_Item.GetItemInfoInstant(link) end
  return GetItemInfoInstant and GetItemInfoInstant(link)
end

-- Off-hand weapons need Dual Wield (Rogues from the start, Warriors and Hunters from level 20).
local DUAL_WIELD = { ROGUE = 1, WARRIOR = 20, HUNTER = 20 }
local function DualWields()
  if CanDualWield then
    local ok, can = pcall(CanDualWield)
    if ok and can ~= nil then return can and true or false end
  end
  local from = DUAL_WIELD[ns.player.class]
  return from ~= nil and (ns.player.level or 1) >= from
end

-- What the game itself says: a tooltip line in red is a requirement you don't meet ("Classes:
-- Shaman", a weapon skill you haven't trained, "Requires Engineering (200)", a race or
-- reputation). The level line is left out (bag scans and rewards check that on their own, and
-- the tooltip may show a coming upgrade), and so is durability (a broken item can be repaired).
local function Pattern(fmt)
  if type(fmt) ~= "string" then return nil end
  -- Positional forms ("%1$d") as well as plain ones.
  local pat = fmt:gsub("%%%d+%$", "%%"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%d", "%%d+"):gsub("%%s", ".+")
  return "^" .. pat
end
local IGNORE = {}
for _, fmt in ipairs({ ITEM_MIN_LEVEL or "Requires Level %d", DURABILITY_TEMPLATE or "Durability %d / %d" }) do
  IGNORE[#IGNORE + 1] = Pattern(fmt)
end
local function IsRed(c)
  if type(c) ~= "table" then return false end
  local r, g, b = c.r, c.g, c.b
  if not r and c.GetRGB then r, g, b = c:GetRGB() end
  return r and r > 0.9 and g < 0.25 and b < 0.25 or false
end
local function Blocks(text, color)
  if not text or text == "" or not IsRed(color) then return false end
  for _, pat in ipairs(IGNORE) do if text:find(pat) then return false end end
  return true
end

local scanTip, scanning
local function TooltipLines(link)
  local out = {}
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      for _, line in ipairs(data.lines) do
        if line.leftText == nil and line.args and TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, line) end
        out[#out + 1] = { line.leftText, line.leftColor }
        out[#out + 1] = { line.rightText, line.rightColor }
      end
      return out, #data.lines
    end
  end
  if not CreateFrame then return out, 0 end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "CoffeyGuideScanTip", nil, "GameTooltipTemplate")
  end
  scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
  scanning = true
  pcall(scanTip.SetHyperlink, scanTip, link)
  scanning = false
  local n = scanTip:NumLines() or 0
  for i = 1, n do
    for _, side in ipairs({ "Left", "Right" }) do
      local fs = _G["CoffeyGuideScanTipText" .. side .. i]
      if fs and fs:IsShown() then
        local r, g, b = fs:GetTextColor()
        out[#out + 1] = { fs:GetText(), { r = r, g = g, b = b } }
      end
    end
  end
  scanTip:Hide()
  return out, n
end

-- true when the game marks the item as something you can't use; nil when it can't tell yet
-- (item not loaded). Answers are kept until your level, skills or spells change.
local blocked, blockedCount = {}, 0
function G.Blocked(link)
  if blocked[link] ~= nil then return blocked[link] end
  local lines, n = TooltipLines(link)
  if n < 2 then return nil end
  -- Not loaded yet ("Retrieving item information"): ask again later.
  if RETRIEVING_ITEM_INFO and lines[1] and lines[1][1] == RETRIEVING_ITEM_INFO then return nil end
  local result = false
  for _, l in ipairs(lines) do if Blocks(l[1], l[2]) then result = true; break end end
  if blockedCount > 400 then wipe(blocked); blockedCount = 0 end
  blocked[link], blockedCount = result, blockedCount + 1
  return result
end
-- onlyBlocked: keep the "usable" answers (a reputation gain can only unblock items).
function G.ForgetBlocked(onlyBlocked)
  if not onlyBlocked then wipe(blocked); blockedCount = 0; return end
  for k, v in pairs(blocked) do if v then blocked[k] = nil; blockedCount = blockedCount - 1 end end
end

-- Can the player use this item at all (and is it their best armor type)? The class rules come
-- first, then the game's own word (red tooltip lines), so nothing is suggested that the game
-- won't let you equip.
-- Returns usable, multiplier
function G.Usable(link)
  local ok, mult = G.UsableType(link)
  if not ok then return false, 0 end
  if G.Blocked(link) then return false, 0 end
  return true, mult
end

function G.UsableType(link)
  local _, _, _, equipLoc, _, classID, subclassID = ItemInstant(link)
  local class, level = ns.player.class, ns.player.level or 1
  if not equipLoc or equipLoc == "" or not SLOTS[equipLoc] then return false, 0 end
  if classID == 2 then
    if not (WEAPONS[class] or {})[subclassID] then return false, 0 end
    if equipLoc == "INVTYPE_2HWEAPON" and (class == "ROGUE") then return false, 0 end
    if equipLoc == "INVTYPE_WEAPONOFFHAND" and not DualWields() then return false, 0 end
  elseif classID == 4 then
    if subclassID == 6 then return CAN_SHIELD[class] or false, 1 end
    if subclassID >= 7 and subclassID <= 9 then return RELIC[class] == subclassID, 1 end
    if equipLoc == "INVTYPE_CLOAK" or subclassID == 0 then return true, 1 end
    local best = (ARMOR_BEST[class] or function() return 1 end)(level)
    if subclassID > best then
      -- e.g. plate before level 40: not wearable yet.
      local maxType = (ARMOR_BEST[class] or function() return 1 end)(60)
      return false, subclassID <= maxType and 0 or 0
    end
    return true, subclassID == best and 1 or 0.85
  end
  return true, 1
end

local CASTERS = { PRIEST = true, MAGE = true, WARLOCK = true }

local function DefenseCapped()
  if not UnitDefense then return false end
  local base, mod = UnitDefense("player")
  return (base or 0) + (mod or 0) >= 440
end

function G.Score(link)
  if not link then return nil end
  local stats = GetStats(link)
  if not stats then return nil end
  local w = G.Weights()
  local equipLoc = select(4, ItemInstant(link))
  local class = ns.player.class
  local score = 0
  for key, value in pairs(stats) do
    local k = STATMAP[(key:gsub("_SHORT$", ""))]
    local weight = k and w[k]
    -- Generic spell power also heals: healers without an SP weight use their healing weight.
    if k == "SP" and not weight and w.HEAL then weight = w.HEAL end
    if k == "DPS" and weight then
      if CASTERS[class] and equipLoc ~= "INVTYPE_RANGEDRIGHT" then weight = 0          -- only wands count for casters
      elseif class == "HUNTER" and equipLoc ~= "INVTYPE_RANGED" and equipLoc ~= "INVTYPE_RANGEDRIGHT" then
        weight = weight * 0.3                                                          -- hunters: melee weapon matters less
      end
    end
    -- Defense is worth far less once the 440 cap is reached.
    if k == "DEF" and weight and DefenseCapped() then weight = weight * 0.1 end
    if weight then score = score + weight * value end
  end
  return score
end

local function EquippedScore(slot)
  local link = GetInventoryItemLink("player", slot)
  return link and (G.Score(link) or 0) or 0, link
end

-- Returns percent improvement over what's equipped (nil if not comparable), and the slot it would go in.
function G.Upgrade(link)
  local usable, mult = G.Usable(link)
  if not usable then return nil end
  local reqLevel = select(5, ns.ItemInfo(link))
  if reqLevel and reqLevel > (ns.player.level or 1) + 0 and reqLevel > 0 then
    -- Not usable yet; still compare so the player knows what's coming.
  end
  local score = G.Score(link)
  if not score then return nil end
  score = score * mult
  local equipLoc = select(4, ItemInstant(link))
  local slots = SLOTS[equipLoc]
  local old, slot
  if equipLoc == "INVTYPE_2HWEAPON" then
    old = EquippedScore(16) + EquippedScore(17); slot = 16
  elseif #slots == 2 then
    local a, b = EquippedScore(slots[1]), EquippedScore(slots[2])
    if a <= b then old, slot = a, slots[1] else old, slot = b, slots[2] end
  else
    old = EquippedScore(slots[1]); slot = slots[1]
  end
  if old <= 0 then return score > 0 and 100 or nil, slot end
  return (score - old) / old * 100, slot
end

---------------------------------------------------------------------------
-- Tooltip annotation
---------------------------------------------------------------------------
local function OnItemTooltip(tooltip)
  if scanning or (scanTip and tooltip == scanTip) then return end
  if not ns.db or not ns.db.gearAdvisor or not tooltip.GetItem then return end
  local _, link = tooltip:GetItem()
  if not link then return end
  local pct = G.Upgrade(link)
  if not pct then return end
  local _, spec = G.Weights()
  if ns.rewardPick and ns.rewardPick == link then
    tooltip:AddLine("|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t Coffey's Guide: recommended quest reward", 0.3, 0.9, 0.3)
  end
  if pct >= 1 then
    tooltip:AddLine(("Coffey's Guide: " .. ns.C("good") .. "+%d%% upgrade|r for %s"):format(pct, spec), 1, 0.82, 0)
  elseif pct <= -1 then
    tooltip:AddLine(("Coffey's Guide: %d%% vs equipped (%s)"):format(pct, spec), 0.6, 0.6, 0.6)
  end
  tooltip:Show()
end

local function InstallTooltip()
  local done = false
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    done = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item,
      ns.PerfWrap("tooltip: item", function(tt) pcall(OnItemTooltip, tt) end))
  end
  if not done then
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
      if tt and tt.HookScript then pcall(tt.HookScript, tt, "OnTooltipSetItem", function(t) pcall(OnItemTooltip, t) end) end
    end
  end
end

---------------------------------------------------------------------------
-- Bag upgrade popup
---------------------------------------------------------------------------
local popup
local announced = {}

local function PlacePopup()
  popup:ClearAllPoints()
  local p = ns.db.upgradePos
  if p then popup:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  else popup:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 220) end
end

local function ContainerLink(bag, slot)
  if C_Container and C_Container.GetContainerItemLink then return C_Container.GetContainerItemLink(bag, slot) end
  return GetContainerItemLink and GetContainerItemLink(bag, slot)
end
local function NumSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- The item a link is for: ID, enchant, gems, suffix and unique ID. The rest of a link is about you
-- (level, spec) and changes while the item sits in the bag.
local function ItemKey(link)
  local s = type(link) == "string" and link:match("item:([%-%d:]+)")
  if not s then return link end
  local out = {}
  for f in (s .. ":"):gmatch("([^:]*):") do
    out[#out + 1] = f
    if #out == 8 then break end
  end
  return table.concat(out, ":")
end

-- Where an item is in your bags now: where it was last seen, else anywhere. Nil when it's gone.
function G.FindInBags(link, bag, slot)
  if not link then return nil end
  local key = ItemKey(link)
  if bag and ItemKey(ContainerLink(bag, slot)) == key then return bag, slot end
  for b = 0, 4 do
    for s = 1, NumSlots(b) do
      local l = ContainerLink(b, s)
      if l and ItemKey(l) == key then return b, s end
    end
  end
end

-- Using a bag item sells, banks, mails or trades it while one of these windows is open.
local function BusyWindow()
  for _, n in ipairs({ "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "AuctionFrame", "GuildBankFrame" }) do
    local f = _G[n]
    if type(f) == "table" and f.IsShown and f:IsShown() then return true end
  end
  return false
end

-- Equip what the popup shows, wherever it is now. It may have moved, or you may have put it on
-- yourself: then your old item sits in its slot, and using that slot would put the old one back on.
function G.EquipPopup()
  if not (popup and popup.link) then return end
  if InCombatLockdown() then ns.Print("Can't equip in combat."); return end
  if BusyWindow() then ns.Print("Close the vendor, bank, mail, trade or auction window first."); return end
  local bag, slot = G.FindInBags(popup.link, popup.bag, popup.slot)
  popup:Hide()
  if not bag then return end
  if C_Container and C_Container.UseContainerItem then C_Container.UseContainerItem(bag, slot) else ns.UseBagItem(bag, slot) end
end

-- The popup goes when its item leaves your bags or is no longer an upgrade over what you wear.
function G.CheckPopup()
  if not (popup and popup.link and popup:IsShown()) then return end
  local bag, slot = G.FindInBags(popup.link, popup.bag, popup.slot)
  local pct = bag and G.Upgrade(popup.link)
  if not (pct and pct >= 3) then popup:Hide(); return end
  popup.bag, popup.slot = bag, slot
end

local function CreatePopup()
  local UI = ns.UI
  popup = UI.Panel("CoffeyGuideUpgrade", UIParent, 300, 64)
  UI.Frame(popup, { u = 0.2 })
  PlacePopup()
  popup:SetFrameStrata("DIALOG")
  popup:Hide()
  -- Drag (when not locked) to move it out of the way; the spot is saved account-wide.
  popup:EnableMouse(true)
  popup:SetMovable(true); popup:SetClampedToScreen(true); popup:RegisterForDrag("LeftButton")
  popup:SetScript("OnDragStart", function(self)
    if ns.db.lock then ns.LockedHint(); return end
    self:StartMoving()
  end)
  popup:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    if p then ns.db.upgradePos = { p, rp, x, y } end
  end)
  UI.Tooltip(popup, "Bag upgrade", "Drag to move it.")
  popup.icon = UI.Icon(popup, 36); popup.icon:SetPoint("LEFT", 12, 0)
  popup.title = UI.Text(popup, "GameFontNormal"); popup.title:SetPoint("TOPLEFT", popup.icon, "TOPRIGHT", 8, 0)
  popup.title:SetWidth(240)
  popup.sub = UI.Text(popup, "GameFontHighlightSmall"); popup.sub:SetPoint("TOPLEFT", popup.title, "BOTTOMLEFT", 0, -2)
  UI.FadeIn(popup, 10)
  popup.equip = UI.Button(popup, "Equip", 60, function() G.EquipPopup() end, "primary")
  popup.equip:SetPoint("BOTTOMRIGHT", -70, 6)
  popup.ignore = UI.Button(popup, "Ignore", 60, function() popup:Hide() end)
  popup.ignore:SetPoint("LEFT", popup.equip, "RIGHT", 4, 0)
  local hover = CreateFrame("Frame", nil, popup)
  hover:SetAllPoints(popup.icon)
  hover:EnableMouse(true)
  hover:SetScript("OnEnter", function(self)
    if popup.link then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetHyperlink(popup.link); GameTooltip:Show() end
  end)
  hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function G.ScanBags()
  if not ns.db.gearAdvisor or InCombatLockdown() then return end
  local best, bestPct, bestBag, bestSlot
  for bag = 0, 4 do
    for slot = 1, NumSlots(bag) do
      local link = ContainerLink(bag, slot)
      if link and not announced[link] then
        local reqLevel = select(5, ns.ItemInfo(link))
        if not reqLevel or reqLevel <= (ns.player.level or 1) then
          local pct = G.Upgrade(link)
          if pct and pct >= 3 and (not bestPct or pct > bestPct) then best, bestPct, bestBag, bestSlot = link, pct, bag, slot end
        end
      end
    end
  end
  if best then
    announced[best] = true
    if not popup then CreatePopup() end
    popup.link, popup.bag, popup.slot = best, bestBag, bestSlot
    popup.icon:SetTexture(select(10, ns.ItemInfo(best)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    popup.title:SetText("Upgrade: " .. best)
    local _, spec = G.Weights()
    popup.sub:SetText((ns.C("good") .. "+%d%%|r for %s"):format(bestPct, spec))
    popup:Show()
  end
end

---------------------------------------------------------------------------
-- Upgrade arrows on bag items (Blizzard's bags, and Bagnon's own upgrade icon)
---------------------------------------------------------------------------
local arrowFor = {}  -- link -> true/false, until gear, level or usable items change

function G.BagIsUpgrade(link)
  if not (link and ns.db and ns.db.gearAdvisor and ns.db.bagArrows ~= false) then return false end
  local v = arrowFor[link]
  if v == nil then
    local reqLevel = select(5, ns.ItemInfo(link))
    v = false
    if not reqLevel or reqLevel <= (ns.player.level or 1) then
      local pct = G.Upgrade(link)
      v = pct ~= nil and pct >= 3
    end
    arrowFor[link] = v
  end
  return v
end

local function Arrow(button)
  local a = rawget(button, "cgUpgrade")
  if a then return a end
  a = button:CreateTexture(nil, "OVERLAY")
  a:SetSize(16, 16)
  a:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  -- The modern client's own upgrade arrow, when it has that art; else a green arrow flipped up.
  local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("bags-greenarrow")
  if hasAtlas and a.SetAtlas then
    a:SetAtlas("bags-greenarrow")
  else
    a:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
    a:SetTexCoord(0, 1, 1, 0) -- that one points down: flip it
  end
  button.cgUpgrade = a
  return a
end

local function DecorateButton(button, bag, slot)
  if not (button and bag and slot) then return end
  local up = G.BagIsUpgrade(ContainerLink(bag, slot))
  if up then Arrow(button):Show() elseif rawget(button, "cgUpgrade") then button.cgUpgrade:Hide() end
end

local function ContainerButtons(frame)
  local out = {}
  local enum = rawget(frame, "EnumerateValidItems") or (getmetatable(frame) and frame.EnumerateValidItems)
  if type(rawget(frame, "Items")) ~= "table" and type(enum) == "function" then
    local ok = pcall(function() for _, b in frame:EnumerateValidItems() do out[#out + 1] = b end end)
    if ok and #out > 0 then return out end
  end
  if type(frame.Items) == "table" then for _, b in ipairs(frame.Items) do out[#out + 1] = b end
  else
    local name = frame.GetName and frame:GetName()
    for i = 1, tonumber(rawget(frame, "size")) or 36 do
      local b = name and _G[name .. "Item" .. i]
      if not b then break end
      out[#out + 1] = b
    end
  end
  return out
end

local function DecorateFrame(frame)
  if not (frame and frame.IsShown and frame:IsShown()) then return end
  local bag = frame.GetID and frame:GetID()
  for _, b in ipairs(ContainerButtons(frame)) do
    local bagID = (b.GetBagID and b:GetBagID()) or bag
    DecorateButton(b, bagID, b.GetID and b:GetID())
  end
end

function G.RefreshBagArrows()
  for i = 1, NUM_CONTAINER_FRAMES or 13 do DecorateFrame(_G["ContainerFrame" .. i]) end
  DecorateFrame(_G.ContainerFrameCombinedBags)
end

local function HookBags()
  if type(ContainerFrame_Update) == "function" then hooksecurefunc("ContainerFrame_Update", DecorateFrame) end
  local frames = { _G.ContainerFrameCombinedBags }
  for i = 1, NUM_CONTAINER_FRAMES or 13 do frames[#frames + 1] = _G["ContainerFrame" .. i] end
  for _, f in pairs(frames) do
    if f and type(f.UpdateItems) == "function" then hooksecurefunc(f, "UpdateItems", DecorateFrame) end
  end
  -- Bagnon (BagBrother): its item buttons have their own upgrade icon, shown for Pawn. Ours too.
  local Item = _G.BagBrother and _G.BagBrother.Item
  if Item and type(Item.UpdateUpgradeIcon) == "function" then
    hooksecurefunc(Item, "UpdateUpgradeIcon", function(self)
      local link = self.info and self.info.hyperlink
      -- Not another character's bags or a bank you're looking at from afar: those are judged
      -- against your gear, not theirs.
      local cached = self.IsCached and self:IsCached()
      if self.UpgradeIcon and not cached and G.BagIsUpgrade(link) then self.UpgradeIcon:Show() end
    end)
  end
end

local function ForgetArrows() wipe(arrowFor); G.RefreshBagArrows() end
ns.On("Login", function() pcall(HookBags) end)
ns.On("SettingsChanged", ForgetArrows)
-- Another spec, other upgrades: judge the bags again.
ns.On("SpecChanged", function()
  if not ns.db then return end
  wipe(announced)
  ForgetArrows()
  if popup then popup:Hide() end
  C_Timer.After(1, G.ScanBags)
end)

ns.On("ResetPosition", function()
  ns.db.upgradePos = nil
  if popup then PlacePopup() end
end)

---------------------------------------------------------------------------
-- Quest reward recommendation
---------------------------------------------------------------------------
function G.RecommendReward()
  if not ns.db.rewardHints then return end
  local n = GetNumQuestChoices and GetNumQuestChoices() or 0
  if n < 2 then ns.rewardPick = nil; return end
  local bestUp, bestUpPct, bestSell, bestSellVal
  for i = 1, n do
    local link = GetQuestItemLink("choice", i)
    if link then
      local pct = G.Upgrade(link)
      if pct and pct > 0 and (not bestUpPct or pct > bestUpPct) then bestUp, bestUpPct = i, pct end
      local sell = select(11, ns.ItemInfo(link)) or 0
      if not bestSellVal or sell > bestSellVal then bestSell, bestSellVal = i, sell end
    end
  end
  local pick, why
  if bestUp then
    pick = bestUp; why = ("+%d%% upgrade"):format(bestUpPct)
  elseif bestSell then
    pick = bestSell; why = "no upgrades - highest vendor value" ..
      (GetCoinTextureString and bestSellVal > 0 and (" (" .. GetCoinTextureString(bestSellVal) .. ")") or "")
  end
  if pick then
    ns.rewardPick = GetQuestItemLink("choice", pick)
    ns.Print(("Quest reward: take %s - %s"):format(ns.rewardPick or "?", why))
    ns.Fire("RewardPick", pick, ns.rewardPick, why)
  end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("QUEST_COMPLETE")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
for _, e in ipairs({ "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB", "UPDATE_FACTION" }) do pcall(ev.RegisterEvent, ev, e) end
local skillLines
local pending = false
ns.PerfFrame("Gear", ev)
ev:SetScript("OnEvent", function(_, event)
  if not ns.db then return end
  if event == "QUEST_COMPLETE" then
    C_Timer.After(0.2, G.RecommendReward)
    return
  end
  -- Weapon skill rises every few hits (SKILL_LINES_CHANGED each time): only a new skill line (a
  -- trained weapon, a profession) changes what you can use, so only that clears the answers and
  -- looks at the bags again. So does a new spell (Dual Wield); a reputation gain can unblock items.
  if event == "SKILL_LINES_CHANGED" then
    local n = GetNumSkillLines and GetNumSkillLines() or 0
    if n == skillLines then return end
    local first = skillLines == nil
    skillLines = n
    if first then return end
    G.ForgetBlocked()
  elseif event == "LEARNED_SPELL_IN_TAB" then G.ForgetBlocked()
  elseif event == "UPDATE_FACTION" then G.ForgetBlocked(true); return end
  if event == "PLAYER_EQUIPMENT_CHANGED" then wipe(announced); wipe(arrowFor); G.RefreshBagArrows() end
  if event == "PLAYER_EQUIPMENT_CHANGED" or event == "BAG_UPDATE_DELAYED" then G.CheckPopup() end
  if event == "SKILL_LINES_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then wipe(arrowFor) end
  if pending then return end
  pending = true
  C_Timer.After(1, function() pending = false; G.ScanBags() end)
end)

ns.On("Login", InstallTooltip)
ns.On("LevelUp", function() wipe(announced); wipe(arrowFor); G.ForgetBlocked(); C_Timer.After(2, G.ScanBags); C_Timer.After(2, G.RefreshBagArrows) end)
