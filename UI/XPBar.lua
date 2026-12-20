-- Coffey's Leveling Guide turn-in XP: a gold band on the XP bar for the XP your ready-to-hand-in
-- quests will give, beside the game's own rested band, and a line in the bar's tooltip. Quest XP
-- comes from the guide's quest data (quests on your route), scaled for your level.
local ADDON, ns = ...

local X = {}
ns.XPBar = X

local band
local hooked = {}

-- The experience bar: the classic one, or in the modern interface the status-tracking bar that
-- is the XP bar (it has the rested tick), in the main or secondary container. Returns the frame
-- to hover and the bar to measure.
local XP_INDEX = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum and StatusTrackingBarInfo.BarsEnum.Experience or 4
local function Bar()
  if MainMenuExpBar then return MainMenuExpBar, MainMenuExpBar end
  for _, c in ipairs({ MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer }) do
    if c and type(c.bars) == "table" then
      for key, b in pairs(c.bars) do
        if type(b) == "table" and (key == XP_INDEX or b.barIndex == XP_INDEX or rawget(b, "ExhaustionTick")) then
          local sb = rawget(b, "StatusBar") or b
          if b.IsShown and b:IsShown() then return b, sb end
        end
      end
    end
  end
end

local function XP() return UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0 end

-- Where the band starts and ends on the bar (0-1), and whether the turn-ins level you up.
function X.Span()
  local ready = ns.ReadyXP()
  local xp, max = XP()
  if ready <= 0 or max <= 0 then return nil end
  local from = xp / max
  local to = (xp + ready) / max
  return from, math.min(1, to), to >= 1, ready
end

local function Create(bar)
  band = CreateFrame("Frame", nil, bar)
  band:SetAllPoints(bar)
  band:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 1) + 1)
  band.tex = band:CreateTexture(nil, "ARTWORK")
  band.tex:SetColorTexture(1, 0.78, 0.2, 0.55)
  band.edge = band:CreateTexture(nil, "OVERLAY")
  band.edge:SetColorTexture(1, 0.9, 0.4, 0.9)
  band.edge:SetWidth(1)
  band:Hide()
end

local function Tooltip(self)
  if not (ns.db and ns.db.turninXP ~= false and GameTooltip and GameTooltip:IsShown()) then return end
  local ready, n, unknown = ns.ReadyXP()
  if n == 0 and unknown == 0 then return end
  local xp, max = XP()
  local line = ("Ready to hand in: %d quest%s, %s XP"):format(n, n == 1 and "" or "s", ns.Thousands and ns.Thousands(ready) or ready)
  if max > 0 and ready > 0 then
    line = line .. ((xp + ready >= max) and "  (levels you up)" or ("  (to %d%%)"):format(math.floor((xp + ready) / max * 100)))
  end
  GameTooltip:AddLine(line, 1, 0.82, 0)
  if unknown > 0 then GameTooltip:AddLine(("+%d not on the guide's route (XP not known)"):format(unknown), 0.6, 0.6, 0.6) end
  GameTooltip:Show()
end

function X.Update()
  local hover, bar = Bar()
  if not bar then if band then band:Hide() end return end
  if not band then Create(bar) end
  -- The XP bar can move between containers (or come back after max-level bars): follow it.
  if band:GetParent() ~= bar then
    band:SetParent(bar); band:SetAllPoints(bar)
    band:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 1) + 1)
  end
  if not hooked[hover] and hover.HookScript then
    hooked[hover] = true
    hover:HookScript("OnEnter", function(self) if C_Timer and C_Timer.After then C_Timer.After(0, function() Tooltip(self) end) else Tooltip(self) end end)
  end
  local from, to, levels = nil, nil, nil
  if ns.db and ns.db.turninXP ~= false then from, to, levels = X.Span() end
  if not from or to <= from then band:Hide(); return end
  local w = bar.GetWidth and bar:GetWidth() or 0
  band.tex:ClearAllPoints()
  band.tex:SetPoint("TOPLEFT", bar, "TOPLEFT", w * from, 0)
  band.tex:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", w * from, 0)
  band.tex:SetWidth(math.max(1, w * (to - from)))
  band.edge:ClearAllPoints()
  band.edge:SetPoint("TOPLEFT", bar, "TOPLEFT", w * to - 1, 0)
  band.edge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", w * to - 1, 0)
  band.edge:SetShown(not levels)
  band:Show()
end

function X.Shown() return band and band:IsShown() or false end

local pending = false
local function Soon()
  if pending then return end
  pending = true
  local function run() pending = false; X.Update() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "UPDATE_FACTION" }) do pcall(ev.RegisterEvent, ev, e) end
ns.PerfFrame("XPBar", ev)
ev:SetScript("OnEvent", function() if ns.db then Soon() end end)
ns.On("Login", Soon)
ns.On("SettingsChanged", Soon)
