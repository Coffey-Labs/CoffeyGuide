-- Coffey's Leveling Guide quest list: the quests in your log under the tracker, grouped by zone
-- like the game's own list, with live objective counts. A quest that's ready says where it goes
-- and which way. Click a quest for the arrow (its turn-in when ready, else where its objectives
-- are), shift-click to link it, right-click for more. It docks under the tracker (and hides,
-- fades and scales with it) or floats where you drag it. While it shows, the game's own quest
-- watch list can be hidden so there's one list on screen.
local ADDON, ns = ...
local UI = ns.UI

local L = {}
ns.QuestList = L

local PAD, LINE_GAP = 10, 1
local MAX_H = 380          -- taller lists scroll with the mouse wheel
local frame, menu
local lines = {}           -- what's drawn: { kind, text, id, zone, ... }
local offset = 0           -- first line shown (scrolling)
local hasReady = false

---------------------------------------------------------------------------
-- What the list holds
---------------------------------------------------------------------------
local function DiffColor(level)
  local c = GetQuestDifficultyColor and GetQuestDifficultyColor(level or 1) or { r = 1, g = 1, b = 1 }
  return ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)
end

local function LogIndex(id) return ns.QuestLogIndex(id) end

-- Quests the stop you're on works on get a mark, so you can tell them from the rest.
local function CurrentQuests()
  local set = {}
  local step = ns.route[ns.CurrentIndex()]
  for _, s in ipairs(step and ns.PlanFor(step) or {}) do
    if s.quest and s.quest[2] then set[s.quest[2]] = true end
  end
  for _, q in ipairs(step and step.quests or {}) do if type(q) == "table" and q[2] then set[q[2]] = true end end
  return set
end

local SHORT = { north = "N", northwest = "NW", west = "W", southwest = "SW", south = "S", southeast = "SE", east = "E", northeast = "NE" }

function L.Lines()
  local out = {}
  hasReady = false
  local here = CurrentQuests()
  local collapsed = ns.char.qlCollapsed or {}
  for _, gr in ipairs(ns.QuestLogSnapshot()) do
    if #gr.quests > 0 then
      local zone = gr.name or "Quests"
      out[#out + 1] = { kind = "zone", zone = zone, text = (collapsed[zone] and "+ " or "- ") .. zone:upper() }
      if not collapsed[zone] then
        -- Ready first, then the rest in log order.
        local list = {}
        for _, q in ipairs(gr.quests) do list[#list + 1] = q end
        for i, q in ipairs(list) do q._ord = i; q._ready = q.id and ns.QuestReady(q.id) or q.complete end
        table.sort(list, function(a, b)
          if (a._ready and true or false) ~= (b._ready and true or false) then return a._ready and true or false end
          return a._ord < b._ord
        end)
        for _, q in ipairs(list) do
          local mark = q.id and here[q.id] and (UI.AccentHex() .. "\226\150\184|r ") or ""
          local tag = q.id and ns.QuestTagText and ns.QuestTagText(q.id) or ""
          out[#out + 1] = { kind = "quest", id = q.id, title = q.title,
            text = mark .. DiffColor(q.level) .. "[" .. (q.level or "?") .. "]|r " .. "|cffffffff" .. (q.title or "?") .. "|r" .. tag
              .. (q.failed and ("  " .. ns.C("bad") .. "failed|r") or "") }
          if q._ready then
            hasReady = true
            local t = q.id and ns.TurninFor(q.id)
            local dist, word, zoneName = ns.WaypointDirection(t and t.wp)
            local where = zoneName and ("in " .. zoneName) or (dist and (dist < 15 and "here" or ("%d yd %s"):format(dist, SHORT[word] or "")))
            out[#out + 1] = { kind = "ready", id = q.id,
              text = "   " .. ns.C("good") .. "Ready|r |cffbbbbbb" .. (t and t.npc and ("- " .. t.npc) or "- hand it in")
                .. (where and (" · " .. where) or "") .. "|r" }
          else
            for _, o in ipairs(q.objectives) do
              local t = o.text or ""
              out[#out + 1] = { kind = "obj", id = q.id,
                text = (o.done and ("   |cff6f9f6f" .. t .. "|r") or ("   |cffcfcfcf" .. t .. "|r")) }
            end
          end
        end
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
-- Where a quest is worked on: its turn-in when ready, else its next objective's place on the
-- route, else (Questie) its turn-in or pickup.
function L.Target(id)
  if not id then return nil end
  if ns.QuestReady(id) then
    local t = ns.TurninFor(id)
    if t and t.wp then return t.wp, t.npc end
  end
  local row = ns.ObjectiveFor(id)
  if row and row.wp then return row.wp, row.wp[4] end
  local t = ns.TurninFor(id)
  if t and t.wp then return t.wp, t.npc end
  local wp = ns.QuestieWaypoint and ns.QuestieWaypoint(id, "start")
  if wp then return wp, wp[4] end
end

function L.Arrow(id, title)
  local wp, label = L.Target(id)
  if not wp then ns.Print(("no location known for %s."):format(title or "that quest")); return end
  ns.Fire("SetWaypoints", { id = "ql:" .. id, title = title, wp = { { wp[1], wp[2], wp[3], label or title } } }, true)
end

local function LinkQuest(id)
  -- Newer clients take the quest ID, older ones the log index: ID first (a real quest ID is
  -- never a valid log index, while a small log index could be some other quest's ID).
  local link = GetQuestLink and GetQuestLink(id)
  if not link then
    local i = LogIndex(id)
    link = i and GetQuestLink and GetQuestLink(i)
  end
  if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
end

local function OpenLog(id)
  if QuestMapFrame_OpenToQuestDetails and not QuestLogFrame then QuestMapFrame_OpenToQuestDetails(id); return end
  if C_QuestLog and C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(id) end
  local i = LogIndex(id)
  if i and SelectQuestLogEntry then SelectQuestLogEntry(i) end
  if QuestLogFrame and ShowUIPanel then ShowUIPanel(QuestLogFrame)
  elseif ToggleQuestLog then ToggleQuestLog() end
end

local function ShowMenu(anchor, items)
  if not menu then
    menu = UI.Panel(nil, UIParent, 170, 40)
    menu:SetFrameStrata("DIALOG"); menu:SetClampedToScreen(true); menu.rows = {}
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("DIALOG")
    catcher:SetFrameLevel(math.max(0, menu:GetFrameLevel() - 1))
    catcher:RegisterForClicks("AnyUp"); catcher:SetScript("OnClick", function() menu:Hide() end); catcher:Hide()
    menu:SetScript("OnShow", function() catcher:Show() end)
    menu:SetScript("OnHide", function() catcher:Hide() end)
  end
  local y = 6
  for i, it in ipairs(items) do
    local r = menu.rows[i]
    if not r then
      r = CreateFrame("Button", nil, menu); r:SetHeight(18); UI.Hover(r)
      r.text = UI.Text(r, "GameFontHighlightSmall"); r.text:SetPoint("LEFT", 8, 0)
      menu.rows[i] = r
    end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 4, -y); r:SetPoint("TOPRIGHT", -4, -y)
    r.text:SetText(it.text)
    r:SetScript("OnClick", function() menu:Hide(); if it.fn then it.fn() end end)
    r:EnableMouse(it.fn ~= nil)
    r:Show()
    y = y + 18
  end
  for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
  menu:SetHeight(y + 6)
  local fs, us = anchor:GetEffectiveScale(), UIParent:GetEffectiveScale()
  if fs and us and us > 0 then menu:SetScale(fs / us) end
  menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 12, 0)
  menu:Show()
end

local function QuestMenu(row, id, title)
  local items = { { text = "|cff808080" .. (title or "Quest"):upper() .. "|r" },
    { text = "Arrow to it", fn = function() L.Arrow(id, title) end },
    { text = "Open in the quest log", fn = function() OpenLog(id) end } }
  if IsInGroup and IsInGroup() then items[#items + 1] = { text = "Share it with the party", fn = function() ns.ShareQuest(id) end } end
  items[#items + 1] = { text = ns.C("warn") .. "Abandon...|r", fn = function() ns.ConfirmAbandon(id, title) end }
  ShowMenu(row, items)
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local function Tracker() return _G.CoffeyGuideTracker end
-- Docked: a child of the tracker, so it hides (hidden tracker, raid, battleground), fades and
-- scales with it. Floating: shown on its own, where you dragged it.
local function Docked()
  local t = Tracker()
  return ns.db.questListDock ~= false and t or nil
end

local function Undock()
  local s, x, top = frame:GetEffectiveScale(), frame:GetLeft(), frame:GetTop()
  ns.db.questListDock = false
  frame:SetParent(UIParent)
  frame:SetScale(ns.db.scale or 1)
  local u = frame:GetEffectiveScale()
  frame:ClearAllPoints()
  if x then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * s / u, top * s / u) end
end

function L.Place()
  if not frame then return end
  frame:ClearAllPoints()
  local t = Docked()
  if t then
    frame:SetParent(t)
    frame:SetScale(1)
    frame:SetClampedToScreen(false) -- near the screen's bottom it runs off rather than over the tracker
    frame:SetWidth(t:GetWidth())
    frame:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6)
  else
    frame:SetParent(UIParent)
    frame:SetScale(ns.db.scale or 1)
    frame:SetClampedToScreen(true)
    frame:SetWidth((t and t:GetWidth()) or 340)
    local p = ns.db.questListPos
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -420) end
  end
  frame:SetFrameStrata("MEDIUM")
end

local function NewRow()
  local r = CreateFrame("Button", nil, frame.body)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  UI.Hover(r, 0.06)
  r.text = UI.Text(r, "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", 0, 0)
  r:SetScript("OnClick", function(self, button)
    local ln = self.line
    if not ln then return end
    if ln.kind == "zone" then
      ns.char.qlCollapsed = ns.char.qlCollapsed or {}
      ns.char.qlCollapsed[ln.zone] = not ns.char.qlCollapsed[ln.zone] or nil
      L.Refresh()
    elseif ln.id then
      local title = ns.logIDs[ln.id]
      if button == "RightButton" then QuestMenu(self, ln.id, title)
      elseif IsShiftKeyDown and IsShiftKeyDown() then LinkQuest(ln.id)
      else L.Arrow(ln.id, title) end
    end
  end)
  r:SetScript("OnEnter", function(self)
    local ln = self.line
    if not (ln and ln.id) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(ns.logIDs[ln.id] or "Quest", 1, 0.82, 0)
    local t = ns.QuestReady(ln.id) and ns.TurninFor(ln.id)
    if t then
      local where = ns.DirectionText(t.wp)
      GameTooltip:AddLine("Ready to hand in" .. (t.npc and (" to " .. t.npc) or "") .. (where and (", " .. where) or "") .. ".", 0.3, 0.9, 0.3, true)
      if t.step and t.step.title then GameTooltip:AddLine("On the route: " .. t.step.title, 0.6, 0.6, 0.6) end
    else
      local row, st = ns.ObjectiveFor(ln.id)
      if row then
        GameTooltip:AddLine((ns.SubText(row):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), 0.9, 0.9, 0.9, true)
        if st and st.title then GameTooltip:AddLine("On the route: " .. st.title, 0.6, 0.6, 0.6) end
      elseif not ns.QuestRows(ln.id) then
        GameTooltip:AddLine("Not on the guide's route.", 0.6, 0.6, 0.6)
      end
    end
    GameTooltip:AddLine("Click: arrow. Shift-click: link. Right-click: more.", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return r
end

local function Create()
  if frame then return end
  frame = UI.Panel("CoffeyGuideQuestList", UIParent, 340, 60)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true)
  frame.head = CreateFrame("Button", nil, frame)
  frame.head:SetPoint("TOPLEFT", 0, 0); frame.head:SetPoint("TOPRIGHT", 0, 0); frame.head:SetHeight(24)
  frame.head:RegisterForDrag("LeftButton")
  frame.head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  frame.head:SetScript("OnDragStart", function()
    if ns.db.lock then ns.LockedHint(); return end
    if Docked() then Undock() end
    frame:StartMoving()
  end)
  frame.head:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local p, _, rp, x, y = frame:GetPoint(); ns.db.questListPos = { p, rp, x, y }
  end)
  frame.head:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      ns.db.questListDock = ns.db.questListDock == false
      L.Place(); L.Refresh()
    else
      ns.char.qlFolded = not ns.char.qlFolded or nil
      L.Refresh()
    end
  end)
  UI.Tooltip(frame.head, "Quests", function()
    return { "Click: fold or unfold the list.", "Right-click: " .. (Docked() and "let it float" or "dock it under the tracker") .. ".",
      "Drag: move it." }
  end)
  frame.title = UI.Text(frame.head, "GameFontNormalSmall")
  frame.title:SetPoint("LEFT", PAD, -1)
  frame.count = UI.Text(frame.head, "GameFontHighlightSmall")
  frame.count:SetPoint("RIGHT", -PAD, -1); frame.count:SetJustifyH("RIGHT")
  frame.body = CreateFrame("Frame", nil, frame)
  frame.body:SetPoint("TOPLEFT", PAD, -26); frame.body:SetPoint("TOPRIGHT", -PAD, -26)
  frame.body:SetHeight(10)
  frame.rows = {}
  frame.more = UI.Text(frame, "GameFontDisableSmall")
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta)
    if ns.char.qlFolded then return end
    if delta < 0 and not L.overflow then return end -- nothing more below
    offset = math.max(0, offset - delta * 3)
    L.Refresh()
  end)
end

-- The game's own quest watch list, hidden while ours shows (a setting). Only our own hide is
-- ever undone, so another addon that hides it keeps it hidden. Not touched in combat; fixed up
-- when combat ends.
local watchHooked, weHid = false, false
local function GameWatch()
  -- Classic: QuestWatchFrame. Wrath-era: WatchFrame. Modern clients (WoW Forever): ObjectiveTrackerFrame.
  return _G.QuestWatchFrame or _G.WatchFrame or _G.ObjectiveTrackerFrame
end
function L.UpdateGameWatch()
  local w = GameWatch()
  if not w then return end
  local function ours() return ns.db.questList and ns.db.hideQuestWatch and frame and frame:IsVisible() end
  if not watchHooked then
    watchHooked = true
    local function again(self)
      if ours() and self:IsShown() and not InCombatLockdown() then weHid = true; self:Hide() end
    end
    hooksecurefunc(w, "Show", again)
    if w.SetShown then hooksecurefunc(w, "SetShown", again) end
  end
  if InCombatLockdown() then return end
  if ours() then
    if w:IsShown() then weHid = true; w:Hide() end
  elseif weHid then
    weHid = false
    local watches = (GetNumQuestWatches and GetNumQuestWatches())
      or (C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()) or 0
    if watches > 0 or _G.ObjectiveTrackerFrame == w then w:Show() end
  end
end

function L.Refresh()
  if not (frame and ns.db) then return end
  local any = next(ns.logIDs) ~= nil
  if not ns.db.questList or not any then
    frame:Hide(); L.UpdateGameWatch(); return
  end
  if frame:GetParent() ~= (Docked() or UIParent) then L.Place() end
  local n, max = ns.LogCount and ns.LogCount() or 0, ns.LogMax and ns.LogMax() or 20
  local ready = 0
  for id in pairs(ns.logIDs) do if ns.QuestReady(id) then ready = ready + 1 end end
  frame.title:SetText(UI.AccentHex() .. "QUESTS|r" .. (ns.char.qlFolded and "  |cff808080(folded)|r" or ""))
  frame.count:SetText((ready > 0 and (ns.C("good") .. ready .. " ready|r  ") or "") .. "|cffaaaaaa" .. n .. "/" .. max .. "|r")
  local width = frame:GetWidth() - PAD * 2
  for _, r in ipairs(frame.rows) do r:Hide() end
  frame.more:Hide()
  if ns.char.qlFolded then
    frame.body:Hide()
    frame:SetHeight(26)
    frame:Show(); L.UpdateGameWatch()
    return
  end
  frame.body:Show()
  lines = L.Lines()
  if offset > #lines - 1 then offset = math.max(0, #lines - 1) end
  local y, shown, i = 0, 0, offset + 1
  while lines[i] do
    local ln = lines[i]
    shown = shown + 1
    local r = frame.rows[shown] or NewRow()
    frame.rows[shown] = r
    r.line = ln
    r.text:SetWidth(width)
    r.text:SetText(ln.kind == "zone" and ("|cff8a8a8a" .. ln.text .. "|r") or ln.text)
    local h = math.max(13, r.text:GetStringHeight() or 13)
    if ln.kind == "zone" and shown > 1 then y = y + 4 end
    if y + h > MAX_H then shown = shown - 1; break end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetSize(width, h)
    r:Show()
    y = y + h + LINE_GAP
    i = i + 1
  end
  local hidden = #lines - (offset + shown)
  L.overflow = hidden > 0
  if hidden > 0 or offset > 0 then
    frame.more:SetText(("|cff808080%s%s|r"):format(offset > 0 and ("\226\150\178 " .. offset .. " above  ") or "",
      hidden > 0 and ("\226\150\188 " .. hidden .. " more (scroll)") or ""))
    frame.more:ClearAllPoints(); frame.more:SetPoint("TOPLEFT", frame.body, "TOPLEFT", 0, -y - 2)
    frame.more:Show()
    y = y + 14
  end
  frame.body:SetHeight(math.max(y, 1))
  frame:SetHeight(26 + y + 8)
  frame:Show()
  L.UpdateGameWatch()
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
local hooked = false
local function HookTracker()
  local t = Tracker()
  if hooked or not t then return end
  hooked = true
  -- The game's watch list comes back while ours is hidden with the tracker, and goes again.
  t:HookScript("OnShow", function() L.Refresh() end)
  t:HookScript("OnHide", function() L.UpdateGameWatch() end)
end

local regen = CreateFrame("Frame")
regen:RegisterEvent("PLAYER_REGEN_ENABLED")
regen:SetScript("OnEvent", function() if ns.db then L.UpdateGameWatch() end end)

ns.On("Login", function() Create(); L.Place() end)
ns.On("Refresh", function() HookTracker(); L.Refresh() end)
ns.On("SettingsChanged", function()
  -- After the tracker has applied its new size and scale.
  local function again() L.Place(); L.Refresh() end
  if C_Timer and C_Timer.After then C_Timer.After(0, again) else again() end
end)
ns.On("ToggleQuestList", function()
  ns.db.questList = not ns.db.questList
  L.Refresh()
  ns.Print(ns.db.questList and "quest list on." or "quest list off (the game's own shows again).")
end)
-- Distances on ready quests stay current while you walk.
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(2, function() if hasReady and frame and frame:IsVisible() and not ns.char.qlFolded then L.Refresh() end end)
end
