-- Coffey's Leveling Guide party sync: party members who use the guide tell each other which route
-- step they're on and which quests they have, over a hidden addon channel. The tracker shows
-- where each of them is, and which upcoming quests one of them already has (ask them to share
-- it). Party only (not raids), and only while the setting is on.
local ADDON, ns = ...

local PREFIX = "CoffeyGuide"
local VERSION = "1"
local SEND_GAP = 3      -- seconds between our own updates
local STALE = 300       -- forget a member we haven't heard from in this long

ns.party = {} -- name -> { step, level, done, total, quests = { [id] = true }, t }

local function Now() return GetTime and GetTime() or 0 end
local function Enabled() return ns.db and ns.db.partySync ~= false end

local function Channel()
  if IsInRaid and IsInRaid() then return nil end
  if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

local function Send(msg)
  local ch = Channel()
  if not ch then return end
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage(PREFIX, msg, ch)
  elseif SendAddonMessage then SendAddonMessage(PREFIX, msg, ch) end
end

local function ShortName(name) return Ambiguate and Ambiguate(name, "short") or (name or ""):match("^[^-]+") end
-- Key members by "Name" on your realm and "Name-Realm" otherwise, which UnitInParty understands.
local function UnitKey(name) return Ambiguate and Ambiguate(name, "none") or name end

-- "S|1|stepID|level|done|total|id,id,..." (quest IDs in the log, cut to fit 255 bytes).
local function Status()
  local step = ns.route[ns.CurrentIndex()]
  local done, total = ns.Progress()
  local head = table.concat({ "S", VERSION, step and step.id or "-", ns.player.level or 0, done, total }, "|") .. "|"
  local sorted = {}
  for id in pairs(ns.logIDs) do sorted[#sorted + 1] = id end
  table.sort(sorted)
  local ids, len = {}, #head
  for _, id in ipairs(sorted) do
    local s = tostring(id)
    if len + #s + 1 > 250 then break end
    ids[#ids + 1] = s; len = len + #s + 1
  end
  return head .. table.concat(ids, ",")
end

local last, lastSent, pending, pendingForce = nil, 0, false, false
local lastHello = -100

-- Send our status now if it changed (or force), with no throttle check.
local function Flush(force)
  if not (Enabled() and ns.char and Channel()) then return end
  local msg = Status()
  if msg == last and not force then return end
  last, lastSent = msg, Now()
  Send(msg)
end

-- Send our status, at most once per SEND_GAP: a change inside the gap goes out when it ends.
local function SendStatus(force)
  if not (Enabled() and ns.char and Channel()) then return end
  local wait = SEND_GAP - (Now() - lastSent)
  if wait > 0 then
    pendingForce = pendingForce or force
    if not pending then
      pending = true
      C_Timer.After(wait, function()
        local f = pendingForce
        pending, pendingForce = false, false
        Flush(f)
      end)
    end
    return
  end
  Flush(force)
end
ns.PartySendStatus = SendStatus

local function Receive(text, sender)
  local name = sender and UnitKey(sender)
  if not name or ShortName(name) == UnitName("player") and not name:find("-") then return end
  local kind, ver, rest = text:match("^(%a)|(%d+)|(.*)$")
  if not kind or ver ~= VERSION then return end
  if kind == "H" then SendStatus(true); return end
  if kind ~= "S" then return end
  local step, level, done, total, ids = rest:match("^([^|]*)|(%d+)|(%d+)|(%d+)|(.*)$")
  if not step then return end
  local quests = {}
  for id in ids:gmatch("%d+") do quests[tonumber(id)] = true end
  ns.party[name] = { step = step ~= "-" and step or nil, level = tonumber(level), done = tonumber(done),
                     total = tonumber(total), quests = quests, t = Now() }
  ns.Fire("Refresh")
end

local function InParty(name)
  if UnitInParty and UnitInParty(name) then return true end
  for i = 1, 4 do
    if UnitName and UnitName("party" .. i) == name then return true end
  end
  return false
end

local function Prune()
  local changed = false
  for name, m in pairs(ns.party) do
    if not InParty(name) or Now() - m.t > STALE then ns.party[name] = nil; changed = true end
  end
  if changed then ns.Fire("Refresh") end
end

-- Party members, sorted by name, with where they are relative to you:
-- { name, class, where = "same step" | "2 steps ahead" | "on Westfall" }
function ns.PartyStatus()
  if not Enabled() then return {} end
  local out = {}
  local cur = ns.CurrentIndex()
  local index = {}
  for i, st in ipairs(ns.route) do index[st.id] = i end
  for name, m in pairs(ns.party) do
    local where
    local i = m.step and index[m.step]
    if m.step and ns.route[cur] and m.step == ns.route[cur].id then where = "same step"
    elseif i then
      local d = i - cur
      where = ("%d step%s %s"):format(math.abs(d), math.abs(d) == 1 and "" or "s", d > 0 and "ahead" or "behind")
    elseif m.step then
      local title = ns.STEP_TITLES and ns.STEP_TITLES[m.step]
      if title then where = "on " .. title end
    end
    local class
    if UnitClass then class = select(2, UnitClass(name)) end
    out[#out + 1] = { name = ShortName(name), class = class, level = m.level, where = where or "on the route" }
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- Party members who have quest id in their log.
function ns.PartyHas(id)
  if not (id and Enabled()) then return nil end
  local names
  for name, m in pairs(ns.party) do
    if m.quests[id] then names = names or {}; names[#names + 1] = ShortName(name) end
  end
  if names then table.sort(names) end
  return names
end

-- Share a quest from your log with the party (the game asks them to accept it).
function ns.ShareQuest(id)
  if not (id and ns.logIDs[id]) then return false end
  if C_QuestLog and C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(id)
  elseif SelectQuestLogEntry and ns.QuestLogIndex then
    local i = ns.QuestLogIndex(id)
    if not i then return false end
    SelectQuestLogEntry(i)
  end
  local pushable = (C_QuestLog and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(id))
    or (GetQuestLogPushable and GetQuestLogPushable())
  if not pushable or not QuestLogPushQuest then return false end
  QuestLogPushQuest()
  return true
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("Party", ev)
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
  if e == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    elseif RegisterAddonMessagePrefix then RegisterAddonMessagePrefix(PREFIX) end
  elseif e == "CHAT_MSG_ADDON" then
    if a1 == PREFIX and Enabled() and (a3 == "PARTY" or a3 == "INSTANCE_CHAT") then Receive(a2 or "", a4) end
  else
    Prune()
    -- Say where we are and ask the others to do the same (roster updates come in bursts).
    if Enabled() and Channel() and Now() - lastHello > 10 then
      lastHello = Now()
      Send("H|" .. VERSION .. "|")
      SendStatus(true)
    end
  end
end)

-- Our own step or quest log changed: tell the party (throttled; only when something changed).
ns.On("Refresh", function() if ns.char then SendStatus(false) end end)

-- Heartbeat: resend now and then so others know we're still here, and drop members who went
-- quiet (left, logged off, or turned sync off).
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(60, ns.PerfWrap("ticker: party", function()
    Prune()
    if Enabled() and ns.char and Channel() then SendStatus(true) end
  end))
end
