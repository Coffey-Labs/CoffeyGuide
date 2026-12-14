-- Coffey's Leveling Guide quality-of-life automation. Everything here is OFF by default so it never
-- fights other addons (DialogueUI, Immersion, Leatrix Plus...). Hold Shift to bypass.
local ADDON, ns = ...

local function Bypass() return IsShiftKeyDown() end

local function NumSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function SellGreys()
  local total, count = 0, 0
  for bag = 0, 4 do
    for slot = 1, NumSlots(bag) do
      local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
      if info and info.quality == 0 and not info.hasNoValue and info.hyperlink then
        local price = select(11, ns.ItemInfo(info.hyperlink)) or 0
        if price > 0 then
          total = total + price * (info.stackCount or 1)
          count = count + 1
          C_Container.UseContainerItem(bag, slot)
        end
      end
    end
  end
  if count > 0 then
    ns.Print(("Sold %d grey item(s) for %s"):format(count, GetCoinTextureString and GetCoinTextureString(total) or total))
  end
end

local function Repair()
  if not CanMerchantRepair or not CanMerchantRepair() then return end
  local cost, canRepair = GetRepairAllCost()
  if canRepair and cost > 0 and GetMoney() >= cost then
    RepairAllItems()
    ns.Print("Repaired for " .. (GetCoinTextureString and GetCoinTextureString(cost) or cost))
  end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "QUEST_GREETING", "MERCHANT_SHOW" }) do
  pcall(ev.RegisterEvent, ev, e)
end

ns.PerfFrame("QoL", ev)
ev:SetScript("OnEvent", function(_, event)
  local db = ns.db
  if not db or Bypass() then return end

  if event == "QUEST_DETAIL" and db.autoAccept then
    AcceptQuest()

  elseif event == "QUEST_PROGRESS" and db.autoTurnIn then
    if IsQuestCompletable() then CompleteQuest() end

  elseif event == "QUEST_COMPLETE" and db.autoTurnIn then
    -- Only auto-complete when there's no reward choice to make.
    if (GetNumQuestChoices() or 0) <= 1 then GetQuestReward(GetNumQuestChoices()) end

  elseif event == "GOSSIP_SHOW" and C_GossipInfo then
    if db.autoTurnIn and C_GossipInfo.GetActiveQuests then
      for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
        if q.isComplete then C_GossipInfo.SelectActiveQuest(q.questID); return end
      end
    end
    if db.autoAccept and C_GossipInfo.GetAvailableQuests then
      local avail = C_GossipInfo.GetAvailableQuests() or {}
      if avail[1] then C_GossipInfo.SelectAvailableQuest(avail[1].questID) end
    end

  elseif event == "QUEST_GREETING" then
    if db.autoTurnIn and GetNumActiveQuests then
      for i = 1, GetNumActiveQuests() do
        local _, isComplete = GetActiveTitle(i)
        if isComplete then SelectActiveQuest(i); return end
      end
    end
    if db.autoAccept and GetNumAvailableQuests and GetNumAvailableQuests() > 0 then SelectAvailableQuest(1) end

  elseif event == "MERCHANT_SHOW" then
    if db.sellGreys then SellGreys() end
    if db.autoRepair then Repair() end
  end
end)

---------------------------------------------------------------------------
-- /cguide perf [seconds]: time everything the addon runs for a while (default 60 s), then
-- print where the time and memory went. Also saved in CoffeyGuideDB.perfReport.
---------------------------------------------------------------------------
local perf = ns.perfState
local saved = {}

local function Wrap(label, f)
  if type(f) ~= "table" or not f.GetScript then return end
  local ev = f:GetScript("OnEvent")
  if ev then
    local w = function(self, e, ...) return ns.PerfCall(label .. ": " .. tostring(e), ev, self, e, ...) end
    saved[#saved + 1] = { f, "OnEvent", ev, w }
    f:SetScript("OnEvent", w)
  end
  local up = f:GetScript("OnUpdate")
  if up then
    local w = function(...) return ns.PerfCall(label .. ": OnUpdate", up, ...) end
    saved[#saved + 1] = { f, "OnUpdate", up, w }
    f:SetScript("OnUpdate", w)
  end
end

local function Unwrap()
  for _, s in ipairs(saved) do
    local f, script, orig, w = s[1], s[2], s[3], s[4]
    if f:GetScript(script) == w then f:SetScript(script, orig) end -- unless something set its own since
  end
  wipe(saved)
end

local function Memory()
  local up = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
  local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
  if not (up and get) then return nil end
  up()
  return get(ADDON)
end

local function Report(seconds)
  Unwrap()
  perf.on = false
  local list = {}
  for label, s in pairs(perf.stats) do list[#list + 1] = { label = label, s = s } end
  table.sort(list, function(a, b) return a.s.ms > b.s.ms end)
  local before = Memory()
  collectgarbage("collect")
  local after = Memory()
  local out = {}
  out[#out + 1] = ("Coffey's Guide perf over %d s (times include anything they call):"):format(seconds)
  for i = 1, math.min(18, #list) do
    local e = list[i]
    out[#out + 1] = ("%7.1f ms/min  %6d calls  max %6.1f ms  %8.0f KB  %s"):format(e.s.ms * 60 / seconds, e.s.n,
      e.s.max, e.s.kb, e.label)
  end
  if before and after then
    out[#out + 1] = ("memory: %.1f MB as counted, %.1f MB after a garbage collection"):format(before / 1024, after / 1024)
  end
  for _, line in ipairs(out) do ns.Print(line) end
  ns.db.perfReport = { when = date and date("%Y-%m-%d %H:%M:%S") or "", lines = out }
end

function ns.PerfStart(seconds)
  seconds = math.max(10, math.min(600, tonumber(seconds) or 60))
  if perf.on then ns.Print("Already measuring."); return end
  wipe(perf.stats)
  perf.on = true
  for _, e in ipairs(perf.frames) do Wrap(e[1], e[2]) end
  local P = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
  if P then Wrap("HereBeDragons pins", P.updateFrame) end
  local H = LibStub and LibStub("HereBeDragons-2.0", true)
  if H then Wrap("HereBeDragons", H.eventFrame) end
  ns.Print(("Measuring for %d s: play as usual (quest, fight, open the map). /cguide perf stop ends it early."):format(seconds))
  perf.seconds, perf.started = seconds, GetTime()
  C_Timer.After(seconds, function() if perf.on and perf.started and GetTime() - perf.started >= seconds - 0.5 then Report(seconds) end end)
end

function ns.PerfStop()
  if not perf.on then ns.Print("Not measuring. /cguide perf [seconds] starts it."); return end
  Report(math.max(1, math.floor(GetTime() - perf.started)))
end
