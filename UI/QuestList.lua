-- Coffey's Leveling Guide quest list: the quests in your log, grouped by zone like the game's
-- own list, with live objective counts. A quest that's ready says where it goes and which way.
-- Click a quest for the arrow (its turn-in when ready, else where its objectives are),
-- shift-click to link it, right-click for more (you can also hide one from the list there: its map
-- pins stay). By default it's its own window with no
-- background, on the right of the screen where the game's list sits; drag it anywhere while the
-- UI is unlocked. It can also dock under the tracker (and hide, fade and scale with it). While
-- it shows, the game's own quest list can be hidden so there's one list on screen.
local ADDON, ns = ...
local UI = ns.UI

local L = {}
ns.QuestList = L

local PAD, LINE_GAP = 10, 1
local MAX_H = 380          -- taller lists scroll with the mouse wheel (docked)
local MAX_H_FLOAT = 520    -- on its own
local WIDTH_FLOAT = 280
local frame, menu
local lines = {}           -- what's drawn: { kind, text, id, zone, ... }
local offset = 0           -- first line shown (scrolling)
local hasReady = false
local showHidden = false   -- quests you hid are listed too (dimmed), to bring one back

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
  local hide, hiddenN = ns.char.listHide or {}, 0
  for _, gr in ipairs(ns.QuestLogSnapshot()) do
    local list = {}
    for _, q in ipairs(gr.quests) do
      local off = q.id and hide[q.id]
      if off then hiddenN = hiddenN + 1 end
      if showHidden or not off then list[#list + 1] = q end
    end
    if #list > 0 then
      local zone = gr.name or "Quests"
      out[#out + 1] = { kind = "zone", zone = zone, text = (collapsed[zone] and "+ " or "- ") .. zone:upper() }
      if not collapsed[zone] then
        -- Ready first, then the rest in log order.
        for i, q in ipairs(list) do q._ord = i; q._ready = q.id and ns.QuestReady(q.id) or q.complete end
        table.sort(list, function(a, b)
          if (a._ready and true or false) ~= (b._ready and true or false) then return a._ready and true or false end
          return a._ord < b._ord
        end)
        for _, q in ipairs(list) do
          local mark = q.id and here[q.id] and (UI.AccentHex() .. "\226\150\184|r ") or ""
          local tag = q.id and ns.QuestTagText and ns.QuestTagText(q.id) or ""
          out[#out + 1] = { kind = "quest", id = q.id, title = q.title,
            text = mark .. DiffColor(q.level) .. "[" .. (q.level or "?") .. "]|r " .. (q.id and hide[q.id] and "|cff808080" or "|cffffffff") .. (q.title or "?") .. "|r" .. tag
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
  if hiddenN > 0 then
    out[#out + 1] = { kind = "hidden", text = ("|cff808080%d hidden (click to %s)|r"):format(hiddenN, showHidden and "hide again" or "show") }
  else
    showHidden = false
  end
  return out
end

-- Take one quest off the list, or put it back. Only this list: the quest keeps its pins on the map
-- and its place in the guide. Forgotten once the quest leaves your log.
function L.Hide(id, on)
  if not id then return end
  ns.char.listHide = ns.char.listHide or {}
  ns.char.listHide[id] = on and true or nil
  L.Refresh()
end
function L.ShowHidden(on) showHidden = on and true or false; L.Refresh() end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
-- Where a quest is worked on: its turn-in when ready, else its next objective's place on the
-- route, else (QuestieDB) the closest spawn it needs, else its place on a class quest step, else
-- its turn-in or pickup.
function L.Target(id)
  if not id then return nil end
  if ns.QuestReady(id) then
    local t = ns.TurninFor(id)
    if t and t.wp then return t.wp, t.npc end
  end
  local row = ns.ObjectiveFor(id)
  if row and row.wp then return row.wp, row.wp[4] end
  local near = not ns.QuestReady(id) and (ns.Spawns and ns.Spawns.NearestObjective(id) or ns.StepPlace(id))
  if near then return near, near[4] end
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
    menu = UI.Panel(nil, UIParent, 200, 40)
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
  local off = ns.char.listHide and ns.char.listHide[id]
  items[#items + 1] = { text = off and "Show in this list again" or "Hide from this list (pins stay)", fn = function() L.Hide(id, not off) end }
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
  return ns.db.questListDocked and t or nil
end

-- No background on its own (like the game's list); a faint one while the mouse is over it, so
-- you can see what you're about to drag. Docked, it wears the tracker's panel.
local function Skin()
  if not (frame and frame.skin) then return end
  if Docked() then frame.skin:SetAlpha(1); frame.skin:Show()
  elseif frame:IsMouseOver() then frame.skin:SetAlpha(0.55); frame.skin:Show()
  else frame.skin:Hide() end
end
local function HoverCheck()
  Skin()
  if C_Timer and C_Timer.After then C_Timer.After(0.15, Skin) end
end

local function Undock()
  local s, x, top = frame:GetEffectiveScale(), frame:GetLeft(), frame:GetTop()
  ns.db.questListDocked = false
  frame:SetParent(UIParent)
  frame:SetScale(ns.db.scale or 1)
  frame:SetWidth(WIDTH_FLOAT)
  frame:SetClampedToScreen(true)
  local u = frame:GetEffectiveScale()
  frame:ClearAllPoints()
  if x then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * s / u, top * s / u) end
  Skin()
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
    frame:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6 - UI.FrameReach(t, "bottom"))
  else
    frame:SetParent(UIParent)
    frame:SetScale(ns.db.scale or 1)
    frame:SetClampedToScreen(true)
    frame:SetWidth(WIDTH_FLOAT)
    local p = ns.db.questListPos
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
      -- Where the game's own list sits (it may be hidden by now, but it keeps its place), else
      -- the right side of the screen under the minimap.
      local g = _G.QuestWatchFrame or _G.WatchFrame or _G.ObjectiveTrackerFrame -- as GameWatch() picks it
      local gr, gt = g and g.GetRight and g:GetRight(), g and g.GetTop and g:GetTop()
      local us, gs = UIParent:GetEffectiveScale(), g and g.GetEffectiveScale and g:GetEffectiveScale()
      local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
      local fs = frame:GetEffectiveScale()
      if type(gr) == "number" and type(gt) == "number" and gs and fs and sw and sh
        and gr * gs / us > sw * 0.6 and gt * gs / us < sh * 0.95 and gt * gs / us > sh * 0.3 then
        frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", gr * gs / fs, gt * gs / fs)
      else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -80, -240)
      end
    end
  end
  frame:SetFrameStrata("MEDIUM")
  Skin()
end

ns.On("TrackerEdge", function() if frame and Docked() then L.Place() end end)

-- Drag it by any part while unlocked (it pops out of the tracker if docked).
local lastDrag, moving = 0, false
local function DragStart()
  if ns.db.lock then ns.LockedHint(); return end
  if Docked() then Undock() end
  moving = true
  frame:StartMoving()
end
local function DragStop()
  if not moving then return end -- locked: nothing moved, nothing to save
  moving = false
  frame:StopMovingOrSizing()
  lastDrag = GetTime()
  local p, _, rp, x, y = frame:GetPoint(); ns.db.questListPos = { p, rp, x, y }
end

local function NewRow()
  local r = CreateFrame("Button", nil, frame.body)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:RegisterForDrag("LeftButton")
  r:SetScript("OnDragStart", DragStart)
  r:SetScript("OnDragStop", DragStop)
  UI.Hover(r, 0.06)
  r.text = UI.Text(r, "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", 0, 0)
  r:SetScript("OnClick", function(self, button)
    local ln = self.line
    if not ln or GetTime() - lastDrag < 0.2 then return end -- the end of a drag isn't a click
    if ln.kind == "zone" then
      ns.char.qlCollapsed = ns.char.qlCollapsed or {}
      ns.char.qlCollapsed[ln.zone] = not ns.char.qlCollapsed[ln.zone] or nil
      L.Refresh()
    elseif ln.kind == "hidden" then L.ShowHidden(not showHidden)
    elseif ln.id then
      local title = ns.logIDs[ln.id]
      if button == "RightButton" then QuestMenu(self, ln.id, title)
      elseif IsShiftKeyDown and IsShiftKeyDown() then LinkQuest(ln.id)
      else L.Arrow(ln.id, title) end
    end
  end)
  r:SetScript("OnEnter", function(self)
    HoverCheck()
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
  r:SetScript("OnLeave", function() GameTooltip:Hide(); HoverCheck() end)
  return r
end

local function Create()
  if frame then return end
  frame = CreateFrame("Frame", "CoffeyGuideQuestList", UIParent)
  frame:SetSize(WIDTH_FLOAT, 60)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", DragStart)
  frame:SetScript("OnDragStop", DragStop)
  frame:SetScript("OnEnter", HoverCheck)
  frame:SetScript("OnLeave", HoverCheck)
  frame.skin = UI.Panel(nil, frame, 1, 1)
  frame.skin:SetAllPoints()
  frame.skin:SetFrameLevel(frame:GetFrameLevel())
  frame.skin:EnableMouse(false)
  frame.head = CreateFrame("Button", nil, frame)
  frame.head:SetFrameLevel(frame:GetFrameLevel() + 2)
  frame.head:SetPoint("TOPLEFT", 0, 0); frame.head:SetPoint("TOPRIGHT", 0, 0); frame.head:SetHeight(24)
  frame.head:RegisterForDrag("LeftButton")
  frame.head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  frame.head:SetScript("OnDragStart", DragStart)
  frame.head:SetScript("OnDragStop", DragStop)
  frame.head:HookScript("OnEnter", HoverCheck)
  frame.head:HookScript("OnLeave", HoverCheck)
  frame.head:SetScript("OnClick", function(_, button)
    if GetTime() - lastDrag < 0.2 then return end
    if button == "RightButton" then
      ns.db.questListDocked = not ns.db.questListDocked
      L.Place(); L.Refresh()
    else
      ns.char.qlFolded = not ns.char.qlFolded or nil
      L.Refresh()
    end
  end)
  UI.Tooltip(frame.head, "Quests", function()
    return { "Click: fold or unfold the list.", "Right-click: " .. (Docked() and "its own window again" or "dock it under the tracker") .. ".",
      ns.db.lock and "Locked in place: unlock from the tracker's menu to move it." or "Drag it by any part to move it." }
  end)
  frame.title = UI.Text(frame.head, "GameFontNormalSmall")
  frame.title:SetPoint("LEFT", PAD, -1)
  frame.count = UI.Text(frame.head, "GameFontHighlightSmall")
  frame.count:SetPoint("RIGHT", -PAD, -1); frame.count:SetJustifyH("RIGHT")
  frame.body = CreateFrame("Frame", nil, frame)
  frame.body:SetFrameLevel(frame:GetFrameLevel() + 2)
  frame.body:SetPoint("TOPLEFT", PAD, -26); frame.body:SetPoint("TOPRIGHT", -PAD, -26)
  frame.body:SetHeight(10)
  frame.rows = {}
  frame.more = UI.Text(frame.body, "GameFontDisableSmall")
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
-- Is the list wanted? Off by the setting, and while Questie runs (its own tracker does this job)
-- unless questListQuestie asks for both.
function L.Wanted()
  if not (ns.db and ns.db.questList) then return false end
  return ns.db.questListQuestie or not (ns.Spawns and ns.Spawns.AddOnLoaded("Questie"))
end

local watchHooked, weHid = false, false
local function GameWatch()
  -- Classic: QuestWatchFrame. Wrath-era: WatchFrame. Modern clients (WoW Forever): ObjectiveTrackerFrame.
  return _G.QuestWatchFrame or _G.WatchFrame or _G.ObjectiveTrackerFrame
end
function L.UpdateGameWatch()
  local w = GameWatch()
  if not w then return end
  local function ours() return L.Wanted() and ns.db.hideQuestWatch and frame and frame:IsVisible() end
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
  if not L.Wanted() or not any then
    frame:Hide(); L.UpdateGameWatch(); return
  end
  if frame:GetParent() ~= (Docked() or UIParent) then L.Place() end
  local n, max = ns.LogCount and ns.LogCount() or 0, ns.LogMax and ns.LogMax() or 20
  local ready = 0
  local hide = not showHidden and ns.char.listHide or {}
  for id in pairs(ns.logIDs) do if not hide[id] and ns.QuestReady(id) then ready = ready + 1 end end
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
  local maxH = Docked() and MAX_H or MAX_H_FLOAT
  while lines[i] do
    local ln = lines[i]
    shown = shown + 1
    local r = frame.rows[shown] or NewRow()
    frame.rows[shown] = r
    r.line = ln
    r.text:SetWidth(width)
    r.text:SetText(ln.kind == "zone" and ("|cff8a8a8a" .. ln.text .. "|r") or ln.text)
    local h = math.max(13, r.text:GetStringHeight() or 13)
    if (ln.kind == "zone" or ln.kind == "hidden") and shown > 1 then y = y + 4 end
    if y + h > maxH then shown = shown - 1; break end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetSize(width, h)
    r:Show()
    y = y + h + LINE_GAP
    i = i + 1
  end
  local hidden = #lines - (offset + shown)
  L.overflow = hidden > 0
  frame:EnableMouseWheel(L.overflow or offset > 0) -- else the camera zooms as usual over it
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
ns.PerfFrame("QuestListRegen", regen)
regen:SetScript("OnEvent", function() if ns.db then L.UpdateGameWatch() end end)

-- A quest you hid is forgotten when it's handed in, abandoned or picked up again.
local gone = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED" }) do pcall(gone.RegisterEvent, gone, e) end
ns.PerfFrame("QuestListHidden", gone)
gone:SetScript("OnEvent", function(_, event, a, b)
  -- Older clients send the log index before the quest ID on QUEST_ACCEPTED.
  local id = event == "QUEST_ACCEPTED" and type(b) == "number" and b or a
  if id and ns.char and ns.char.listHide then ns.char.listHide[id] = nil end
end)
ns.On("QuestTurnedIn", function(id) if id and ns.char and ns.char.listHide then ns.char.listHide[id] = nil end end)

ns.On("Login", function() Create(); L.Place() end)
ns.On("ResetPosition", function() ns.db.questListPos = nil; L.Place() end)
ns.On("Refresh", function() HookTracker(); L.Refresh() end)
ns.On("SettingsChanged", function()
  -- After the tracker has applied its new size and scale.
  local function again() L.Place(); L.Refresh() end
  if C_Timer and C_Timer.After then C_Timer.After(0, again) else again() end
end)
ns.On("ToggleQuestList", function()
  if L.Wanted() then
    ns.db.questList = false
  else
    -- Asked for while Questie runs: show it alongside Questie from now on.
    ns.db.questList = true
    if ns.Spawns and ns.Spawns.AddOnLoaded("Questie") then ns.db.questListQuestie = true end
  end
  L.Refresh()
  ns.Print(ns.db.questList and "quest list on." or "quest list off (the game's own shows again).")
end)
-- Distances on ready quests stay current while you walk.
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(2, ns.PerfWrap("ticker: quest list", function() if hasReady and frame and frame:IsVisible() and not ns.char.qlFolded then L.Refresh() end end))
end
