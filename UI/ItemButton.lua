-- Coffey's Leveling Guide quest item button: the item the current objective needs, one click (or
-- a key binding) away, on the tracker's NOW card.
--
-- Using an item takes a secure button, and secure buttons can't be shown, hidden, moved or
-- changed during combat. So the button is parented to UIParent (never anchored to the tracker,
-- which would lock the tracker in combat too) and placed over the NOW card from the tracker's
-- screen position. Changes asked for in combat wait until it ends.
local ADDON, ns = ...
local UI = ns.UI

local SIZE = 30
local btn
local want = { item = nil, region = nil, x = 0, y = 0 } -- what the tracker asked for last
local dirty = false

local function Locked() return InCombatLockdown and InCombatLockdown() end

local function Create()
  btn = CreateFrame("Button", "CoffeyGuideItemButton", UIParent, "SecureActionButtonTemplate")
  btn:SetSize(SIZE, SIZE)
  btn:SetFrameStrata("MEDIUM")
  btn:SetClampedToScreen(true)
  btn:RegisterForClicks("AnyUp", "AnyDown")
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetAllPoints()
  btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  btn.border = UI.IconBorder and UI.IconBorder(btn.icon)
  btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
  local ok, cd = pcall(CreateFrame, "Cooldown", nil, btn, "CooldownFrameTemplate")
  if ok and cd then cd:SetAllPoints(); btn.cooldown = cd end
  btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  btn.count:SetPoint("BOTTOMRIGHT", -1, 2)
  btn.key = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
  btn.key:SetPoint("TOPRIGHT", -1, -2)
  btn:SetScript("OnEnter", function(self)
    if not (self.item and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) else GameTooltip:SetHyperlink("item:" .. self.item) end
    GameTooltip:AddLine("Click to use it for this objective.", 0.5, 0.8, 1, true)
    GameTooltip:AddLine("Key binding: Options > Keybindings > AddOns > Use the quest item.", 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  btn:Hide()
end

local function Cooldown()
  if not (btn and btn.cooldown and btn.item) then return end
  local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  local start, dur, enabled = 0, 0, 0
  if f then start, dur, enabled = f(btn.item) end
  if start and dur and dur > 1.5 and enabled ~= 0 then btn.cooldown:SetCooldown(start, dur)
  else btn.cooldown:SetCooldown(0, 0) end
end

local function Charges()
  if not (btn and btn.item) then return end
  local n = ns.ItemCount(btn.item)
  btn.count:SetText(n > 1 and n or "")
end

local function KeyText()
  local key = GetBindingKey and GetBindingKey("CLICK CoffeyGuideItemButton:LeftButton")
  if key and GetBindingText then key = GetBindingText(key, true) or key end
  btn.key:SetText(key or "")
end

-- Put the button where the tracker asked, with the item it asked for. Out of combat only.
local function Apply()
  if not btn then return end
  if Locked() then dirty = true; return end
  dirty = false
  local item, region = want.item, want.region
  local right, bottom = region and region.GetRight and region:GetRight(), region and region.GetBottom and region:GetBottom()
  if not (item and region and region:IsVisible() and right and bottom) then
    btn:Hide()
    btn.item = nil
    btn:SetAttribute("type1", nil); btn:SetAttribute("item1", nil)
    return
  end
  -- Same scale as the tracker, so the region's coordinates are the button's own.
  local fs, us = region:GetEffectiveScale(), UIParent:GetEffectiveScale()
  if fs and us and us > 0 then btn:SetScale(fs / us) end
  -- Draw above the tracker and its NOW card (same strata, higher level), so it isn't tinted
  -- or covered and clicks reach it rather than starting a tracker drag.
  if region.GetFrameStrata then btn:SetFrameStrata(region:GetFrameStrata()) end
  if region.GetFrameLevel then btn:SetFrameLevel((region:GetFrameLevel() or 1) + 10) end
  btn:ClearAllPoints()
  btn:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", right + want.x, bottom + want.y)
  if btn.item ~= item then
    btn.item = item
    btn:SetAttribute("type1", "item")
    btn:SetAttribute("item1", "item:" .. item)
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or (GetItemIcon and GetItemIcon(item))
    btn.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  end
  Charges(); Cooldown(); KeyText()
  btn:Show()
end

-- The tracker's request: show item over the bottom-right corner of region (offset x, y), or hide
-- the button (item nil). Placement waits a frame for the tracker's layout to settle.
function ns.QuestItemButton(item, region, x, y)
  if ns.db and ns.db.itemButton == false then item = nil end
  if not btn then
    -- Normally made at login; a request before then (or in combat) waits for it.
    want.item, want.region, want.x, want.y = item, region, x or 0, y or 0
    if not item or Locked() then dirty = item ~= nil; return end
    Create()
  end
  -- Always re-place: the NOW card moves when the tracker's layout above it changes.
  want.item, want.region, want.x, want.y = item, region, x or 0, y or 0
  if C_Timer and C_Timer.After then C_Timer.After(0, Apply) else Apply() end
end

-- After the tracker moves (dragged, scaled) the button follows on the next refresh.
function ns.QuestItemButtonMoved()
  if btn and btn:IsShown() and C_Timer and C_Timer.After then C_Timer.After(0, Apply) end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN",
                     "UPDATE_BINDINGS" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ns.PerfFrame("ItemButton", ev)
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then
    if not btn and not Locked() then Create(); if dirty then Apply() end end
  elseif e == "PLAYER_REGEN_ENABLED" then
    if not btn then Create() end
    if dirty then Apply() end
  elseif e == "BAG_UPDATE_DELAYED" then Charges()
  elseif e == "BAG_UPDATE_COOLDOWN" then Cooldown()
  elseif e == "UPDATE_BINDINGS" then if btn then KeyText() end end
end)
