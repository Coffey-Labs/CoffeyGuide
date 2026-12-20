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

---------------------------------------------------------------------------
-- Talk options: a flight master opens the map, a vendor or trainer its window, when that's the
-- only thing the NPC offers and there are no quests. "Make this inn your home" only when the
-- guide's current objective is to set your hearthstone (the game still asks to confirm).
---------------------------------------------------------------------------
local SERVICE = { taxi = true, vendor = true, trainer = true }
local ICONS = { [132057] = "taxi", [132060] = "vendor", [132058] = "trainer", [132052] = "binder" }

local function OptionKind(o)
  if type(o.type) == "string" then return o.type:lower() end
  if type(o.icon) == "number" then return ICONS[o.icon] end
  if type(o.icon) == "string" then
    local i = o.icon:lower()
    for _, k in ipairs({ "taxi", "vendor", "trainer", "binder" }) do if i:find(k, 1, true) then return k end end
  end
end

-- The guide's NOW row is "set your hearthstone here".
local function WantsHearth()
  local step = ns.route and ns.CurrentIndex and ns.route[ns.CurrentIndex()]
  if not (step and ns.NowRow) then return false end
  local plan, i = ns.NowRow(step)
  local row = plan and i and plan[i]
  if not (row and row.act == "hs" and not ((row.text or ""):lower():find("^hearth to"))) then return false end
  -- At that inn, not another one on the way.
  local dist = row.wp and ns.WaypointDirection and ns.WaypointDirection(row.wp)
  return dist ~= nil and dist <= 60
end

local function Select(o, index)
  if o.gossipOptionID and C_GossipInfo.SelectOption then C_GossipInfo.SelectOption(o.gossipOptionID)
  elseif C_GossipInfo.SelectOptionByIndex then C_GossipInfo.SelectOptionByIndex(o.orderIndex or index) end
end

-- Returns what it picked ("taxi", "binder", ...) or nil.
function ns.AutoGossip()
  if not (C_GossipInfo and C_GossipInfo.GetOptions) then return nil end
  local quests = (C_GossipInfo.GetNumAvailableQuests and C_GossipInfo.GetNumAvailableQuests() or 0)
    + (C_GossipInfo.GetNumActiveQuests and C_GossipInfo.GetNumActiveQuests() or 0)
  if quests > 0 then return nil end
  local opts = C_GossipInfo.GetOptions() or {}
  for i, o in ipairs(opts) do
    if OptionKind(o) == "binder" and WantsHearth() then Select(o, i); return "binder" end
  end
  -- The game picks some lone options itself (selectOptionWhenOnlyOption): leave those to it.
  if #opts == 1 and not opts[1].selectOptionWhenOnlyOption then
    local k = OptionKind(opts[1])
    if k and SERVICE[k] then Select(opts[1], 1); return k end
  end
  return nil
end

---------------------------------------------------------------------------
-- Fast loot: with auto loot on, take everything at once instead of slot by slot.
---------------------------------------------------------------------------
local lastLoot = 0
function ns.FastLoot()
  if not (GetNumLootItems and LootSlot) then return 0 end
  local auto = GetCVarBool and GetCVarBool("autoLootDefault")
  if IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") then auto = not auto end
  if not auto then return 0 end
  local now = GetTime and GetTime() or 0
  if now - lastLoot < 0.3 then return 0 end
  -- Bags full: one error per item otherwise. The loot window takes over.
  local free = ns.Services and ns.Services.FreeSlots()
  if free == 0 then return 0 end
  lastLoot = now
  local n = GetNumLootItems() or 0
  for i = n, 1, -1 do LootSlot(i) end
  return n
end

---------------------------------------------------------------------------
-- Interact key: the modern client's "Interact With Target" key talks to, loots or uses whatever
-- is in front of you (soft targeting). Clients that have it keep it in the SoftTargetInteract
-- setting; turning ours on sets it to always, and off puts back what it was.
---------------------------------------------------------------------------
local function GetCV(name)
  if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
  if GetCVar then return GetCVar(name) end
end
local function SetCV(name, v)
  if C_CVar and C_CVar.SetCVar then return C_CVar.SetCVar(name, v) end
  if SetCVar then return SetCVar(name, v) end
end

function ns.InteractSupported() return GetCV("SoftTargetInteract") ~= nil end

function ns.InteractKey() return GetBindingKey and GetBindingKey("INTERACTTARGET") or nil end

-- Only when our setting is switched: if you change the game's own option afterwards, that stays.
function ns.ApplyInteract()
  local db = ns.db
  if not (db and ns.InteractSupported()) then return end
  if db.softInteract and not db.softInteractApplied then
    db.softInteractPrev = GetCV("SoftTargetInteract")
    SetCV("SoftTargetInteract", "3")
    db.softInteractApplied = true
  elseif not db.softInteract and db.softInteractApplied then
    if db.softInteractPrev ~= nil then SetCV("SoftTargetInteract", db.softInteractPrev) end
    db.softInteractPrev, db.softInteractApplied = nil, nil
  end
end

function ns.InteractStatus()
  if not ns.InteractSupported() then return "This game client doesn't have the interact key." end
  local key = ns.InteractKey()
  return key and ("Your key: " .. key .. ".") or "Bind a key to Interact With Target (Key Bindings, Targeting) to use it."
end

ns.On("Login", function() ns.ApplyInteract() end)
ns.On("SettingsChanged", function() ns.ApplyInteract() end)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "QUEST_GREETING", "MERCHANT_SHOW", "LOOT_READY" }) do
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
      if avail[1] then C_GossipInfo.SelectAvailableQuest(avail[1].questID); return end
    end
    if db.autoGossip then ns.AutoGossip() end

  elseif event == "LOOT_READY" then
    if db.fastLoot then ns.FastLoot() end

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
