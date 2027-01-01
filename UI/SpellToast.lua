-- Coffey's Leveling Guide new-spell toast: when a spell you just learned goes on your action bar
-- (SpellRanks.lua), a small card at the top of the screen shows it, and its button glows until
-- you first cast it, the way the modern client points at new abilities.
local ADDON, ns = ...
local UI = ns.UI

local T = {}
ns.SpellToast = T

local SHOW_FOR = 6      -- seconds the toast stays
local GLOW_FOR = 300    -- seconds a button glows if you never cast the spell

local toast
local glows = {}        -- spell name -> { frame, slot, until }

local function SpellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function SpellIcon(id)
  if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
  if GetSpellTexture then return GetSpellTexture(id) end
end

---------------------------------------------------------------------------
-- The button an action slot is on: Blizzard's bars, then Bartender's.
---------------------------------------------------------------------------
local BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton",
               "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }

local function ActionOf(b)
  local a = rawget and rawget(b, "action") or b.action
  if not a and b.GetAttribute then a = b:GetAttribute("action") end
  return a or b._state_action
end

function T.ButtonFor(slot)
  for _, prefix in ipairs(BARS) do
    for i = 1, 12 do
      local b = _G[prefix .. i]
      if b and ActionOf(b) == slot and b.IsVisible and b:IsVisible() then return b end
    end
  end
  for i = 1, 180 do
    local b = _G["BT4Button" .. i]
    if b and ActionOf(b) == slot and b.IsVisible and b:IsVisible() then return b end
  end
end

---------------------------------------------------------------------------
-- Glow: our own overlay frame on the button (the button itself is never changed).
---------------------------------------------------------------------------
local function NewGlow()
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(56, 56)
  local t = f:CreateTexture(nil, "OVERLAY")
  t:SetAllPoints()
  t:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  t:SetBlendMode("ADD")
  t:SetVertexColor(1, 0.82, 0)
  local ag = f:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1); a:SetToAlpha(0.2); a:SetDuration(0.7)
  f.ag = ag
  f:Hide()
  return f
end

local pool = {}
local function Unglow(name)
  local g = glows[name]
  if not g then return end
  glows[name] = nil
  g.frame:Hide()
  if g.frame.ag then g.frame.ag:Stop() end
  pool[#pool + 1] = g.frame
end

function T.Glow(name, slot)
  local b = T.ButtonFor(slot)
  if not b then return false end
  Unglow(name)
  local f = table.remove(pool) or NewGlow()
  f:SetParent(b)
  f:ClearAllPoints()
  f:SetPoint("CENTER", b, "CENTER")
  local w = b.GetWidth and b:GetWidth() or 36
  f:SetSize(w * 1.6, w * 1.6)
  f:SetFrameLevel((b.GetFrameLevel and b:GetFrameLevel() or 1) + 5)
  f:Show()
  if f.ag then f.ag:Play() end
  glows[name] = { frame = f, slot = slot, untilT = (GetTime and GetTime() or 0) + GLOW_FOR }
  return true
end

function T.Glowing(name) return glows[name] ~= nil end

---------------------------------------------------------------------------
-- Toast
---------------------------------------------------------------------------
local function CreateToast()
  toast = UI.Panel("CoffeyGuideSpellToast", UIParent, 280, 54)
  UI.Frame(toast, { u = 0.2 })
  toast:SetPoint("TOP", UIParent, "TOP", 0, -150)
  toast:SetFrameStrata("HIGH")
  toast.icon = UI.Icon(toast, 36, "Interface\\Icons\\INV_Misc_QuestionMark")
  toast.icon:SetPoint("LEFT", 10, 0)
  toast.title = UI.Text(toast, "GameFontNormal")
  toast.title:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, -1)
  toast.title:SetPoint("RIGHT", -10, 0)
  toast.sub = UI.Text(toast, "GameFontHighlightSmall")
  toast.sub:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -3)
  toast.sub:SetPoint("RIGHT", -10, 0)
  UI.FadeIn(toast, 10)
  toast:EnableMouse(true)
  toast:SetScript("OnMouseUp", function(self) self:Hide() end)
  toast:Hide()
end

function T.Show(spots)
  if not toast then CreateToast() end
  local names = {}
  for _, s in ipairs(spots) do names[#names + 1] = s.name end
  toast.icon:SetTexture(SpellIcon(spots[1].id) or "Interface\\Icons\\INV_Misc_QuestionMark")
  toast.title:SetText(#names == 1 and names[1] or ("New spells: " .. table.concat(names, ", ")))
  toast.sub:SetText(#names == 1 and "New spell, now on your action bar" or "Now on your action bars")
  local h = 30 + (toast.title.GetStringHeight and toast.title:GetStringHeight() or 14) + 10
  toast:SetHeight(math.max(54, h))
  toast:Show()
  toast.shownAt = GetTime and GetTime() or 0
  local at = toast.shownAt
  if C_Timer and C_Timer.After then
    C_Timer.After(SHOW_FOR, function() if toast.shownAt == at then toast:Hide() end end)
  end
end

function T.Shown() return toast and toast:IsShown() or false end

ns.On("SpellsPlaced", function(spots)
  if not (ns.db and ns.db.spellToast ~= false and spots and spots[1]) then return end
  T.Show(spots)
  for _, s in ipairs(spots) do T.Glow(s.name, s.slot) end
end)

---------------------------------------------------------------------------
-- Glows end when you cast the spell, move it, or after a while.
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("SpellToast", ev)
ev:SetScript("OnEvent", function(_, event, a, _, c)
  if not next(glows) then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a ~= "player" then return end
    local name = c and SpellName(c)
    if name then Unglow(name) end
  elseif event == "ACTIONBAR_SLOT_CHANGED" then
    -- The game also says so for the placement itself: only a spell that moved away ends it.
    for name, g in pairs(glows) do
      if g.slot == a then
        local kind, id
        if GetActionInfo then kind, id = GetActionInfo(a) end
        if not (kind == "spell" and id and SpellName(id) == name) then Unglow(name) end
      end
    end
  else
    -- Paged or changed stance: follow the slot to the button that shows it now. Hidden for a
    -- moment (a vehicle, a page change): the glow hides with its button and stays.
    for name, g in pairs(glows) do
      local b = T.ButtonFor(g.slot)
      if not b then
        g.frame:Hide() -- its button shows another slot now (a stance bar, a vehicle)
      elseif b ~= g.frame:GetParent() then
        local untilT = g.untilT
        if T.Glow(name, g.slot) then glows[name].untilT = untilT end
      elseif not g.frame:IsShown() then
        g.frame:Show(); if g.frame.ag then g.frame.ag:Play() end
      end
    end
  end
  local now = GetTime and GetTime() or 0
  for name, g in pairs(glows) do if now > g.untilT then Unglow(name) end end
end)

ns.On("SettingsChanged", function()
  if ns.db and ns.db.spellToast == false then
    for name in pairs(glows) do Unglow(name) end
    if toast then toast:Hide() end
  end
end)

-- For tests.
function T._unglow(name) Unglow(name) end
