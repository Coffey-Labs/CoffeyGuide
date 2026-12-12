-- Coffey's Leveling Guide tracker: the always-on panel answering "what do I do now?".
-- Standard layout: the zone header with its progress in words, a NOW card (the objective to do,
-- with Done and Show on map), THEN (the next two), one heads-up at a time, and the next step after
-- this zone. Compact layout: just the NOW line. Zone actions live in the ⋯ menu. The panel
-- grows downward from its top edge, so its header stays put while the content changes.
local ADDON, ns = ...
local UI = ns.UI
local W = 340
local frame
-- Set by instance state. A manual show/compact toggle wins until the next zone change.
local context = { hidden = false, compact = false, override = false }

-- A signature spell icon per class: the faint watermark in the NOW card (class flair).
local CLASS_MARK = {
  WARRIOR = "Ability_Warrior_BattleShout", PALADIN = "Spell_Holy_HolyBolt", HUNTER = "Ability_Marksmanship",
  ROGUE = "Ability_Stealth", PRIEST = "Spell_Holy_PowerWordShield", SHAMAN = "Spell_Nature_Lightning",
  MAGE = "Spell_Frost_FrostBolt02", WARLOCK = "Spell_Shadow_ShadowBolt", DRUID = "Ability_Druid_CatForm",
}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t "

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------
local function SavePos(self)
  self:StopMovingOrSizing()
  local left, top = self:GetLeft(), self:GetTop()
  if left and top then
    ns.char.pos = { "TOPLEFT", "BOTTOMLEFT", left, top }
  else
    local p, _, rp, x, y = self:GetPoint()
    ns.char.pos = { p, rp, x, y }
  end
end

local function ApplyPos()
  frame:ClearAllPoints()
  local p = ns.char.pos
  if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  else frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -230) end
end

local function IsCompact() return ns.db.compact or (context.compact and not context.override) end
local function Flair() return ns.db.classFlair ~= false end

local function Plain(text) return (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
local function Gold(text) return "|cffffd100" .. text .. "|r" end

-- How far through the zone, in words.
local function ProgressWords(f)
  if f >= 1 then return "done" end
  if f < 0.12 then return "just started" end
  if f < 0.37 then return "a quarter done" end
  if f < 0.62 then return "half done" end
  if f < 0.87 then return "three quarters done" end
  return "almost done"
end

-- A plan row as a headline and a second line. Accept and turn-in rows: the verb and quest, then
-- who and the note. Other rows: the text up to the first semicolon, then the rest.
local function Split(s)
  local name = s.quest and s.quest[1]
  local tag = s.quest and s.act ~= "turnin" and ns.QuestTagText(s.quest[2]) or ""
  if (s.act == "accept" or s.act == "turnin") and name then
    local head = (s.act == "accept" and "Accept " or "Turn in ") .. Gold(name) .. tag
    local who = s.npc and ((s.act == "accept" and "From " or "At ") .. s.npc) or nil
    local note = s.text and s.text ~= "" and s.text or nil
    return head, (who and note) and (who .. ". " .. note) or who or note
  end
  local text = Plain(ns.SubText(s))
  local a, b = text:match("^(.-);%s*(.+)$")
  if a and #a > 0 then return a .. tag, b:sub(1, 1):upper() .. b:sub(2) end
  return text .. tag, nil
end

-- "Ann has it" for a quest party members have in their log.
local function PartyNote(id)
  local names = ns.PartyHas and ns.PartyHas(id)
  if not names then return nil end
  return table.concat(names, ", ") .. (#names == 1 and " has" or " have") .. " it"
end

-- Status of the hearthstone for a "Hearth to ..." row.
local hearthShown = false -- a cooldown is on the NOW card: refresh now and then so it counts down
local function HearthNote(s)
  if not (s.act == "hs" and (s.text or ""):lower():find("^hearth to")) then return nil end
  local cd = ns.HearthCooldown and ns.HearthCooldown()
  hearthShown = cd ~= nil and cd > 0
  if not cd then return nil end
  if cd <= 0 then return ns.C("good") .. "Hearthstone ready|r" end
  return ns.C("warn") .. "Hearthstone ready in " .. ns.FormatDuration(cd) .. ": fly or ride instead?|r"
end

local function FlightLabel()
  local to, left, estimate = ns.Flight and ns.Flight.Active()
  if not to then return nil end
  return ns.C("cur") .. "FLYING|r  |cffaaaaaa" .. to:upper() .. "|r"
    .. (left and ("   " .. ns.C("good") .. (estimate and "~" or "") .. ns.FormatClock(left) .. " LEFT|r") or "")
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function Tex(parent, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetTexture("Interface\\Buttons\\WHITE8X8")
  return t
end

local function BuildFlair()
  -- Corner brackets: two thin strokes per corner.
  frame.corners = {}
  local L, T = 16, 2
  for _, c in ipairs({ { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMLEFT", 1, 1 }, { "BOTTOMRIGHT", -1, 1 } }) do
    local h = Tex(frame, "OVERLAY"); h:SetSize(L, T); h:SetPoint(c[1], c[2], c[3])
    local v = Tex(frame, "OVERLAY"); v:SetSize(T, L); v:SetPoint(c[1], c[2], c[3])
    UI.AccentTexture(h, 0.95); UI.AccentTexture(v, 0.95)
    frame.corners[#frame.corners + 1] = h; frame.corners[#frame.corners + 1] = v
  end
  -- Ornament rule under the header: a line fading out both ways with a diamond in the middle.
  local rule = CreateFrame("Frame", nil, frame)
  rule:SetSize(W - 40, 7)
  rule.left = Tex(rule); rule.left:SetPoint("LEFT"); rule.left:SetPoint("RIGHT", rule, "CENTER", -6, 0); rule.left:SetHeight(1)
  rule.right = Tex(rule); rule.right:SetPoint("RIGHT"); rule.right:SetPoint("LEFT", rule, "CENTER", 6, 0); rule.right:SetHeight(1)
  rule.dia = Tex(rule, "OVERLAY"); rule.dia:SetSize(5, 5); rule.dia:SetPoint("CENTER")
  if rule.dia.SetRotation then rule.dia:SetRotation(math.rad(45)) end
  UI.AccentTexture(rule.dia, 0.95)
  function rule:Paint()
    local r, g, b = UI.Accent()
    UI.Gradient(self.left, "HORIZONTAL", { r, g, b, 0 }, { r, g, b, 0.8 })
    UI.Gradient(self.right, "HORIZONTAL", { r, g, b, 0.8 }, { r, g, b, 0 })
  end
  frame.rule = rule
  -- Crest ring: a class-colored disc just behind the round class icon.
  frame.ring = frame:CreateTexture(nil, "BORDER")
  frame.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
end

local function MenuRow(menu, i)
  local r = menu.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, menu)
  r:SetSize(200, 20)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0)
  r.text = UI.Text(r, "GameFontHighlightSmall"); r.text:SetPoint("LEFT", 10, 0); r.text:SetWidth(184)
  if r.text.SetMaxLines then r.text:SetMaxLines(1) end
  r:SetScript("OnEnter", function(self) if self.fn then self.bg:SetColorTexture(1, 1, 1, 0.08) end end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0) end)
  r:SetScript("OnClick", function(self)
    if not self.fn then return end
    menu:Hide()
    self.fn()
  end)
  menu.rows[i] = r
  return r
end

local function BuildMenu()
  local menu = UI.Panel(nil, UIParent, 200, 100)
  menu:SetFrameStrata("DIALOG")
  menu:SetClampedToScreen(true)
  menu.rows = {}
  menu:Hide()
  -- A click anywhere else closes it.
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("DIALOG")
  catcher:SetFrameLevel(math.max(0, menu:GetFrameLevel() - 1))
  catcher:RegisterForClicks("AnyUp")
  catcher:SetScript("OnClick", function() menu:Hide() end)
  catcher:Hide()
  menu:SetScript("OnShow", function() catcher:Show() end)
  menu:SetScript("OnHide", function() catcher:Hide() end)
  frame.menu = menu
end

-- Toggle the menu, or (rebuild = true) refresh its items in place while it's open.
local function OpenMenu(rebuild)
  local menu = frame.menu
  if menu:IsShown() and not rebuild then menu:Hide(); return end
  local idx, cur = ns.ViewIndex(), ns.CurrentIndex()
  local step = ns.route[idx]
  if not step then menu:Hide(); return end
  local plan, now, near = ns.NowRow(step)
  local state = ns.StepState(step)
  local items = {}
  local function head(t) items[#items + 1] = { text = "|cff808080" .. t:upper() .. "|r" } end
  local function item(t, fn) items[#items + 1] = { text = t, fn = fn } end
  if near then
    head("This objective")
    item("Later (back to the plan)", function() ns.SnoozeNearby() end)
  elseif plan and now then
    head("This objective")
    item("Skip it", function() ns.MarkSub(step, plan[now], true) end)
    local id = plan[now].quest and plan[now].quest[2]
    if id and plan[now].act ~= "turnin" then
      item("Skip the whole quest", function() ns.SkipQuest(step, id) end)
    end
    if id and ns.logIDs[id] and IsInGroup and IsInGroup() then
      item("Share it with the party", function() ns.ShareQuest(id) end)
    end
  end
  head(step.title or "This step")
  if ns.char.done[step.id] or ns.char.skip[step.id] then
    item("Undo done / skipped", function() ns.ToggleDone(step) end)
  else
    item("Mark the zone done", function() ns.ToggleDone(step) end)
    if not state or state == "behind" then item("Skip the zone", function() ns.Skip(step) end) end
  end
  if idx > 1 then item("Look at the previous step", function() ns.SetView(idx - 1) end) end
  if idx < #ns.route then item("Look at the next step", function() ns.SetView(idx + 1) end) end
  if idx ~= cur then item(ns.C("cur") .. "Back to the current step|r", function() ns.SetView(nil) end) end
  head("Tracker")
  item(IsCompact() and "Full tracker" or "Compact tracker", function() ns.Fire("ToggleCompact") end)
  item("Open the full guide", function() ns.Fire("OpenGuide") end)
  item("Hide the tracker", function() frame:Hide(); ns.char.hidden = true end)

  local y = 6
  for i, it in ipairs(items) do
    local r = MenuRow(menu, i)
    r.fn = it.fn
    r.text:SetText(it.text)
    r:SetHeight(it.fn and 20 or 18)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
    r:Show()
    y = y + r:GetHeight()
  end
  for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
  menu:SetHeight(y + 6)
  -- Match the tracker's scale; the menu is parented to UIParent so the tracker can't clip it.
  local fs, us = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
  if fs and us and us > 0 then menu:SetScale(fs / us) end
  menu:ClearAllPoints(); menu:SetPoint("TOPRIGHT", frame.dots, "BOTTOMRIGHT", 0, -2)
  menu:Show()
  menu.stepID = step.id
end

-- THEN rows: a checkbox (click to toggle), the row itself sets a waypoint.
local function ThenRow(i)
  local r = frame.trows[i]
  if r then return r end
  r = CreateFrame("Button", nil, frame)
  r:SetSize(W - 24, 18)
  r.box = CreateFrame("Button", nil, r)
  r.box:SetSize(13, 13); r.box:SetPoint("TOPLEFT", 0, -2)
  r.box.tex = r.box:CreateTexture(nil, "ARTWORK"); r.box.tex:SetAllPoints()
  UI.Hover(r.box, 0.15)
  r.box:SetScript("OnClick", function()
    local step = ns.route[ns.ViewIndex()]
    if step and r.s then ns.MarkSub(step, r.s, not ns.SubDone(step, r.s)) end
  end)
  UI.Tooltip(r.box, "Done?", "Click to mark this objective done or not done.")
  r.text = UI.Text(r, "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", r.box, "TOPRIGHT", 6, 0)
  r.text:SetWidth(W - 48)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, button)
    local step = ns.route[ns.ViewIndex()]
    if not step or not self.s then return end
    if button == "RightButton" then ns.MarkSub(step, self.s, not ns.SubDone(step, self.s))
    else ns.Fire("SetWaypoints", { id = step.id .. ":manual", title = step.title, wp = ns.SubWaypoints(self.s) }, true) end
  end)
  UI.Tooltip(r, function() return r.s and ns.SubText(r.s) or (r.label or "") end, function()
    if not r.s then return {} end
    return { "Click: waypoint to this objective", "Checkbox or right-click: mark done / not done" }
  end)
  frame.trows[i] = r
  return r
end

-- The single heads-up line below THEN (talent, class quest left open, attunement).
local function BuildHeadsUp()
  local h = CreateFrame("Button", nil, frame)
  h:SetSize(W - 20, 22)
  h.icon = UI.Icon(h, 18); h.icon:SetPoint("LEFT", 0, 0)
  h.border = UI.IconBorder(h.icon)
  h.text = UI.Text(h, "GameFontHighlightSmall")
  h.text:SetPoint("LEFT", h.icon, "RIGHT", 6, 0); h.text:SetWidth(W - 110)
  if h.text.SetMaxLines then h.text:SetMaxLines(2) end
  h.btn = UI.Button(h, "", 62, function() if h.onClick then h.onClick() end end)
  h.btn:SetHeight(20); h.btn:SetPoint("RIGHT", 0, 0)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h:SetScript("OnClick", function(_, button)
    if button == "RightButton" then if h.onRightClick then h.onRightClick() end
    elseif h.onClick then h.onClick() end
  end)
  h:SetScript("OnEnter", function(self)
    if not (self.tipTitle and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.tipTitle, 1, 0.82, 0)
    for _, l in ipairs(self.tipLines or {}) do GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
    GameTooltip:Show()
  end)
  h:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  frame.heads = h
end

local function BuildNow()
  local now = CreateFrame("Frame", nil, frame)
  now:SetSize(W - 20, 80)
  if now.SetClipsChildren then now:SetClipsChildren(true) end
  now.bg = now:CreateTexture(nil, "BACKGROUND"); now.bg:SetAllPoints(); UI.AccentTexture(now.bg, 0.10)
  now.edge = now:CreateTexture(nil, "BORDER"); now.edge:SetPoint("TOPLEFT"); now.edge:SetPoint("BOTTOMLEFT"); now.edge:SetWidth(2)
  UI.AccentTexture(now.edge, 0.95)
  now.mark = now:CreateTexture(nil, "BORDER")
  now.mark:SetSize(110, 110); now.mark:SetPoint("BOTTOMRIGHT", 26, -30)
  now.mark:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  now.label = UI.Text(now, "GameFontNormalSmall")
  now.label:SetPoint("TOPLEFT", 12, -8)
  now.icon = UI.Icon(now, 16); now.icon:SetPoint("TOPLEFT", 12, -24)
  now.head = UI.Text(now, "GameFontHighlight")
  now.head:SetPoint("TOPLEFT", now.icon, "TOPRIGHT", 6, 1); now.head:SetWidth(W - 112)
  now.sub = UI.Text(now, "GameFontHighlightSmall")
  now.sub:SetPoint("TOPLEFT", now.head, "BOTTOMLEFT", 0, -3); now.sub:SetWidth(W - 112)
  now.sub:SetTextColor(0.72, 0.72, 0.72)
  if now.sub.SetMaxLines then now.sub:SetMaxLines(4) end
  now.count = UI.Text(now, "GameFontNormal")
  now.count:SetPoint("TOPRIGHT", -10, -22); now.count:SetJustifyH("RIGHT")
  now.done = UI.Button(now, CHECK .. "Done", 70, function()
    if now.onDone then now.onDone() end
  end, "primary")
  UI.Tooltip(now.done, "Done", function()
    return { now.whole and "Mark this step done. Undo is in the menu (top right)." or "Mark this objective done.",
      "Key binding: Options > Keybindings > AddOns." }
  end)
  now.map = UI.Button(now, "Show on map", 92, function() ns.Fire("WaypointCurrent", true) end)
  UI.Tooltip(now.map, "Show on map", "Waypoint, map pin and arrow for this objective.")
  now.later = UI.Button(now, "Later", 56, function() ns.SnoozeNearby() end)
  UI.Tooltip(now.later, "Later", "Back to the plan. It comes back when you return here, or when the plan reaches it.")
  now.skip = UI.Button(now, "Skip", 50, function() if now.onSkip then now.onSkip() end end)
  UI.Tooltip(now.skip, "Skip this quest", "An elite or group quest, and you're on your own. Skips all of its rows; undo with the checkboxes in the Quest Log tab.")
  for _, b in ipairs({ now.done, now.map, now.later, now.skip }) do b:SetHeight(20) end
  frame.now = now
end

local function Create()
  frame = UI.Panel("CoffeyGuideTracker", UIParent, W, 200)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not ns.db.lock then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self) SavePos(self); if ns.QuestItemButtonMoved then ns.QuestItemButtonMoved() end end)
  frame:HookScript("OnHide", function() if ns.QuestItemButton then ns.QuestItemButton(nil) end end)
  -- Shown again (also after Alt-Z hides the whole UI): lay out again, which brings the item button back.
  frame:HookScript("OnShow", function() if ns.QueueRefresh then ns.QueueRefresh() end end)
  frame:SetScale(ns.db.scale or 1)
  UI.Style(frame, ns.db.bgAlpha)
  ApplyPos()

  BuildFlair()

  -- Header: class crest, zone, its band and progress, ⋯ and ×.
  frame.crest = frame:CreateTexture(nil, "ARTWORK")
  frame.crest:SetSize(24, 24)
  frame.ring:SetPoint("TOPLEFT", frame.crest, "TOPLEFT", -2, 2)
  frame.ring:SetPoint("BOTTOMRIGHT", frame.crest, "BOTTOMRIGHT", 2, -2)
  frame.title = UI.Text(frame, "GameFontNormalLarge")
  if frame.title.SetMaxLines then frame.title:SetMaxLines(1) end
  frame.band = UI.Text(frame, "GameFontHighlightSmall")
  frame.band:SetWidth(W - 100)
  -- Leveling pace and party members, each a small line under the band when there's something to say.
  frame.pace = UI.Text(frame, "GameFontDisableSmall")
  frame.pace:SetWidth(W - 24)
  if frame.pace.SetMaxLines then frame.pace:SetMaxLines(2) end
  frame.partyLine = UI.Text(frame, "GameFontHighlightSmall")
  frame.partyLine:SetWidth(W - 24)
  if frame.partyLine.SetMaxLines then frame.partyLine:SetMaxLines(2) end

  local close = UI.CloseButton(frame, function() frame:Hide(); ns.char.hidden = true end)
  UI.Tooltip(close, "Hide tracker", "Bring it back with /cguide, the minimap button or a key binding.")
  frame.close = close
  frame.dots = UI.Glyph(frame, 20, "dots", "More", "Zone actions, earlier and later steps, compact tracker and the full guide.", function() OpenMenu() end)
  frame.dots:SetPoint("RIGHT", close, "LEFT", -2, 0)

  -- Zone progress bar.
  frame.bar = UI.Bar(frame, W - 20, 4)

  -- Suggestion / undo banner (the heads-up slot when it applies; it sits above NOW).
  local bn = CreateFrame("Frame", nil, frame)
  bn:SetSize(W - 20, 44)
  bn.bg = bn:CreateTexture(nil, "BACKGROUND"); bn.bg:SetAllPoints(); UI.AccentTexture(bn.bg, 0.12)
  bn.edge = bn:CreateTexture(nil, "BORDER"); bn.edge:SetPoint("TOPLEFT"); bn.edge:SetPoint("BOTTOMLEFT"); bn.edge:SetWidth(2)
  UI.AccentTexture(bn.edge, 0.95)
  bn.icon = UI.Icon(bn, 18, "Interface\\Icons\\INV_Misc_Map_01"); bn.icon:SetPoint("TOPLEFT", 8, -5)
  UI.IconBorder(bn.icon)
  bn.text = UI.Text(bn, "GameFontHighlightSmall")
  bn.text:SetPoint("TOPLEFT", bn.icon, "TOPRIGHT", 6, 0); bn.text:SetWidth(W - 52)
  bn.yes = UI.Button(bn, "Go there", 80, function() if bn.onYes then bn.onYes() end end, "primary")
  bn.no = UI.Button(bn, "Not now", 70, function() if bn.onNo then bn.onNo() end end)
  bn.no:SetPoint("BOTTOMRIGHT", -4, 3)
  bn.yes:SetPoint("RIGHT", bn.no, "LEFT", -4, 0)
  bn.yes:SetHeight(20); bn.no:SetHeight(20)
  frame.banner = bn

  BuildNow()

  -- THEN.
  frame.thenLabel = UI.Text(frame, "GameFontNormalSmall")
  frame.trows = {}

  BuildHeadsUp()

  -- Footer: the next step after this zone, and the step count. A long step title wraps to a
  -- second line instead of being cut off.
  frame.sep = Tex(frame, "ARTWORK"); frame.sep:SetHeight(1); frame.sep:SetVertexColor(1, 1, 1, 0.08)
  frame.after = CreateFrame("Button", nil, frame)
  frame.after:SetSize(W - 110, 16)
  frame.after.text = UI.Text(frame.after, "GameFontHighlightSmall")
  frame.after.text:SetPoint("TOPLEFT"); frame.after.text:SetWidth(W - 110)
  frame.after.text:SetJustifyH("LEFT")
  if frame.after.text.SetWordWrap then frame.after.text:SetWordWrap(true) end
  if frame.after.text.SetMaxLines then frame.after.text:SetMaxLines(2) end
  frame.after:SetScript("OnClick", function(self) if self.back then ns.SetView(nil) end end)
  frame.stepCount = UI.Text(frame, "GameFontDisableSmall")
  frame.stepCount:SetJustifyH("RIGHT")

  -- Compact line: checkbox + the next objective.
  frame.action = CreateFrame("Button", nil, frame)
  frame.action:SetSize(W - 20, 18)
  frame.action.check = CreateFrame("Button", nil, frame.action)
  frame.action.check:SetSize(16, 16); frame.action.check:SetPoint("TOPLEFT", 0, -1)
  frame.action.check.tex = frame.action.check:CreateTexture(nil, "ARTWORK"); frame.action.check.tex:SetAllPoints()
  UI.Hover(frame.action.check, 0.15)
  frame.action.check:SetScript("OnClick", function() ns.CheckCurrent() end)
  UI.Tooltip(frame.action.check, "Check off", "Mark this objective done. Key binding: Options > Keybindings > AddOns.")
  frame.action.text = UI.Text(frame.action, "GameFontHighlight")
  frame.action.text:SetPoint("TOPLEFT", frame.action.check, "TOPRIGHT", 5, 1)
  frame.action.text:SetWidth(W - 46)
  frame.action:SetScript("OnClick", function() ns.Fire("WaypointCurrent", true) end)
  UI.Tooltip(frame.action, "Next objective", "Click for a waypoint. Tick the box when it's done.")

  BuildMenu()

  if ns.char.hidden then frame:Hide() end
end

---------------------------------------------------------------------------
-- Banner: "you seem to be further along" or "undo the jump"
---------------------------------------------------------------------------
local function BannerContent()
  local D = ns.Detect
  if not D then return nil end
  local j = D.RecentJump()
  if j then
    return { icon = "Interface\\Buttons\\UI-RefreshButton",
      text = ("Skipped %d earlier step(s) to get here%s."):format(#j.ids,
        #(j.deferred or {}) > 0 and ("; " .. #j.deferred .. " class quest or mount step(s) stay on the reminder list") or ""),
      yes = "Undo", onYes = D.UndoJump, no = "OK", onNo = function() ns.char.lastJump = nil; ns.Fire("Refresh") end }
  end
  if ns.char.view then return nil end -- browsing: don't nag
  local i, step, reason = D.Suggestion()
  if i then
    return { icon = (step.kind ~= "class" and (ns.KIND_ICONS[step.kind] or ns.KIND_ICONS.zone)) or ns.KIND_ICONS.zone,
      text = reason .. " " .. ns.C("cur") .. "Jump to " .. (step.title or "?") .. "?|r",
      yes = "Go there", onYes = function() D.JumpTo(i) end, no = "Not now", onNo = function() D.Dismiss(step) end }
  end
end

local function LayoutBanner(b, y)
  local bn = frame.banner
  if not b then return y end
  bn.icon:SetTexture(b.icon); bn.text:SetText(b.text)
  bn.yes:SetText(b.yes); bn.no:SetText(b.no)
  bn.onYes, bn.onNo = b.onYes, b.onNo
  local h = math.max(44, bn.text:GetStringHeight() + 30)
  bn:SetHeight(h)
  bn:ClearAllPoints(); bn:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y)
  bn:Show()
  return y + h + 6
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local ALL_BODY
local PartyText
local function HideAll()
  ALL_BODY = ALL_BODY or { frame.crest, frame.ring, frame.title, frame.band, frame.pace, frame.partyLine, frame.bar,
    frame.rule, frame.banner, frame.now, frame.thenLabel, frame.heads, frame.sep, frame.after, frame.stepCount, frame.action }
  for _, w in ipairs(ALL_BODY) do w:Hide() end
  for _, t in ipairs(frame.corners) do t:Hide() end
  for _, r in ipairs(frame.trows) do r:Hide() end
end

-- "Party: Ann (same step) · Bob (2 steps behind)", class colored; nil when nobody shares.
PartyText = function()
  local list = ns.PartyStatus and ns.PartyStatus() or {}
  if #list == 0 then return nil end
  local parts = {}
  for _, m in ipairs(list) do
    local cc = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
    local name = cc and ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, m.name) or m.name
    parts[#parts + 1] = name .. " |cff9a9a9a(" .. m.where .. ")|r"
  end
  return "|cff808080Party:|r " .. table.concat(parts, "  |cff808080·|r  ")
end

local function Crest(size, x, y)
  frame.crest:SetSize(size, size)
  frame.crest:ClearAllPoints(); frame.crest:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
  UI.ClassIcon(frame.crest, ns.player.class)
  frame.crest:Show()
  if Flair() then
    local r, g, b = UI.Accent()
    frame.ring:SetVertexColor(r, g, b, 0.95)
    frame.ring:Show()
  end
end

-- What NOW shows for this step. Returns a table describing the card.
local function NowContent(step, idx, cur)
  local plan, now, near = ns.NowRow(step)
  if plan and now then
    local s = plan[now]
    local head, sub = Split(s)
    local id = s.quest and s.quest[2]
    local c = {
      s = s, i = now, plan = plan, near = near, head = head, sub = sub,
      icon = ns.ACT_ICONS[s.act] or ns.ACT_ICONS.note, count = ns.SubProgress(s),
      onDone = function() ns.MarkSub(step, s, true) end,
      item = id and s.act ~= "accept" and s.act ~= "turnin" and ns.QuestItem(id) or nil,
    }
    if id and s.act ~= "turnin" and not near and ns.SoloSkippable(id) then
      c.skip = function() ns.SkipQuest(step, id) end
    end
    local extra = HearthNote(s) or (s.act == "accept" and PartyNote(id) and (ns.C("info") .. PartyNote(id) .. ": ask them to share it|r"))
    if extra then c.sub = (c.sub and (c.sub .. "\n") or "") .. extra end
    if near then
      c.label = ns.C("cur") .. "NOW|r   " .. ns.C("good") .. ("READY · %d YD|r"):format(near.dist)
        .. (near.more > 0 and ("  |cff808080+" .. near.more .. " more here|r") or "")
      c.sub = (s.npc and (s.npc .. ". ") or "") .. "You're passing by, so hand it in now instead of coming back."
    end
    c.label = FlightLabel() or c.label
    return c
  end
  -- No plan to follow (class quests, dungeons, mounts) or a finished one: NOW is the step's next
  -- open quest, THEN the ones after it. Done marks the whole step.
  local state = ns.StepState(step)
  local c = {
    sub = step.text, quests = {},
    icon = ns.KIND_ICONS[step.kind] or ns.KIND_ICONS.quest,
    onDone = (not state) and function() ns.ToggleDone(step) end or nil,
  }
  if step.any then
    -- Alternatives (one per race or faction): the one in your log, else none of them by name.
    for _, q in ipairs(step.quests or {}) do
      if ns.IsQuestActive(q) then c.quests[1] = q; break end
    end
  else
    for _, q in ipairs(step.quests or {}) do
      if not ns.IsQuestDone(q) then c.quests[#c.quests + 1] = q end
    end
  end
  local q = c.quests[1]
  if q and not state then
    local name = type(q) == "table" and q[1] or q
    local id = type(q) == "table" and q[2] or nil
    c.head = (ns.IsQuestActive(q) and "Finish " or "Get ") .. Gold(name) .. ns.QuestTagText(id)
    c.item = id and ns.QuestItem(id) or nil
    table.remove(c.quests, 1)
  elseif plan and #plan > 0 or state == "done" then
    c.head, c.sub, c.quests = "All done here", nil, {}
  else
    c.head = step.title or step.zone or "?"
  end
  c.label = FlightLabel()
  return c
end

-- The next rows after NOW that are open and available (THEN).
local function ThenRows(step, c, max)
  local out = {}
  if not c.plan then return out end
  local _, first, _, missed, waiting = ns.PlanProgress(step)
  local i = c.near and first or (c.i + 1)
  while i and i <= #c.plan and #out < max do
    local s = c.plan[i]
    if i ~= c.i and not ns.SubDone(step, s) and not (missed and missed[i]) and not (waiting and waiting[i]) then
      out[#out + 1] = s
    end
    i = i + 1
  end
  return out
end

-- The heads-up below THEN: a quest log about to overflow, an unspent or missing talent, a class
-- quest or mount left open, a dungeon to get quests for, then an attunement step that fits here.
-- Only the first that applies.
local function HeadsUp(step)
  local p = ns.player
  local n, max, over = ns.LogPressure(step)
  if over then
    return { icon = "Interface\\Icons\\INV_Misc_Book_08",
      text = ns.C("warn") .. ("Quest log %d/%d:|r the next stops pick up %d more than fit"):format(n, max, over),
      button = "Clean up", onClick = function() ns.Fire("OpenGuide", "questlog") end,
      tipTitle = "Make room in your quest log",
      tipLines = { "The Quest Log tab lists quests the guide won't turn in and grey ones, with an Abandon button." } }
  end
  local L, plan, info, behind = ns.PendingTalent()
  local unspent = ns.UnspentTalentPoints()
  if plan and (unspent > 0 or behind) then
    local head = unspent > 0 and (ns.C("good") .. (unspent == 1 and "1 talent point:" or (unspent .. " talent points:")) .. "|r ")
                 or (ns.C("warn") .. "Missing talent:|r ")
    return { icon = info and info.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
      text = head .. ns.TalentText(plan) .. "  |cff808080(" .. (plan[3] or "") .. ")|r",
      button = "Talents", onClick = function() if ToggleTalentFrame then ToggleTalentFrame() end end,
      tipTitle = "Talent plan", tipLines = { "Click to open your talents. The next pick glows in the talent window." } }
  end
  local open = ns.StillOpen()
  if #open > 0 then
    local st = ns.route[open[1]]
    return { icon = ns.KIND_ICONS[st.kind] or ns.KIND_ICONS.quest,
      text = ns.C("warn") .. "Still open:|r " .. (st.title or "?") .. (#open > 1 and ("  |cff808080+" .. (#open - 1) .. " more|r") or ""),
      button = "View", onClick = function() ns.SetView(open[1]) end,
      tipTitle = "Still open", tipLines = { "A class quest or mount you've outleveled without doing. It no longer holds up the route. View it; Done or Skip there clears this." } }
  end
  local dst, ddone, dhave, dmissing = ns.DungeonPrep()
  if dst then
    local q = dmissing[1]
    local wp = ns.QuestStartWaypoint(q)
    local total = #ddone + #dhave + #dmissing
    return { icon = ns.KIND_ICONS.dungeon,
      text = ns.C("cur") .. (dst.title or "Dungeon") .. "|r fits now: " .. (#dhave + #ddone) .. "/" .. total
        .. " quests. Get " .. Gold(type(q) == "table" and q[1] or tostring(q)) .. (#dmissing > 1 and ("  |cff808080+" .. (#dmissing - 1) .. " more|r") or ""),
      button = wp and "Map" or "View",
      onClick = wp and function() ns.Fire("SetWaypoints", { id = dst.id .. ":prep", title = type(q) == "table" and q[1] or "", wp = { wp } }, true) end
        or function() for i, st in ipairs(ns.route) do if st == dst then ns.SetView(i) end end end,
      onRightClick = function() ns.char.prepHide = ns.char.prepHide or {}; ns.char.prepHide[dst.id] = true; ns.Fire("Refresh") end,
      tipTitle = (dst.title or "Dungeon") .. " quests",
      tipLines = { dst.text or "", "Pick them up before you go in. Right-click to stop reminding you about this dungeon." } }
  end
  local chain, astep, ai = ns.AttunementHint and ns.AttunementHint(step)
  if chain then
    local target = astep.wp and ns.AttuneTarget(chain, astep, ai) or nil
    return { icon = "Interface\\Icons\\INV_Misc_Key_14",
      text = ns.C("cur") .. chain.title .. ":|r " .. astep.quests[1][1]
        .. ((astep.kind == "dungeon" or astep.kind == "raid") and "  |cff808080(" .. astep.kind .. ")|r" or ""),
      button = target and "Map" or nil, onClick = target and function() ns.Fire("SetWaypoints", target, true) end or nil,
      tipTitle = chain.title .. " attunement",
      tipLines = { astep.text or "", "The Attunements tab in the full guide has the whole chain." } }
  end
end

-- The next required step after the one shown (for the footer's "Next: Darkshore").
local function AfterStep(idx)
  for i = idx + 1, #ns.route do
    local st = ns.route[i]
    if not st.optional and not ns.StepState(st) then return st end
  end
end

local function RefreshCompact(step, idx, cur, c, zf, banner)
  local y = 9
  Crest(18, 10, y)
  frame.close:Show(); frame.dots:Show()
  y = LayoutBanner(banner, y + 24)
  local text = (c.label and FlightLabel() and (FlightLabel() .. "\n") or "") .. c.head .. (c.count and ("  " .. UI.AccentHex() .. c.count .. "|r") or "")
  if c.near then text = text .. ("  " .. ns.C("good") .. "%d yd|r"):format(c.near.dist) end
  if idx ~= cur then text = text .. "  " .. ns.C("info") .. "(viewing)|r" end
  frame.action:ClearAllPoints()
  if banner then frame.action:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y)
  else frame.action:SetPoint("TOPLEFT", frame.crest, "TOPRIGHT", 6, 1) end
  frame.action.text:SetWidth(banner and (W - 46) or (W - 100))
  frame.action.text:SetText(text)
  if frame.action.text.SetMaxLines then frame.action.text:SetMaxLines(3) end
  frame.action.check.tex:SetTexture(UI.STATUS.todo)
  frame.action.check:SetShown(c.s ~= nil)
  local h = math.max(18, frame.action.text:GetStringHeight() + 4)
  frame.action:SetHeight(h)
  frame.action:Show()
  y = (banner and y or 10) + h + 8

  frame.bar:SetSize(W - 20, 3)
  frame.bar:SetMinMaxValues(0, 1); frame.bar:SetValue(zf)
  frame.bar.text:SetText("")
  frame.bar:ClearAllPoints(); frame.bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 6)
  frame.bar:Show()
  frame:SetHeight(math.max(y, 34) + 8)
  -- The item button sits just outside the compact tracker's right edge.
  if ns.QuestItemButton then ns.QuestItemButton(c.item, frame, 34, 2) end
end

local function Refresh()
  if not frame or not frame:IsShown() then return end
  local p = ns.player
  p.level = UnitLevel("player")
  HideAll()

  local cur = ns.CurrentIndex()
  local idx = ns.ViewIndex()
  local step = ns.route[idx]
  local compact = IsCompact()
  hearthShown = false
  local flair = Flair()

  if not step then
    frame.title:SetFontObject(UI.Font("GameFontNormalLarge"))
    frame.title:ClearAllPoints(); frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -12)
    frame.title:SetText("No route for this character yet")
    frame.title:Show()
    frame.band:ClearAllPoints(); frame.band:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -4)
    frame.band:SetText("The guide covers levels 1-60 for every race. Type /cguide sync, or open the full guide for talents, gear and professions.")
    frame.band:Show()
    frame:SetHeight(80)
    if ns.QuestItemButton then ns.QuestItemButton(nil) end
    return
  end

  -- Zone progress: plan rows done or passed by, else this step's quests.
  local qplan, _, pdone, missed = ns.PlanProgress(step)
  local zf
  if qplan and #qplan > 0 then
    zf = math.min(1, (pdone + ns.MissedCount(missed)) / #qplan)
  else
    local zd, zt = ns.ZoneStats(step)
    zf = (zd and zt and zt > 0) and (zd / zt) or 0
  end
  if ns.StepState(step) == "done" then zf = 1 end

  local c = NowContent(step, idx, cur)
  local banner = BannerContent()

  -- Class watermark in NOW.
  local mark = CLASS_MARK[p.class]
  frame.now.mark:SetShown(flair and mark ~= nil)
  if flair and mark then
    local r, g, b = UI.Accent()
    frame.now.mark:SetTexture("Interface\\Icons\\" .. mark)
    frame.now.mark:SetDesaturated(true)
    frame.now.mark:SetVertexColor(r, g, b, 0.12)
  end

  if compact then RefreshCompact(step, idx, cur, c, zf, banner); return end

  for _, t in ipairs(frame.corners) do t:SetShown(flair) end
  frame.close:Show(); frame.dots:Show()

  -- Header.
  Crest(24, 10, 10)
  frame.title:SetFontObject(UI.Font("GameFontNormalLarge"))
  frame.title:SetWidth(W - 100)
  frame.title:ClearAllPoints(); frame.title:SetPoint("TOPLEFT", frame.crest, "TOPRIGHT", 8, 1)
  frame.title:SetText(step.title or step.zone or "?")
  frame.title:Show()
  local state = ns.StepState(step)
  local status = idx ~= cur and ("  " .. ns.C("info") .. "viewing|r") or ""
  if state == "skipped" then status = status .. "  " .. ns.C("skip") .. "skipped|r"
  elseif state == "behind" then status = status .. "  " .. ns.C("warn") .. "still open|r"
  elseif state == "outleveled" then status = status .. "  |cff808080outleveled|r" end
  if step.optional then status = status .. "  " .. ns.C("info") .. "optional|r" end
  frame.band:ClearAllPoints(); frame.band:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -2)
  if frame.band.SetMaxLines then frame.band:SetMaxLines(2) end
  frame.band:SetText(ns.BandText(step) .. "  |cff808080·|r  " .. ProgressWords(zf) .. status)
  frame.band:Show()

  local y = math.max(44, 10 + frame.title:GetStringHeight() + 2 + frame.band:GetStringHeight() + 4)
  local paceText = idx == cur and ns.PaceText and ns.PaceText(step)
  if paceText then
    frame.pace:ClearAllPoints(); frame.pace:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
    frame.pace:SetText(paceText)
    frame.pace:Show()
    y = y + frame.pace:GetStringHeight() + 4
  end
  local partyText = PartyText()
  if partyText then
    frame.partyLine:ClearAllPoints(); frame.partyLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
    frame.partyLine:SetText(partyText)
    frame.partyLine:Show()
    y = y + frame.partyLine:GetStringHeight() + 4
  end
  frame.bar:SetSize(W - 20, 4)
  frame.bar:SetMinMaxValues(0, 1); frame.bar:SetValue(zf)
  frame.bar.text:SetText("")
  frame.bar:ClearAllPoints(); frame.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y)
  frame.bar:Show()
  y = y + 4 + 6
  if flair then
    frame.rule:Paint()
    frame.rule:ClearAllPoints(); frame.rule:SetPoint("TOP", frame, "TOP", 0, -y)
    frame.rule:Show()
    y = y + 11
  else
    y = y + 2
  end

  y = LayoutBanner(banner, y)

  -- NOW card.
  local now = frame.now
  now.label:SetText(c.label or (ns.C("cur") .. "NOW|r"))
  now.icon:SetShown(c.icon ~= nil)
  if c.icon then now.icon:SetTexture(c.icon) end
  now.head:ClearAllPoints()
  if c.icon then now.head:SetPoint("TOPLEFT", now.icon, "TOPRIGHT", 6, 1) else now.head:SetPoint("TOPLEFT", 12, -23) end
  now.head:SetText(c.head or "")
  now.sub:SetText(c.sub or "")
  now.sub:SetShown(c.sub ~= nil and c.sub ~= "")
  now.count:SetText(c.count and (UI.AccentHex() .. c.count .. "|r") or "")
  now.count:SetShown(c.count ~= nil)
  local cw = c.count and (now.count:GetStringWidth() + 14) or 0
  now.head:SetWidth(W - 78 - math.max(34, cw)); now.sub:SetWidth(W - 112)
  local textH = now.head:GetStringHeight() + ((c.sub and c.sub ~= "") and (now.sub:GetStringHeight() + 3) or 0)
  local by = 24 + textH + 8
  now.onDone, now.whole, now.onSkip = c.onDone, c.s == nil, c.skip
  now.done:Hide(); now.map:Hide(); now.later:Hide(); now.skip:Hide()
  local hasMap = (c.s and ns.SubWaypoints(c.s)) or (not c.s and step.wp)
  if c.near then
    now.map:ClearAllPoints(); now.map:SetPoint("TOPLEFT", 12, -by); now.map:Show()
    now.later:ClearAllPoints(); now.later:SetPoint("LEFT", now.map, "RIGHT", 4, 0); now.later:Show()
  else
    local anchor
    if c.onDone then
      now.done:ClearAllPoints(); now.done:SetPoint("TOPLEFT", 12, -by); now.done:Show(); anchor = now.done
    end
    if hasMap then
      now.map:ClearAllPoints()
      if anchor then now.map:SetPoint("LEFT", anchor, "RIGHT", 4, 0) else now.map:SetPoint("TOPLEFT", 12, -by) end
      now.map:Show(); anchor = now.map
    end
    if c.skip then
      now.skip:ClearAllPoints()
      if anchor then now.skip:SetPoint("LEFT", anchor, "RIGHT", 4, 0) else now.skip:SetPoint("TOPLEFT", 12, -by) end
      now.skip:Show(); anchor = now.skip
    end
    if not anchor then by = by - 24 end
  end
  local nowH = by + 20 + 10
  -- Room for the quest item button in the bottom-right corner.
  if c.item then nowH = math.max(nowH, 24 + 30 + 10) end
  now:SetHeight(nowH)
  now:ClearAllPoints(); now:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y)
  now:Show()
  if ns.QuestItemButton then ns.QuestItemButton(c.item, now, -8, 8) end
  y = y + nowH + 8

  -- THEN.
  local rows = ThenRows(step, c, 2)
  local checklist = (not c.s) and c.quests and #c.quests > 0 and c.quests or nil
  if #rows > 0 or checklist then
    frame.thenLabel:SetText("|cff808080" .. (c.near and "THEN, BACK ON THE PLAN" or "THEN") .. "|r")
    frame.thenLabel:ClearAllPoints(); frame.thenLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
    frame.thenLabel:Show()
    y = y + 15
    local n = 0
    if #rows > 0 then
      for _, s in ipairs(rows) do
        n = n + 1
        local r = ThenRow(n)
        r.s, r.label = s, nil
        r.box:Show(); r.box:EnableMouse(true)
        r.box.tex:SetTexture(UI.STATUS.todo)
        local head, sub = Split(s)
        local prog = ns.SubProgress(s)
        local pn = s.act == "accept" and s.quest and PartyNote(s.quest[2])
        if pn then head = head .. "  " .. ns.C("info") .. "(" .. pn .. ")|r" end
        r.text:SetText("|cffdddddd" .. head .. "|r" .. (prog and ("  |cffaaaaaa(" .. prog .. ")|r") or "")
          .. (sub and ("\n|cff8a8a8a" .. sub .. "|r") or ""))
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
        r:SetHeight(math.max(16, r.text:GetStringHeight() + 4))
        r:Show()
        y = y + r:GetHeight() + 2
      end
    else
      for _, q in ipairs(checklist) do
        if n >= 3 then break end
        n = n + 1
        local name = type(q) == "table" and q[1] or q
        local r = ThenRow(n)
        r.s, r.label = nil, name
        r.box:Show(); r.box:EnableMouse(false)
        if ns.IsQuestDone(q) then r.box.tex:SetTexture(UI.STATUS.done); r.text:SetText(ns.C("good") .. name .. "|r")
        elseif ns.IsQuestActive(q) then r.box.tex:SetTexture(UI.STATUS.current); r.text:SetText(name .. "  |cff808080(in your log)|r")
        else r.box.tex:SetTexture(UI.STATUS.todo); r.text:SetText("|cffaaaaaa" .. name .. "|r") end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
        r:SetHeight(16)
        r:Show()
        y = y + 17
      end
    end
    y = y + 6
  end

  -- One heads-up (the banner above NOW takes the slot when it shows).
  local hu = not banner and HeadsUp(step)
  if hu then
    local h = frame.heads
    h.icon:SetTexture(hu.icon)
    h.text:SetText(hu.text)
    h.onClick, h.onRightClick, h.tipTitle, h.tipLines = hu.onClick, hu.onRightClick, hu.tipTitle, hu.tipLines
    h.btn:SetShown(hu.button ~= nil)
    if hu.button then h.btn:SetText(hu.button) end
    h.text:SetWidth(hu.button and (W - 110) or (W - 46))
    h:SetHeight(math.max(22, h.text:GetStringHeight() + 6))
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y)
    h:Show()
    y = y + h:GetHeight() + 6
  end

  -- Footer.
  frame.sep:ClearAllPoints()
  frame.sep:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y); frame.sep:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -y)
  frame.sep:Show()
  y = y + 6
  local after = frame.after
  if idx ~= cur then
    after.back = true
    after.text:SetText(ns.C("cur") .. "‹ Back to the current step|r")
  else
    after.back = nil
    local nxt = AfterStep(idx)
    after.text:SetText(nxt and ("|cff9a9a9aNext:|r " .. (nxt.title or "?")
      .. "  |cff808080· Lv " .. (nxt.min or "?") .. "|r") or "|cff9a9a9aLast step of the route|r")
  end
  local afterH = math.max(16, math.ceil(after.text:GetStringHeight() or 0))
  after:SetHeight(afterH)
  after:ClearAllPoints(); after:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
  after:Show()
  local done, total = ns.Progress()
  frame.stepCount:SetText(("Step %d of %d"):format(math.min(done + 1, math.max(total, 1)), total))
  frame.stepCount:ClearAllPoints(); frame.stepCount:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -y)
  frame.stepCount:Show()
  y = y + afterH + 2

  frame:SetHeight(y + 6)
end

---------------------------------------------------------------------------
-- Context: instances, combat, mouseover
---------------------------------------------------------------------------
local inCombat = false
local function ApplyContext()
  if not frame then return end
  local db = ns.db
  local itype = IsInInstance and select(2, IsInInstance())
  local wasCompact = context.compact
  context.hidden = db.instanceHide and (itype == "raid" or itype == "pvp" or itype == "arena") or false
  context.compact = db.instanceHide and itype == "party" or false
  if context.hidden and not context.override then frame:Hide()
  elseif not ns.char.hidden and not frame:IsShown() then frame:Show(); Refresh() end
  if wasCompact ~= context.compact then Refresh() end
  local alpha = 1
  if inCombat and db.combatFade then alpha = 0.35
  elseif db.mouseoverFade and not (frame.IsMouseOver and frame:IsMouseOver()) then alpha = 0.4 end
  frame:SetAlpha(alpha)
end

local ctx = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
  pcall(ctx.RegisterEvent, ctx, e)
end
ctx:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_REGEN_DISABLED" then inCombat = true elseif e == "PLAYER_REGEN_ENABLED" then inCombat = false
  else context.override = false end
  if ns.db then ApplyContext() end
end)
-- Mouseover fade needs polling; only runs while that option is on.
local acc = 0
ctx:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < 0.2 then return end
  acc = 0
  if frame and ns.db and ns.db.mouseoverFade and frame:IsShown() then ApplyContext() end
end)

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
ns.On("Login", function() Create(); Refresh(); ApplyContext() end)
ns.On("Refresh", function()
  Refresh()
  -- Keep the menu open across refreshes (quest log updates come often); close it only when
  -- the step it was opened for is no longer the one shown.
  local menu = frame and frame.menu
  if menu and menu:IsShown() then
    local step = ns.route[ns.ViewIndex()]
    if frame:IsShown() and step and step.id == menu.stepID then OpenMenu(true) else menu:Hide() end
  end
end)
-- The distance on a nearby turn-in updates as you walk, without a full refresh.
ns.On("NearbyMoved", function(dist)
  if not (frame and frame:IsShown()) then return end
  local _, _, near = ns.NowRow(ns.route[ns.ViewIndex()])
  if near and IsCompact() then Refresh()
  elseif near then
    frame.now.label:SetText(ns.C("cur") .. "NOW|r   " .. ns.C("good") .. ("READY · %d YD|r"):format(dist)
      .. (near.more > 0 and ("  |cff808080+" .. near.more .. " more here|r") or ""))
  end
end)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(30, function() if hearthShown and frame and frame:IsShown() then Refresh() end end)
end

-- The flight countdown ticks without a full refresh.
ns.On("FlightTick", function()
  if not (frame and frame:IsShown()) then return end
  local label = FlightLabel()
  if not label then return end
  if IsCompact() then Refresh() else frame.now.label:SetText(label) end
end)
ns.On("ToggleTracker", function(forceShow)
  if not frame then return end
  if frame:IsShown() and not forceShow then frame:Hide(); ns.char.hidden = true
  else
    if context.hidden then context.override = true end
    frame:Show(); ns.char.hidden = nil; ns.char.view = nil; Refresh()
  end
end)
ns.On("ToggleCompact", function()
  -- In a dungeon the tracker is compact by context; the first press expands it for this zone.
  if context.compact then
    if IsCompact() then ns.db.compact = false; context.override = true else context.override = false end
  else
    ns.db.compact = not ns.db.compact
  end
  if frame and not frame:IsShown() and not context.hidden then frame:Show(); ns.char.hidden = nil end
  Refresh()
end)
ns.On("ResetPosition", function() if frame then ApplyPos() end end)
ns.On("SettingsChanged", function()
  if not frame then return end
  frame:SetScale(ns.db.scale or 1)
  UI.Style(frame, ns.db.bgAlpha)
  UI.ApplyFontScale()
  UI.Restyle()
  Refresh()
  ApplyContext()
end)
