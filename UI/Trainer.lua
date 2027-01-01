-- Coffey's Leveling Guide trainer helper: a small panel beside the class trainer with one button
-- for what's worth buying now, and what it costs. Worth buying: spells you don't have yet, and new
-- ranks of spells you use (on your action bars, or in a macro). Ranks of spells you never press
-- are left for later, so leveling gold goes further; "Train all" is there too. Purchases go one
-- at a time, each after the trainer has answered the last.
local ADDON, ns = ...
local UI = ns.UI

local T = {}
ns.Trainer = T

local panel
local queue          -- { { name, rank }, ... } still to buy
local waitingSince   -- GetTime() of the last purchase, until the trainer answers

local function RankOf(sub)
  return tonumber(type(sub) == "string" and sub:match("(%d+)") or "") or 0
end

local function Money(c)
  c = c or 0
  if GetCoinTextureString then return GetCoinTextureString(c) end
  local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  return (g > 0 and (g .. "g ") or "") .. ((g > 0 or s > 0) and (s .. "s ") or "") .. cp .. "c"
end
T.Money = Money

-- What this trainer has that you can learn now: { index, name, rank, cost }.
function T.Available()
  local out = {}
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return out end
  for i = 1, GetNumTrainerServices() or 0 do
    local name, sub, kind = GetTrainerServiceInfo(i)
    if name and kind == "available" then
      local cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
      out[#out + 1] = { index = i, name = name, rank = RankOf(sub), sub = sub, cost = cost or 0 }
    end
  end
  return out
end

-- Split into worth buying now and left for later.
function T.Sort(list)
  local R = ns.SpellRanks
  local known = R and R.Known and R.Known() or {}
  local on = R and R.OnBars and R.OnBars() or {}
  local rec, later = {}, {}
  for _, s in ipairs(list) do
    local have = known[s.name]
    if not have then s.why = "new"; rec[#rec + 1] = s
    elseif on[s.name] then s.why = "rank"; rec[#rec + 1] = s
    else s.why = "unused"; later[#later + 1] = s end
  end
  -- Short on gold: new spells first, then the ranks of what you use, cheapest first in each.
  table.sort(rec, function(a, b)
    if a.why ~= b.why then return a.why == "new" end
    if a.cost ~= b.cost then return a.cost < b.cost end
    return a.index < b.index
  end)
  return rec, later
end

local function Total(list)
  local t = 0
  for _, s in ipairs(list) do t = t + s.cost end
  return t
end

-- Of a list in buying order, the ones your gold covers.
function T.Affordable(list, money)
  local out, left = {}, money or (GetMoney and GetMoney() or 0)
  for _, s in ipairs(list) do
    if s.cost <= left then out[#out + 1] = s; left = left - s.cost end
  end
  return out
end

-- The trainer's title under its name ("Mage Trainer", "Weapon Master"), from its tooltip.
local function NpcSubtitle()
  if C_TooltipInfo and C_TooltipInfo.GetUnit then
    local ok, d = pcall(C_TooltipInfo.GetUnit, "npc")
    local l = ok and type(d) == "table" and d.lines and d.lines[2]
    if l and type(l.leftText) == "string" then return l.leftText end
  end
end

-- A class trainer: not professions, and not a weapon master, riding or pet trainer, which use
-- the same window. When the client can't say, the panel shows.
function T.IsClassTrainer()
  if IsTradeskillTrainer and IsTradeskillTrainer() then return false end
  local sub = NpcSubtitle()
  -- No title line (the second line is "Level 30 ..."): can't tell, so show.
  if not sub or sub:find("%d") then return true end
  sub = sub:lower()
  local loc, token
  if UnitClass then loc, token = UnitClass("player") end
  for _, c in ipairs({ type(loc) == "string" and loc:lower() or nil, type(token) == "string" and token:lower() or nil }) do
    if c and sub:find(c, 1, true) then return true end
  end
  return false
end
local IsClassTrainer = T.IsClassTrainer

---------------------------------------------------------------------------
-- Buying, one at a time
---------------------------------------------------------------------------
local function BuyNext()
  if not queue then return end
  if InCombatLockdown and InCombatLockdown() then queue = nil; return end
  while queue[1] do
    local want = table.remove(queue, 1)
    for _, s in ipairs(T.Available()) do
      if s.name == want[1] and s.rank == want[2] then
        if GetMoney and GetMoney() < s.cost then queue = nil; ns.Print("Out of gold for the rest."); T.Update(); return end
        waitingSince = GetTime and GetTime() or 0
        BuyTrainerService(s.index)
        if C_Timer and C_Timer.After then
          -- If the trainer never answers, carry on anyway.
          local at = waitingSince
          C_Timer.After(1.5, function() if waitingSince == at then waitingSince = nil; BuyNext() end end)
        end
        return
      end
    end
  end
  queue, waitingSince = nil, nil
  T.Update()
end

function T.Buy(list)
  if not BuyTrainerService or not list or #list == 0 then return end
  queue = {}
  for _, s in ipairs(list) do queue[#queue + 1] = { s.name, s.rank } end
  ns.Print(("Training %d: %s"):format(#list, Money(Total(list))))
  T.Update() -- the buttons wait until it's done
  BuyNext()
end

function T.Busy() return queue ~= nil end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local function Names(list, max)
  local out = {}
  for i, s in ipairs(list) do
    if i > (max or 30) then out[#out + 1] = ("... and %d more"):format(#list - i + 1); break end
    out[#out + 1] = s.name .. (s.rank > 0 and (" " .. s.rank) or "") .. "  " .. Money(s.cost)
  end
  return out
end

local Place
local function CreatePanel()
  panel = UI.Panel("CoffeyGuideTrainer", UIParent, 230, 132)
  UI.Frame(panel, { u = 0.2, onChange = function() Place() end })
  panel:SetFrameStrata("HIGH")
  panel.title = UI.Text(panel, "GameFontNormal")
  panel.title:SetPoint("TOPLEFT", 10, -9)
  panel.title:SetText("Coffey's Guide")
  panel.line = UI.Text(panel, "GameFontHighlightSmall")
  panel.line:SetPoint("TOPLEFT", 10, -28)
  panel.line:SetWidth(210)
  panel.rec = UI.Button(panel, "Train recommended", 210, function()
    local rec = T.Sort(T.Available())
    T.Buy(T.Affordable(rec))
  end, "primary")
  panel.rec:SetPoint("TOPLEFT", 10, -62)
  UI.Tooltip(panel.rec, "Recommended", function()
    local rec = T.Sort(T.Available())
    local lines = { "Spells you don't have yet, and new ranks of spells on your bars or in a macro." }
    for _, l in ipairs(Names(rec)) do lines[#lines + 1] = l end
    return lines
  end)
  panel.later = UI.Text(panel, "GameFontDisableSmall")
  panel.later:SetPoint("TOPLEFT", 10, -90)
  panel.later:SetWidth(210)
  panel.all = UI.Button(panel, "Train all", 210, function()
    local rec, later = T.Sort(T.Available())
    for _, s in ipairs(later) do rec[#rec + 1] = s end
    T.Buy(T.Affordable(rec))
  end)
  panel.all:SetPoint("BOTTOMLEFT", 10, 8)
  UI.Tooltip(panel.all, "Left for later", function()
    local _, later = T.Sort(T.Available())
    local lines = { "Ranks of spells you don't have on a bar. Buy them when you start using the spell." }
    for _, l in ipairs(Names(later)) do lines[#lines + 1] = l end
    return lines
  end)
  panel:Hide()
end

Place = function()
  panel:ClearAllPoints()
  local f = ClassTrainerFrame
  if f and f.IsShown and f:IsShown() then panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 4 + UI.FrameReach(panel), -10)
  else panel:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80) end
end

function T.Update()
  if not panel then return end
  if not (ns.db and ns.db.trainerHelper ~= false) or not IsClassTrainer() then panel:Hide(); return end
  local rec, later = T.Sort(T.Available())
  if #rec == 0 and #later == 0 then panel:Hide(); return end
  local money = GetMoney and GetMoney() or 0
  local can = T.Affordable(rec, money)
  local total = Total(rec)
  if #rec == 0 then
    panel.line:SetText("Nothing you need right now.")
  elseif #can < #rec then
    panel.line:SetText(("Recommended: %d for %s\n%sYou can afford %d of them.|r"):format(#rec, Money(total), ns.C("warn"), #can))
  else
    panel.line:SetText(("Recommended: %d for %s"):format(#rec, Money(total)))
  end
  panel.rec:SetEnabled(#can > 0 and not T.Busy())
  panel.later:SetText(#later > 0 and (("Left for later: %d rank%s of spells not on your bars (%s)"):format(
    #later, #later == 1 and "" or "s", Money(Total(later)))) or "")
  panel.all:SetShown(#later > 0)
  panel.all:SetText(("Train all (%s)"):format(Money(total + Total(later))))
  panel.all:SetEnabled(not T.Busy())
  panel:SetHeight(#later > 0 and 132 or 96)
  Place()
  panel:Show()
end

function T.Panel() return panel end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED", "PLAYER_MONEY" }) do pcall(ev.RegisterEvent, ev, e) end
ns.PerfFrame("Trainer", ev)
ev:SetScript("OnEvent", function(_, event)
  if not ns.db then return end
  if event == "TRAINER_CLOSED" then
    queue, waitingSince = nil, nil
    if panel then panel:Hide() end
    return
  end
  if event == "TRAINER_SHOW" and not panel then CreatePanel() end
  if not panel or (event ~= "TRAINER_SHOW" and not panel:IsShown() and not queue) then return end
  if event == "TRAINER_UPDATE" and waitingSince then
    waitingSince = nil
    if C_Timer and C_Timer.After then C_Timer.After(0.1, BuyNext) else BuyNext() end
  end
  T.Update()
end)

ns.On("SettingsChanged", function() if panel and panel:IsShown() then T.Update() end end)
