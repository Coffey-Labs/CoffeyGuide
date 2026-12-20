-- Coffey's Leveling Guide quest tools: group and elite tags, the usable item for a quest, quest log
-- room and cleanup, the hearthstone cooldown, leveling pace (XP per hour, time to level, quest
-- XP left in a zone) and dungeon quest prep.
local ADDON, ns = ...

ns.logInfo = ns.logInfo or {} -- questID -> { index, level, group } (Core's ScanQuestLog fills it)

local function Now() return GetTime and GetTime() or 0 end

---------------------------------------------------------------------------
-- Group and elite tags
---------------------------------------------------------------------------
-- The client knows a quest's tag (Elite, Dungeon, Raid) even before you pick it up, once its
-- data is cached; a quest in the log also has a suggested group size. A lookup that comes back
-- empty is retried after a while, since quest data arrives from the server on demand.
local TAG_ELITE, TAG_RAID, TAG_DUNGEON = 1, 62, 81
local tagCache, tagName, tagTried, requested = {}, {}, {}, {}

local function ClientTag(id)
  local c = tagCache[id]
  if c ~= nil then return c or nil end
  if tagTried[id] and Now() - tagTried[id] < 30 then return nil end
  local tag, name
  if C_QuestLog and C_QuestLog.GetQuestTagInfo then
    local ok, info = pcall(C_QuestLog.GetQuestTagInfo, id)
    if ok and type(info) == "table" then
      tag = info.tagID or (info.isElite and TAG_ELITE) or nil
      name = info.tagName
    end
    if ok and info ~= nil and not tag then tagCache[id] = false end
  elseif GetQuestTagInfo then
    local ok, t, n = pcall(GetQuestTagInfo, id)
    if ok then tag, name = t, n end
  end
  if tag then
    tagCache[id], tagName[id] = tag, name
  else
    tagTried[id] = Now()
    -- Quest data comes from the server on demand: ask for it (QUEST_DATA_LOAD_RESULT says when).
    if tagCache[id] == nil and not requested[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
      requested[id] = true -- once per session; the answer settles it
      pcall(C_QuestLog.RequestLoadQuestByID, id)
    end
  end
  return tag
end

local tagEv = CreateFrame("Frame")
pcall(tagEv.RegisterEvent, tagEv, "QUEST_DATA_LOAD_RESULT")
ns.PerfFrame("QuestTags", tagEv)
-- The quest's data is here: look once more. No tag now means an ordinary quest, for good (the
-- client says nothing for those, loaded or not, so asking again would loop: ask, load, refresh,
-- ask). Only a tag that turned up is worth a refresh.
tagEv:SetScript("OnEvent", function(_, _, id, ok)
  if not (id and tagCache[id] == nil and tagTried[id]) then return end
  if not ok then tagCache[id] = false; return end
  tagTried[id] = nil
  local tag = ClientTag(id)
  if tag then
    if ns.QueueRefresh then ns.QueueRefresh() end
  else
    tagCache[id] = false
  end
end)

-- "Elite", "Group 3", "Dungeon" or "Raid" (and the group size), or nil for an ordinary quest.
function ns.QuestTag(id)
  if not id or ns.db and ns.db.groupTags == false then return nil end
  local info = ns.logInfo[id]
  local size = info and info.group and info.group > 1 and info.group or nil
  local tag = ClientTag(id)
  if tag == TAG_RAID then return "Raid", size end
  if tag == TAG_DUNGEON then return "Dungeon", size end
  if size then return "Group " .. size, size end
  -- Tag 1 is "Elite" on classic clients and "Group" on newer ones: use the client's own name.
  if tag == TAG_ELITE then return (tagName[id] and tagName[id] ~= "" and tagName[id]) or "Elite", size end
end

-- The tag as colored text to put after a quest name, or "".
function ns.QuestTagText(id)
  local label = ns.QuestTag(id)
  return label and ("  " .. ns.C("warn") .. "[" .. label .. "]|r") or ""
end

-- Open-world group quests are worth skipping while you're solo (dungeon and raid quests are
-- done inside, with a group, so they never ask).
function ns.SoloSkippable(id)
  local label = ns.QuestTag(id)
  if not label or label == "Dungeon" or label == "Raid" then return false end
  return not (IsInGroup and IsInGroup())
end

---------------------------------------------------------------------------
-- Quest items
---------------------------------------------------------------------------
local function LogIndex(id)
  if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
    local i = C_QuestLog.GetLogIndexForQuestID(id)
    if i and i > 0 then return i end
  end
  if GetQuestLogIndexByID then
    local i = GetQuestLogIndexByID(id)
    if i and i > 0 then return i end
  end
  return ns.logInfo[id] and ns.logInfo[id].index
end
ns.QuestLogIndex = LogIndex

function ns.ItemCount(item)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(item) or 0 end
  return GetItemCount and GetItemCount(item) or 0
end

local function HasUse(item)
  local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
  return f ~= nil and f(item) ~= nil
end

-- The item to use for a quest in your log: the one the game marks as the quest's item, else one
-- the quest data lists (given by the quest giver, needed or collected) that you carry and that
-- has a use. nil when there is none.
function ns.QuestItem(id)
  if not id or not ns.logIDs[id] then return nil end
  if GetQuestLogSpecialItemInfo then
    local i = LogIndex(id)
    local ok, link = false, nil
    if i then ok, link = pcall(GetQuestLogSpecialItemInfo, i) end
    local item = ok and type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if item and ns.ItemCount(item) > 0 then return item end
  end
  for _, item in ipairs(ns.QUEST_ITEMS and ns.QUEST_ITEMS[id] or {}) do
    if ns.ItemCount(item) > 0 and HasUse(item) then return item end
  end
end

---------------------------------------------------------------------------
-- Quest log room and cleanup
---------------------------------------------------------------------------
function ns.LogMax()
  if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
    local ok, n = pcall(C_QuestLog.GetMaxNumQuestsCanAccept)
    if ok and type(n) == "number" and n > 0 then return n end
  end
  return MAX_QUESTLOG_QUESTS or MAX_QUESTS or 20
end

-- Quests in the log (every entry, also on clients that report no quest IDs).
function ns.LogCount() return ns.logCount or 0 end

-- Quests the guide still has a use for: anything in a route step you haven't finished (its
-- plan rows and its quest list), attunement chains, and quests named by tips.
local function KeepSet()
  local keep = {}
  local function add(q) if type(q) == "table" and q[2] then keep[q[2]] = true end end
  local cur = ns.CurrentIndex()
  for i, st in ipairs(ns.route) do
    local state = ns.StepState(st)
    if i >= cur or not state or state == "behind" then
      for _, q in ipairs(st.quests or {}) do add(q) end
      for _, s in ipairs(ns.PlanFor(st) or {}) do add(s.quest) end
    end
  end
  for _, a in ipairs(ns.AttunementsForPlayer and ns.AttunementsForPlayer() or {}) do
    for _, s in ipairs(a.steps or {}) do for _, q in ipairs(s.quests or {}) do add(q) end end
  end
  for _, t in ipairs(ns.tips) do for _, q in ipairs(t.quests or {}) do add(q) end end
  for id in pairs(ns.char.skipQuest or {}) do keep[id] = nil end
  return keep
end

-- The highest quest level that is grey for the player (classic rules).
local function GreyLevel(p)
  if GetQuestGreenRange then
    local ok, g = pcall(GetQuestGreenRange)
    if ok and type(g) == "number" then return p - g - 1 end
  end
  if p <= 5 then return 0 end
  if p <= 39 then return p - math.floor(p / 10) - 5 end
  return p - math.floor(p / 5) - 1
end

-- Quests in the log worth abandoning: ones the guide won't turn in, and grey ones you haven't
-- finished. Finished quests are never listed (hand them in instead).
-- Returns { { id, title, level, why }, ... } sorted grey first, then by level.
function ns.LogCleanup()
  local keep = KeepSet()
  local p = ns.player.level or 1
  local grey = GreyLevel(p)
  local out = {}
  for id, title in pairs(ns.logIDs) do
    if not ns.logComplete[id] then
      local info = ns.logInfo[id] or {}
      local isGrey = info.level and info.level > 0 and info.level <= grey
      local off = not keep[id]
      if isGrey or off then
        out[#out + 1] = { id = id, title = title, level = info.level,
          why = isGrey and (off and "grey, not on your route" or "grey: little XP left") or "not on your route" }
      end
    end
  end
  table.sort(out, function(a, b)
    local ga, gb = a.why:find("^grey") ~= nil, b.why:find("^grey") ~= nil
    if ga ~= gb then return ga end
    return (a.level or 0) < (b.level or 0)
  end)
  return out
end

function ns.AbandonQuest(id)
  if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
    C_QuestLog.SetSelectedQuest(id); C_QuestLog.SetAbandonQuest(); C_QuestLog.AbandonQuest()
    return true
  end
  local i = LogIndex(id)
  if i and SelectQuestLogEntry and SetAbandonQuest and AbandonQuest then
    SelectQuestLogEntry(i); SetAbandonQuest(); AbandonQuest()
    return true
  end
  return false
end

StaticPopupDialogs["COFFEYGUIDE_ABANDON"] = {
  text = "Abandon %s?",
  button1 = ABANDON_QUEST_ABBREV or "Abandon", button2 = CANCEL or "Cancel",
  OnAccept = function(_, data) if data then ns.AbandonQuest(data) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function ns.ConfirmAbandon(id, title)
  if StaticPopup_Show then
    local dlg = StaticPopup_Show("COFFEYGUIDE_ABANDON", title or ns.logIDs[id] or "this quest")
    if dlg then dlg.data = id end
  end
end

-- Will the next stretch of the plan pick up more quests than the log has room for? Walks the
-- next LOOKAHEAD open rows in order: accepts add a quest, turn-ins of quests you'll have by then
-- free one. Returns the log size, its limit and how far over it the stretch goes (nil if not).
local LOOKAHEAD = 12
function ns.LogPressure(step)
  if ns.db and ns.db.logWarn == false then return nil end
  local plan, first, _, missed, waiting = ns.PlanProgress(step)
  if not (plan and first) then return nil end
  local n, max = ns.LogCount(), ns.LogMax()
  local count, peak, seen, have = n, n, 0, {}
  for i = first, #plan do
    if seen >= LOOKAHEAD then break end
    local s = plan[i]
    if not ns.SubDone(step, s) and not (missed and missed[i]) and not (waiting and waiting[i]) then
      seen = seen + 1
      local id = s.quest and s.quest[2]
      if s.act == "accept" and id and not ns.IsQuestActive(s.quest) then
        count = count + 1; have[id] = true
      elseif s.act == "turnin" and id and (ns.logIDs[id] or have[id]) then
        count = count - 1; have[id] = nil
      end
      if count > peak then peak = count end
    end
  end
  if peak > max then return n, max, peak - max end
end

---------------------------------------------------------------------------
-- Hearthstone
---------------------------------------------------------------------------
local HEARTHSTONE_ITEM = 6948

-- Seconds until the hearthstone is ready (0 when ready), or nil without one.
function ns.HearthCooldown()
  if ns.ItemCount(HEARTHSTONE_ITEM) == 0 then return nil end
  local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not f then return nil end
  local start, dur = f(HEARTHSTONE_ITEM)
  if not start or start == 0 or not dur or dur <= 1.5 then return 0 end
  return math.max(0, start + dur - Now())
end

function ns.FormatDuration(sec)
  sec = math.floor((sec or 0) + 0.5)
  if sec < 60 then return sec .. " s" end
  local m = math.floor(sec / 60 + 0.5)
  if m < 60 then return m .. " min" end
  return ("%d h %d min"):format(math.floor(m / 60), m % 60)
end

function ns.FormatClock(sec)
  sec = math.max(0, math.floor((sec or 0) + 0.5))
  return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end

---------------------------------------------------------------------------
-- Leveling pace
---------------------------------------------------------------------------
-- XP per hour over the last half hour of play (or the session, if shorter), time to the next
-- level at that rate, and the quest XP still waiting in a route step.
local WINDOW, MIN_SPAN = 1800, 120
local pace = { samples = {}, gained = 0 }

local function XP() return UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0 end

local function PaceReset()
  local xp, max = XP()
  pace.samples = { { t = Now(), g = 0 } }
  pace.gained, pace.xp, pace.max = 0, xp, max
end

-- A level-up shows as XP going down or the level's XP total changing: then the gain is the rest
-- of the old level plus the new XP. (UnitLevel can lag behind the XP at a level-up.)
local function PaceUpdate()
  if not pace.xp then PaceReset(); return end
  local xp, max = XP()
  local delta
  if xp < pace.xp or (max ~= pace.max and pace.max > 0) then delta = (pace.max - pace.xp) + xp
  else delta = xp - pace.xp end
  pace.xp, pace.max = xp, max
  if delta and delta > 0 then
    pace.gained = pace.gained + delta
    local now = Now()
    table.insert(pace.samples, { t = now, g = pace.gained })
    while #pace.samples > 2 and pace.samples[2].t < now - WINDOW do table.remove(pace.samples, 1) end
  end
end

-- XP per hour, or nil until there's enough to go on.
function ns.XPPerHour()
  local s = pace.samples[1]
  if not s then return nil end
  local span = Now() - s.t
  local got = pace.gained - s.g
  if span < MIN_SPAN or got <= 0 then return nil end
  return got / span * 3600
end

-- Seconds to the next level at the current rate.
function ns.TimeToLevel()
  local rate = ns.XPPerHour()
  if not rate then return nil end
  local xp, max = XP()
  if max <= 0 then return nil end
  return (max - xp) / rate * 3600
end

-- Classic quest XP falls off once you're 6+ levels above the quest.
local function LevelFactor(qlvl, p)
  local d = p - qlvl
  if d <= 5 then return 1 elseif d == 6 then return 0.8 elseif d == 7 then return 0.6
  elseif d == 8 then return 0.4 elseif d == 9 then return 0.2 end
  return 0.1
end

-- What one quest gives you at your level, from the guide's quest data (nil when it's not known).
function ns.QuestXPFor(id)
  local x = id and ns.QUEST_XP and ns.QUEST_XP[id]
  if not x then return nil end
  return math.floor(x[2] * LevelFactor(x[1], ns.player.level or 1))
end

-- The XP waiting in quests you can hand in now: total, how many, how many of them have no XP data.
function ns.ReadyXP()
  local total, n, unknown = 0, 0, 0
  for id in pairs(ns.logIDs or {}) do
    if ns.QuestReady(id) then
      local x = ns.QuestXPFor(id)
      if x then total, n = total + x, n + 1 else unknown = unknown + 1 end
    end
  end
  return total, n, unknown
end

-- Quest XP still to be had in a route step (its plan's open turn-ins, or its quest list), and
-- how many quests that is.
function ns.StepXPLeft(step)
  if not (step and ns.QUEST_XP) then return 0, 0 end
  local p = ns.player.level or 1
  local total, n, seen = 0, 0, {}
  local function add(id)
    local x = id and not seen[id] and ns.QUEST_XP[id]
    if not x then return end
    seen[id] = true
    total = total + x[2] * LevelFactor(x[1], p); n = n + 1
  end
  local plan, _, _, missed = ns.PlanProgress(step)
  if plan and #plan > 0 then
    for i, s in ipairs(plan) do
      if s.act == "turnin" and s.quest and not ns.SubDone(step, s) and not (missed and missed[i]) then add(s.quest[2]) end
    end
  else
    for _, q in ipairs(step.quests or {}) do
      if type(q) == "table" and not ns.IsQuestDone(q) then add(q[2]) end
    end
  end
  return math.floor(total), n
end

local function Thousands(n)
  n = math.floor(n + 0.5)
  if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
  local s = tostring(n)
  while true do
    local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    s = r
    if k == 0 then return s end
  end
end
ns.Thousands = Thousands

-- One line for the tracker: "≈0.6 levels of quests left · 4,210 XP/h · level 12 in ~24 min".
function ns.PaceText(step)
  if ns.db and ns.db.showPace == false then return nil end
  local parts = {}
  local left, n = ns.StepXPLeft(step)
  local _, max = XP()
  if left > 0 and max > 0 then
    local lv = left / max
    parts[#parts + 1] = lv >= 0.1 and (("~%.1f levels of quests left"):format(lv):gsub("^~1%.0 levels", "~1 level"))
      or ("%d quest%s left (%s XP)"):format(n, n == 1 and "" or "s", Thousands(left))
  end
  local rate = ns.XPPerHour()
  if rate then
    parts[#parts + 1] = Thousands(rate) .. " XP/h"
    local eta = ns.TimeToLevel()
    if eta and eta < 36000 then
      parts[#parts + 1] = ("level %d in ~%s"):format((ns.player.level or 1) + 1, ns.FormatDuration(eta))
    end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, "  |cff808080·|r  ")
end

local paceEv = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_XP_UPDATE" }) do pcall(paceEv.RegisterEvent, paceEv, e) end
ns.PerfFrame("Pace", paceEv)
paceEv:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then PaceReset()
  else
    PaceUpdate()
    if ns.QueueRefresh and ns.db and ns.db.showPace ~= false then ns.QueueRefresh() end
  end
end)

---------------------------------------------------------------------------
-- Dungeon quest prep
---------------------------------------------------------------------------
-- A dungeon step's quests by state: done, in your log, still to pick up.
function ns.DungeonQuests(st)
  local done, have, missing = {}, {}, {}
  for _, q in ipairs(st.quests or {}) do
    if ns.IsQuestDone(q) then done[#done + 1] = q
    elseif ns.IsQuestActive(q) then have[#have + 1] = q
    else missing[#missing + 1] = q end
  end
  return done, have, missing
end

-- The dungeon on your route that fits your level now and still has quests to pick up. Dungeons
-- you've done, skipped, or hidden from the tracker don't count.
function ns.DungeonPrep()
  if ns.db and ns.db.dungeonPrep == false then return nil end
  local level = ns.player.level or 1
  local hide = ns.char.prepHide or {}
  for _, st in ipairs(ns.route) do
    if st.kind == "dungeon" and not hide[st.id] and not ns.StepState(st)
       and (st.min or 1) <= level + 1 and level <= (st.max or 60) - 1 then
      local done, have, missing = ns.DungeonQuests(st)
      if #missing > 0 and not (st.any and #done > 0) then return st, done, have, missing end
    end
  end
end

-- Where to pick up a quest: Questie's quest giver location when it's installed.
function ns.QuestStartWaypoint(q)
  local id = type(q) == "table" and q[2]
  return id and ns.QuestieWaypoint and ns.QuestieWaypoint(id, "start") or nil
end
