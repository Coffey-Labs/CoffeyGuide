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
-- Tracker style: ornate (the theme art), simple (class-color brackets) or plain.
local function Flair() return ns.Theme.Style() ~= "plain" end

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
local function Split(s, isNow)
  local name = s.quest and s.quest[1]
  local tag = s.quest and s.act ~= "turnin" and ns.QuestTagText(s.quest[2]) or ""
  if (s.act == "accept" or s.act == "turnin") and name then
    local head = (s.act == "accept" and "Accept " or "Turn in ") .. Gold(name) .. tag
    local who = s.npc and ((s.act == "accept" and "From " or "At ") .. s.npc) or nil
    if s.act == "turnin" then
      if not isNow and ns.TurninReady(s) then head = head .. "  " .. ns.C("good") .. "ready|r" end
      -- The zone, when it's not the one you're in ("At Orgnil Soulscar, Orgrimmar").
      local wps = ns.SubWaypoints(s)
      local _, _, zone = ns.WaypointDirection(wps and wps[1])
      if zone then who = (who and (who .. ", ") or "In ") .. zone end
    end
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

-- NOW's label for a turn-in. A nearby one: READY and how close. One the plan has reached: READY
-- and which way to go when the quest log says it's complete, a warning when it says it isn't.
local SHORT = { north = "N", northwest = "NW", west = "W", southwest = "SW", south = "S", southeast = "SE", east = "E", northeast = "NE" }
local function TurninLabel(s, near)
  if near then
    return ns.C("cur") .. "NOW|r   " .. ns.C("good") .. ("READY · %d YD|r"):format(near.dist)
      .. (near.more > 0 and ("  |cff808080+" .. near.more .. " more here|r") or "")
  end
  local ready = ns.TurninReady(s)
  if ready == nil then return nil end
  if not ready then return ns.C("cur") .. "NOW|r   " .. ns.C("warn") .. "NOT FINISHED YET|r" end
  local wps = ns.SubWaypoints(s)
  local dist, word = ns.WaypointDirection(wps and wps[1])
  return ns.C("cur") .. "NOW|r   " .. ns.C("good") .. "READY TO TURN IN"
    .. (dist and (dist < 15 and " · HERE" or (" · %d YD %s"):format(dist, SHORT[word] or "")) or "") .. "|r"
end

local function FlightLabel()
  local to, left, estimate
  if ns.Flight then to, left, estimate = ns.Flight.Active() end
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
  function rule:Paint(color)
    local r, g, b = UI.Accent()
    if color then r, g, b = color[1], color[2], color[3] end
    UI.Gradient(self.left, "HORIZONTAL", { r, g, b, 0 }, { r, g, b, 0.8 })
    UI.Gradient(self.right, "HORIZONTAL", { r, g, b, 0.8 }, { r, g, b, 0 })
  end
  frame.rule = rule
  -- Crest ring: a class-colored disc just behind the round class icon.
  frame.ring = frame:CreateTexture(nil, "BORDER")
  frame.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
end

---------------------------------------------------------------------------
-- Ornate style: the look's corners, top ornament, crest, watermark, glow and motion.
-- The art is in Art\Themes (built by tools/themes); ns.Theme picks the look.
---------------------------------------------------------------------------
local Theme = ns.Theme
local orn -- the ornate pieces, built with the tracker
-- Corner art covers -2..46 of a 44-unit grid whose origin sits 3px outside the frame corner.
local CORNERS = {
  { "TOPLEFT", -1, 1, 0, 1, 0, 1 }, { "TOPRIGHT", 1, 1, 1, 0, 0, 1 },
  { "BOTTOMLEFT", -1, -1, 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, -1, 1, 0, 1, 0 },
}
-- Particles: texture, size, where they start (fraction from the top), and blend.
local FX = {
  rise = { tex = "fx_dot", w = 8, h = 8, top = 1.0 }, mote = { tex = "fx_dot", w = 10, h = 10, top = 0.78 },
  wisp = { tex = "fx_dot", w = 14, h = 14, top = 0.92 }, rune = { tex = "fx_rune", w = 9, h = 9, top = 0.96 },
  glint = { tex = "fx_dot", w = 10, h = 10 }, fall = { tex = "fx_dot", w = 7, h = 7, top = 0 },
  spark = { tex = "fx_streak", w = 26, h = 6, top = 0.88 }, leaf = { tex = "fx_leaf", w = 10, h = 6, top = 0 },
}
local FX_COUNT = { full = 10, calm = 4, off = 0 }

-- Soft glow along the inside of each edge of `anchor` (default: parent), drawn on `parent`.
-- The fade is in the texture (glow_edge), turned for each edge, so a pulse animating the
-- alpha can't flatten it.
local EDGE_COORDS = {
  left = { 0, 0, 0, 1, 1, 0, 1, 1 }, right = { 1, 0, 1, 1, 0, 0, 0, 1 },
  top = { 0, 0, 1, 0, 0, 1, 1, 1 }, bottom = { 1, 0, 0, 0, 1, 1, 0, 1 },
}
local function EdgeGlow(parent, layer, sub, depth, anchor)
  local a = anchor or parent
  local e = { parent = parent, depth = depth }
  for k, tc in pairs(EDGE_COORDS) do
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(ns.Theme.ART .. "glow_edge")
    t:SetTexCoord(unpack(tc))
    e[k] = t
  end
  e.top:SetPoint("TOPLEFT", a); e.top:SetPoint("TOPRIGHT", a); e.top:SetHeight(depth)
  e.bottom:SetPoint("BOTTOMLEFT", a); e.bottom:SetPoint("BOTTOMRIGHT", a); e.bottom:SetHeight(depth)
  e.left:SetPoint("TOPLEFT", a); e.left:SetPoint("BOTTOMLEFT", a); e.left:SetWidth(depth)
  e.right:SetPoint("TOPRIGHT", a); e.right:SetPoint("BOTTOMRIGHT", a); e.right:SetWidth(depth)
  function e:Paint(c, alpha)
    for k in pairs(EDGE_COORDS) do self[k]:SetVertexColor(c[1], c[2], c[3], alpha) end
  end
  function e:SetShown(v) for k in pairs(EDGE_COORDS) do self[k]:SetShown(v) end end
  return e
end

-- A looping alpha pulse on a frame or texture: low -> 1 -> low over `period` seconds.
local function Pulse(region, low, period)
  local g = region:CreateAnimationGroup()
  local up = g:CreateAnimation("Alpha"); up:SetOrder(1); up:SetDuration(period / 2)
  local down = g:CreateAnimation("Alpha"); down:SetOrder(2); down:SetDuration(period / 2)
  if up.SetSmoothing then up:SetSmoothing("IN_OUT"); down:SetSmoothing("IN_OUT") end
  g:SetLooping("REPEAT")
  g.up, g.down = up, down
  function g:Set(lo, p)
    self.up:SetFromAlpha(lo); self.up:SetToAlpha(1); self.up:SetDuration(p / 2)
    self.down:SetFromAlpha(1); self.down:SetToAlpha(lo); self.down:SetDuration(p / 2)
  end
  g:Set(low, period)
  return g
end

-- Let the screen clamp take in what sticks out of the panel: the top ornament, or a painted frame
-- all round. Only touch it when it changes: setting it on every refresh re-clamps the frame and
-- cancels a drag in progress. What's docked to the tracker moves with its edge.
local edge = "0:0:0"
local function Edge(top, side, bottom)
  local key = top .. ":" .. side .. ":" .. bottom
  if key == edge then return end
  edge = key
  frame:SetClampRectInsets(-side, side, top, -bottom)
  ns.Fire("TrackerEdge")
end
-- The painted frame's edge (nothing when it's off).
local function FrameEdge() Edge(UI.FrameReach(frame, "top"), UI.FrameReach(frame), UI.FrameReach(frame, "bottom")) end

local function BuildOrnate()
  orn = { corners = {}, parts = {} }
  for i, c in ipairs(CORNERS) do
    -- Under the text (BORDER), so a long footer line stays readable over the corner art.
    local t = frame:CreateTexture(nil, "BORDER", nil, 1)
    t:SetTexCoord(c[4], c[5], c[6], c[7])
    orn.corners[i] = t
  end
  -- Top ornament with the emblem in its medallion, over the top edge; a glow pulses behind it.
  orn.plate = frame:CreateTexture(nil, "OVERLAY", nil, 3)
  orn.plate:SetSize(168, 42); orn.plate:SetPoint("TOP", frame, "TOP", 0, 24)
  orn.halo = frame:CreateTexture(nil, "OVERLAY", nil, 2)
  orn.halo:SetTexture(Theme.ART .. "fx_dot"); orn.halo:SetBlendMode("ADD")
  orn.halo:SetSize(46, 46); orn.halo:SetPoint("CENTER", orn.plate, "TOP", 0, -24)
  orn.haloPulse = Pulse(orn.halo, 0.35, 3.6)
  -- Crest: dark disc, the emblem (frame.crest), the ring and a role badge.
  orn.disc = frame:CreateTexture(nil, "ARTWORK", nil, -2); orn.disc:SetTexture(Theme.ART .. "crest_disc")
  orn.ring = frame:CreateTexture(nil, "ARTWORK", nil, 2); orn.ring:SetTexture(Theme.ART .. "crest_ring")
  orn.role = frame:CreateTexture(nil, "OVERLAY", nil, 4)
  -- Inner glow round the panel.
  orn.glow = EdgeGlow(frame, "BACKGROUND", 2, 18)
  -- The NOW card's inner glow pulses. It's drawn on the panel (the card is hidden and shown on
  -- every refresh, which mustn't restart the pulse) and shows through the card's light fill.
  local pg = EdgeGlow(frame, "BORDER", -1, 14, frame.now)
  pg.anims = {}
  for _, k in ipairs({ "top", "bottom", "left", "right" }) do pg.anims[#pg.anims + 1] = Pulse(pg[k], 0.35, 3.6) end
  function pg:Run(motion)
    for _, g in ipairs(self.anims) do
      if motion == "off" then g:Stop(); g:GetParent():SetAlpha(0.7)
      else
        g:Set(0.35, motion == "calm" and 6 or 3.6)
        if not g:IsPlaying() then g:Play() end
      end
    end
  end
  function pg:Stop() for _, g in ipairs(self.anims) do g:Stop() end end
  orn.pulse = pg
  -- Particles are panel textures too, above the backdrop and below the content; their paths
  -- are kept inside the panel. Hiding the tracker stops them; showing it starts them again.
  frame:HookScript("OnHide", function() if orn.fxKey then orn.fxKey = nil end end)
end

-- A particle's path as keyframes { t (0-1 of the loop), x, y, degrees, alpha }, from the mockup's
-- CSS animations (y up). Rising and falling paths shrink to fit a short panel (fit 0-1).
local function Keys(kind, peak, fit)
  local P, f = peak, fit
  if kind == "rise" then return { { 0, 0, 0, 0, 0 }, { 0.15, 0, 39 * f, 0, P }, { 1, 0, 260 * f, 0, 0 } }
  elseif kind == "mote" then return { { 0, 0, 0, 0, 0 }, { 0.35, 0, 52 * f, 0, P }, { 1, 0, 150 * f, 0, 0 } }
  elseif kind == "wisp" then
    return { { 0, 0, 0, 0, 0 }, { 0.3, 8, 50 * f, 0, P * 0.8 }, { 0.6, 16, 100 * f, 0, P * 0.8 }, { 1, -8, 200 * f, 0, 0 } }
  elseif kind == "rune" then return { { 0, 0, 0, 0, 0 }, { 0.25, 0, 55 * f, -45, P }, { 1, 0, 220 * f, -180, 0 } }
  elseif kind == "fall" then return { { 0, 0, 0, 0, 0 }, { 0.15, 3, -45 * f, 0, P }, { 1, 22, -300 * f, 0, 0 } }
  elseif kind == "leaf" then
    return { { 0, 0, 0, 0, 0 }, { 0.15, -4, -42 * f, -48, P }, { 0.5, -14, -140 * f, -160, P * 0.59 }, { 1, 10, -300 * f, -320, 0 } }
  elseif kind == "spark" then return { { 0, 0, 0, 0, 0 }, { 0.08, 10, 6, 0, P }, { 0.55, 66, 44, 0, 0 }, { 1, 120, 80, 0, 0 } }
  elseif kind == "glint" then return { { 0, 0, 0, 0, 0 }, { 0.5, 0, 0, 0, P }, { 1, 0, 0, 0, 0 } }
  end
  return { { 0, 0, 0, 0, 0 }, { 0.3, 0, 40 * f, 0, P }, { 1, 0, 140 * f, 0, 0 } }
end
local SEGMENTS = 3 -- the most segments any path has

local function Particle(i)
  local p = orn.parts[i]
  if p then return p end
  p = frame:CreateTexture(nil, "BORDER", nil, -2)
  p:SetBlendMode("ADD")
  p.g = p:CreateAnimationGroup()
  p.g:SetLooping("REPEAT")
  -- One step per segment, run in order; each holds its end state while the next runs.
  p.seg = {}
  for n = 1, SEGMENTS do
    local seg = {}
    seg.move = p.g:CreateAnimation("Translation"); seg.move:SetOrder(n)
    seg.fade = p.g:CreateAnimation("Alpha"); seg.fade:SetOrder(n)
    seg.spin = p.g:CreateAnimation("Rotation"); seg.spin:SetOrder(n)
    p.seg[n] = seg
  end
  p:Hide()
  orn.parts[i] = p
  return p
end

local function SetPath(p, keys, d)
  for n = 1, SEGMENTS do
    local seg, a, b = p.seg[n], keys[n], keys[n + 1]
    if b then
      local dur = math.max(0.01, (b[1] - a[1]) * d)
      seg.move:SetOffset(b[2] - a[2], b[3] - a[3]); seg.move:SetDuration(dur)
      seg.spin:SetDegrees(b[4] - a[4]); seg.spin:SetDuration(dur)
      seg.fade:SetFromAlpha(a[5]); seg.fade:SetToAlpha(b[5]); seg.fade:SetDuration(dur)
    else -- unused: an instant step that changes nothing
      seg.move:SetOffset(0, 0); seg.move:SetDuration(0.01)
      seg.spin:SetDegrees(0); seg.spin:SetDuration(0.01)
      seg.fade:SetFromAlpha(0); seg.fade:SetToAlpha(0); seg.fade:SetDuration(0.01)
    end
  end
end

local function StopParticles()
  for _, p in ipairs(orn.parts) do p.g:Stop(); p:Hide() end
  orn.fxKey = nil
end

-- Where particle i starts: rising kinds from near the bottom, falling ones from the top.
local function PlaceParticle(p, i, look, h)
  local k = FX[look.fx] or FX.mote
  local x = ((i * 37 + 9) % 96) / 100 * W
  if look.fx == "spark" then x = x * 0.5 end -- sparks fly up and right
  p:ClearAllPoints()
  if k.top and k.top >= 0.5 then
    p:SetPoint("CENTER", frame, "BOTTOMLEFT", x, math.max(4, (1 - k.top) * math.min(h, 300)))
  else
    local top = k.top or (((i * 29 + 7) % 86 + 6) / 100)
    p:SetPoint("CENTER", frame, "TOPLEFT", x, -math.max(4, top * h))
  end
end

-- Start (or keep running) the look's particles in a panel h tall. A refresh only moves them;
-- they start over when the look, the motion or the panel's size changes a lot.
local function RunParticles(look, motion, h)
  local n = FX_COUNT[motion] or 0
  local key = look.key .. ":" .. motion .. ":" .. math.floor(h / 100)
  if orn.fxKey == key then
    for i = 1, n do PlaceParticle(Particle(i), i, look, h) end
    return
  end
  StopParticles()
  orn.fxKey = key
  local k = FX[look.fx] or FX.mote
  local slow = motion == "calm" and 1.6 or 1
  local fit = math.min(1, (h * 0.85) / 300)
  for i = 1, n do
    local p = Particle(i)
    local c = look.c.fx[(i - 1) % #look.c.fx + 1]
    PlaceParticle(p, i, look, h)
    p:SetTexture(Theme.ART .. k.tex)
    p:SetSize(k.w, k.h)
    p:SetVertexColor(c[1], c[2], c[3], 1)
    p:SetAlpha(1)
    if p.SetRotation then p:SetRotation(look.fx == "spark" and math.rad(32) or 0) end
    local d = (look.fxTime + ((i - 1) % 4) * 0.7) * slow
    SetPath(p, Keys(look.fx, motion == "calm" and 0.7 or 0.95, fit), d)
    -- Hidden until its turn, then shown and played; staggered so they don't move in step.
    local wait = ((i - 1) * look.fxTime / 10 * 1.3) % d
    C_Timer.After(wait, function()
      if orn.fxKey == key and frame:IsShown() then p:Show(); p.g:Play() end
    end)
  end
end

-- Hide the still pieces (every refresh lays them out again); all = also the moving ones.
local function HideOrnate(all)
  if not orn then return end
  for _, t in ipairs(orn.corners) do t:Hide() end
  orn.plate:Hide(); orn.disc:Hide(); orn.ring:Hide(); orn.role:Hide()
  orn.glow:SetShown(false)
  if all then
    orn.halo:Hide(); orn.haloPulse:Stop()
    StopParticles()
    orn.pulse:SetShown(false); orn.pulse:Stop()
    frame.cgFrame:Paint() -- back to the plain panel when the style is off
    FrameEdge()
  end
end

-- The halo pulses behind the top ornament, or wider behind a painted frame's crest.
local haloFramed
local function PlaceHalo(framed)
  if haloFramed == framed then return end
  haloFramed = framed
  orn.halo:ClearAllPoints()
  if framed then
    orn.halo:SetDrawLayer("BORDER", 1)
    orn.halo:SetSize(170, 110); orn.halo:SetPoint("CENTER", frame, "TOP", 0, 16)
  else
    orn.halo:SetDrawLayer("OVERLAY", 2)
    orn.halo:SetSize(46, 46); orn.halo:SetPoint("CENTER", orn.plate, "TOP", 0, -24)
  end
end

-- Dress the panel in `look`: its painted frame (UI/Frames.lua) when it has one, else the small
-- corners and top ornament. compact: no crest or top ornament.
local function PaintOrnate(look, compact)
  local c = look.c
  frame.cgFrame:Resize(compact and 0.22 or 0.28, not compact and 1 or nil)
  local framed = frame.cgFrame:Paint() ~= nil
  if not framed then
    frame:SetBackdropColor(c.base1[1], c.base1[2], c.base1[3], ns.db.bgAlpha or 0.9)
    frame:SetBackdropBorderColor(c.metal[1], c.metal[2], c.metal[3], 0.55)
    local size = compact and 30 or 48
    local off = compact and 3 or 5
    for i, spot in ipairs(CORNERS) do
      local t = orn.corners[i]
      t:SetTexture(look.corner); t:SetSize(size, size)
      t:ClearAllPoints(); t:SetPoint(spot[1], frame, spot[1], spot[2] * off, spot[3] * off)
      t:Show()
    end
  end
  orn.glow:Paint(c.glow, compact and 0.12 or 0.2); orn.glow:SetShown(true)
  local motion = Theme.Motion()
  if compact then
    orn.halo:Hide(); orn.haloPulse:Stop()
    StopParticles()
    orn.pulse:SetShown(false); orn.pulse:Stop()
    FrameEdge()
    return
  end
  -- Keep the top ornament on screen when the tracker is dragged to the top edge.
  if framed then FrameEdge()
  else
    Edge(24, 0, 0)
    orn.plate:SetTexture(look.plate); orn.plate:Show()
  end
  PlaceHalo(framed)
  orn.halo:SetVertexColor(c.glow[1], c.glow[2], c.glow[3], 1); orn.halo:Show()
  if motion == "off" then orn.haloPulse:Stop(); orn.halo:SetAlpha(0.6)
  else
    orn.haloPulse:Set(0.35, motion == "calm" and 6 or 3.6)
    if not orn.haloPulse:IsPlaying() then orn.haloPulse:Play() end
  end
end

-- The NOW card's pulse and particles, once the panel's height is known.
local function PaintOrnateBody(look, h)
  local c, motion = look.c, Theme.Motion()
  orn.pulse:Paint(c.glow, 0.32); orn.pulse:SetShown(true)
  orn.pulse:Run(motion)
  if motion == "off" then StopParticles() else RunParticles(look, motion, h) end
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
  menu:SetScript("OnHide", function() catcher:Hide(); menu.page = nil end)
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
  -- Open the menu again on another page (a click closes it first).
  local function page(name) return function() menu.page = name; OpenMenu() end end
  if menu.page == "theme" then
    head("Tracker theme")
    local cur = ns.Theme.PickerValue()
    for _, o in ipairs(ns.Theme.PickerOptions()) do
      local mark = o.value == cur and CHECK or "      "
      item(mark .. o.label, function() ns.Theme.PickerSet(o.value) end)
    end
    item("|cff9a9a9a\194\171 Back|r", page(nil))
  else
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
  if ns.Theme.Ornate() then item("Theme: " .. ns.Theme.Label() .. "  |cff9a9a9a\194\187|r", page("theme")) end
  item("Order: " .. (ns.db.closestFirst and "closest first" or "the plan's (best XP)"), function() ns.ToggleClosest() end)
  item(ns.QuestList.Wanted() and "Hide the quest list" or "Show the quest list", function() ns.Fire("ToggleQuestList") end)
  item(ns.db.lock and "Unlock (move the tracker, arrow, list)" or "Lock in place", function() ns.ToggleLock() end)
  item("Open the full guide", function() ns.Fire("OpenGuide") end)
  item("Hide the tracker", function() frame:Hide(); ns.char.hidden = true end)
  end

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
  -- r.step: the row's own step, when it isn't the one shown (a quest done in the same area).
  r.box:SetScript("OnClick", function()
    local step = r.step or ns.route[ns.ViewIndex()]
    if step and r.s then ns.MarkSub(step, r.s, not ns.SubDone(step, r.s)) end
  end)
  UI.Tooltip(r.box, "Done?", "Click to mark this objective done or not done.")
  r.text = UI.Text(r, "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", r.box, "TOPRIGHT", 6, 0)
  r.text:SetWidth(W - 48)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, button)
    local step = self.step or ns.route[ns.ViewIndex()]
    if self.wp and button ~= "RightButton" then
      ns.Fire("SetWaypoints", { id = "ql:" .. self.quest, title = self.label, wp = { self.wp } }, true)
      return
    end
    if not step or not self.s then return end
    if button == "RightButton" then ns.MarkSub(step, self.s, not ns.SubDone(step, self.s))
    else ns.Fire("SetWaypoints", { id = step.id .. ":manual", title = step.title, wp = ns.SubWaypoints(self.s) }, true) end
  end)
  UI.Tooltip(r, function() return r.s and ns.SubText(r.s) or (r.label or "") end, function()
    if not r.s then return r.wp and { "Click: waypoint to this quest" } or {} end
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
  -- onButton: what only the button does (Learn spends a point; the row itself just opens talents).
  h.btn = UI.Button(h, "", 62, function() local f = h.onButton or h.onClick; if f then f() end end)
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
    local lines = type(self.tipLines) == "function" and self.tipLines() or self.tipLines
    for _, l in ipairs(lines or {}) do GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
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
  if frame then return end -- once per session (the widget lists below are built for this frame)
  frame = UI.Panel("CoffeyGuideTracker", UIParent, W, 200)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if not ns.db.lock then self:StartMoving(); return end
    ns.LockedHint()
  end)
  frame:SetScript("OnDragStop", function(self) SavePos(self); if ns.QuestItemButtonMoved then ns.QuestItemButtonMoved() end end)
  frame:HookScript("OnHide", function() if ns.QuestItemButton then ns.QuestItemButton(nil) end end)
  -- Shown again (also after Alt-Z hides the whole UI): lay out again, which brings the item button back.
  frame:HookScript("OnShow", function() if ns.QueueRefresh then ns.QueueRefresh() end end)
  frame:SetScale(ns.db.scale or 1)
  UI.Style(frame, ns.db.bgAlpha)
  UI.Frame(frame, { u = 0.28, crest = 1, alpha = function() return ns.db.bgAlpha or 0.9 end })
  ApplyPos()

  BuildFlair()

  -- Header: class crest, zone, its band and progress, ⋯ and ×.
  frame.crest = frame:CreateTexture(nil, "ARTWORK")
  frame.crest:SetSize(24, 24)
  frame.ring:SetPoint("TOPLEFT", frame.crest, "TOPLEFT", -2, 2)
  frame.ring:SetPoint("BOTTOMRIGHT", frame.crest, "BOTTOMRIGHT", 2, -2)
  frame.title = UI.Text(frame, "GameFontNormalLarge")
  frame.titleColor = { frame.title:GetTextColor() }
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
  frame.dots = UI.Glyph(frame, 20, "dots", "More", "Zone actions, earlier and later steps, compact tracker, the quest list, lock in place and the full guide.", function() OpenMenu() end)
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
  frame.alsoLabel = UI.Text(frame, "GameFontNormalSmall")
  frame.alsoLabel:SetText("|cff808080ALSO IN THIS AREA|r")
  frame.trows = {}

  BuildHeadsUp()
  BuildOrnate()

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
    frame.rule, frame.banner, frame.now, frame.alsoLabel, frame.thenLabel, frame.heads, frame.sep, frame.after, frame.stepCount, frame.action }
  for _, w in ipairs(ALL_BODY) do w:Hide() end
  for _, t in ipairs(frame.corners) do t:Hide() end
  for _, r in ipairs(frame.trows) do r:Hide() end
  HideOrnate(false)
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

local function Crest(size, x, y, look)
  frame.crest:SetSize(size, size)
  frame.crest:ClearAllPoints(); frame.crest:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
  frame.crest:Show()
  if look then
    local c = look.c
    frame.crest:SetTexture(look.emblem); frame.crest:SetTexCoord(0, 1, 0, 1)
    local ring = size * 36 / 26
    orn.disc:SetSize(ring, ring); orn.disc:ClearAllPoints(); orn.disc:SetPoint("CENTER", frame.crest)
    orn.disc:SetVertexColor(c.glowDeep[1], c.glowDeep[2], c.glowDeep[3], 1); orn.disc:Show()
    orn.ring:SetSize(ring, ring); orn.ring:ClearAllPoints(); orn.ring:SetPoint("CENTER", frame.crest)
    orn.ring:SetVertexColor(c.metal[1], c.metal[2], c.metal[3], 1); orn.ring:Show()
    if look.role and size >= 20 then
      orn.role:SetTexture(Theme.ART .. "role_" .. look.role:lower())
      orn.role:SetVertexColor(c.metal[1], c.metal[2], c.metal[3], 1)
      orn.role:SetSize(15, 15); orn.role:ClearAllPoints(); orn.role:SetPoint("CENTER", frame.crest, "BOTTOMRIGHT", 3, 1)
      orn.role:Show()
    end
    return
  end
  UI.ClassIcon(frame.crest, ns.player.class)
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
    local head, sub = Split(s, true)
    local id = s.quest and s.quest[2]
    local c = {
      s = s, i = now, plan = plan, near = near, head = head, sub = sub,
      icon = ns.ACT_ICONS[s.act] or ns.ACT_ICONS.note, count = ns.SubProgress(s),
      onDone = function() ns.MarkSub(step, s, true) end,
      -- On a turn-in row too while the quest isn't ready: "Ring Shay's bell and lead her back".
      item = id and s.act ~= "accept" and (s.act ~= "turnin" or ns.TurninReady(s) == false) and ns.QuestItem(id) or nil,
    }
    if id and s.act ~= "turnin" and not near and ns.SoloSkippable(id) then
      c.skip = function() ns.SkipQuest(step, id) end
    end
    local extra = HearthNote(s) or (s.act == "accept" and PartyNote(id) and (ns.C("info") .. PartyNote(id) .. ": ask them to share it|r"))
    if extra then c.sub = (c.sub and (c.sub .. "\n") or "") .. extra end
    c.label = TurninLabel(s, near)
    -- Closest first put this ahead of the plan's next row: say so.
    if not near and not c.label and ns.db.closestFirst and idx == cur then
      local _, first = ns.PlanProgress(step)
      if first and first ~= now then c.label = ns.C("cur") .. "NOW|r  |cff808080CLOSEST FIRST|r" end
    end
    if near then
      c.sub = (s.npc and (s.npc .. ". ") or "") .. "You're passing by, so hand it in now instead of coming back."
    elseif ns.TurninReady(s) == false then
      c.sub = (c.sub and (c.sub .. "\n") or "") .. ns.C("warn") .. "Your quest log says it isn't finished: check its objectives.|r"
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

-- The next rows after NOW that are open and available (THEN). together: quests listed above THEN.
local function ThenRows(step, c, max, together)
  local out, skip = {}, {}
  if not c.plan then return out end
  for _, t in ipairs(together or {}) do
    if t.step == step then for i, s in ipairs(c.plan) do if s == t.row then skip[i] = true end end end
  end
  for _, i in ipairs(ns.UpNext(step, c.plan, c.i, c.near, max, skip)) do out[#out + 1] = c.plan[i] end
  return out
end

-- Quests in your log done where NOW is (Router.lua).
local function TogetherRows(step, c, max)
  if not (c.plan and c.s) or c.near then return {} end
  return ns.Together(step, c.plan, c.i, max)
end

-- A quest that's ready in your log that the route won't bring you back to: its turn-in is at a
-- step behind this one, or off the route (Questie knows where). A turn-in at this or a later
-- step is the plan working as written, so it's left to the plan. Returns the closest one, where
-- it goes and how many more there are. Ones you hid with right-click are left out.
local stepIndex, stepIndexFor = {}, nil
local function RouteIndex(st)
  if stepIndexFor ~= ns.route then
    stepIndex, stepIndexFor = {}, ns.route
    for i, s in ipairs(ns.route) do stepIndex[s] = i end
  end
  return stepIndex[st]
end
ns.On("QuestTurnedIn", function(id) if id and ns.char and ns.char.readyHide then ns.char.readyHide[id] = nil end end)
local function ReadyElsewhere(step)
  local here = {}
  for _, s in ipairs(ns.PlanFor(step) or {}) do
    if s.act == "turnin" and s.quest and s.quest[2] then here[s.quest[2]] = true end
  end
  for _, q in ipairs(step.quests or {}) do if type(q) == "table" and q[2] then here[q[2]] = true end end
  local hide, skip = ns.char.readyHide or {}, ns.char.skipQuest or {}
  local best, bestD, bestT, count = nil, nil, nil, 0
  local at = RouteIndex(step) or 0
  for id in pairs(ns.logIDs) do
    if not here[id] and not hide[id] and not skip[id] and ns.QuestReady(id) then
      local t = ns.TurninFor(id)
      local later = t and t.step and (RouteIndex(t.step) or 0) >= at
      if t and t.wp and not later then
        count = count + 1
        local d = ns.WaypointDirection(t.wp) or math.huge
        if not best or d < bestD or (d == bestD and id < best) then best, bestD, bestT = id, d, t end
      end
    end
  end
  if best then return best, bestT, count - 1 end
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
  local sv = ns.Services and ns.Services.RepairHeadsUp()
  if sv then return sv end
  local L, plan, info, behind
  if ns.db.talentAdvice then L, plan, info, behind = ns.PendingTalent() end
  local unspent = plan and ns.UnspentTalentPoints() or 0
  if plan and (unspent > 0 or behind) then
    local learn = unspent > 0 and ns.db.learnTalent ~= false and ns.CanLearnTalent()
    local head = unspent > 0 and (ns.C("good") .. (unspent == 1 and "1 talent point:" or (unspent .. " talent points:")) .. "|r ")
                 or (ns.C("warn") .. "Missing talent:|r ")
    return { icon = info and info.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
      text = head .. ns.TalentText(plan) .. "  |cff808080(" .. (plan[3] or "") .. ")|r",
      button = learn and "Learn" or "Talents",
      onClick = function() if ToggleTalentFrame then ToggleTalentFrame() end end,
      onButton = learn and function()
        if not ns.LearnPlannedTalent() and ToggleTalentFrame then ToggleTalentFrame() end
      end or nil,
      tipTitle = "Talent plan",
      tipLines = learn and { "Learn takes " .. ns.TalentText(plan) .. " now. Click the line to open your talents instead." }
        or { "Click to open your talents. The next pick glows in the talent window." } }
  end
  local bags = ns.Services and ns.Services.BagsHeadsUp()
  if bags then return bags end
  local open = ns.StillOpen()
  if #open > 0 then
    local st = ns.route[open[1]]
    return { icon = ns.KIND_ICONS[st.kind] or ns.KIND_ICONS.quest,
      text = ns.C("warn") .. "Still open:|r " .. (st.title or "?") .. (#open > 1 and ("  |cff808080+" .. (#open - 1) .. " more|r") or ""),
      button = "View", onClick = function() ns.SetView(open[1]) end,
      tipTitle = "Still open", tipLines = { "A class quest or mount you've outleveled without doing. It no longer holds up the route. View it; Done or Skip there clears this." } }
  end
  local rid, rt, rmore = ReadyElsewhere(step)
  if rid then
    local title = ns.logIDs[rid]
    title = type(title) == "string" and title or "Quest"
    -- Worked out on hover, so the distance is current.
    local function tip()
      local where = ns.DirectionText(rt.wp)
      local out = { (rt.npc and ("Turn it in at " .. rt.npc) or "Turn it in") .. (where and (", " .. where) or "") .. "." }
      if rt.step then out[#out + 1] = "The route handed it in at " .. (rt.step.title or "an earlier step") .. ", which is behind you." end
      if not rt.step then
        out[#out + 1] = rt.listed and ("Part of " .. (rt.listed.title or "a class quest") .. ".")
          or "It isn't on the guide's route; the location comes from Questie's database."
      end
      out[#out + 1] = "Map sets the arrow. Right-click to stop reminding you about this quest."
      return out
    end
    return { icon = ns.ACT_ICONS.turnin,
      text = ns.C("good") .. "Ready:|r " .. Gold(title) .. (rt.npc and ("  |cffaaaaaa" .. rt.npc .. "|r") or "")
        .. (rmore > 0 and ("  |cff808080+" .. rmore .. " more|r") or ""),
      button = "Map",
      onClick = function() ns.Fire("SetWaypoints", { id = "ready:" .. rid, title = title, wp = { rt.wp } }, true) end,
      onRightClick = function() ns.char.readyHide = ns.char.readyHide or {}; ns.char.readyHide[rid] = true; ns.Fire("Refresh") end,
      tipTitle = title .. " is complete", tipLines = tip }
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
  local chain, astep, ai
  if ns.AttunementHint then chain, astep, ai = ns.AttunementHint(step) end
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

local function RefreshCompact(step, idx, cur, c, zf, banner, look)
  local y = 9
  if look then PaintOrnate(look, true) end
  Crest(18, 10, y, look)
  frame.close:Show(); frame.dots:Show()
  y = LayoutBanner(banner, y + 24)
  local text = (c.label and FlightLabel() and (FlightLabel() .. "\n") or "") .. c.head .. (c.count and ("  " .. UI.AccentHex() .. c.count .. "|r") or "")
  if c.near then text = text .. ("  " .. ns.C("good") .. "%d yd|r"):format(c.near.dist)
  elseif c.s and ns.TurninReady(c.s) then
    local wps = ns.SubWaypoints(c.s)
    local dist, word = ns.WaypointDirection(wps and wps[1])
    text = text .. "  " .. ns.C("good") .. "ready" .. (dist and (dist < 15 and " · here" or ("  %d yd %s"):format(dist, SHORT[word] or "")) or "") .. "|r"
  end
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
  if ns.QuestItemButton then ns.QuestItemButton(c.item, frame, 34 + UI.FrameReach(frame), 2) end
end

local function Refresh()
  if not frame or not frame:IsShown() then return end
  local p = ns.player
  p.level = UnitLevel("player")
  HideAll()

  local cur = ns.PerfCall("tracker: current step (all plans)", ns.CurrentIndex)
  local idx = ns.ViewIndex()
  local step = ns.route[idx]
  local compact = IsCompact()
  hearthShown = false
  local flair = Flair()

  if not step then
    frame.title:SetFontObject(UI.Font("GameFontNormalLarge"))
    frame.title:ClearAllPoints(); frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -12)
    frame.title:SetText("No route for this character yet")
    frame.title:SetTextColor(unpack(frame.titleColor))
    frame.title:Show()
    frame.band:ClearAllPoints(); frame.band:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -4)
    frame.band:SetText("The guide covers levels 1-60 for every race. Type /cguide sync, or open the full guide for talents, gear and professions.")
    HideOrnate(true)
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

  local c = ns.PerfCall("tracker: NOW card", NowContent, step, idx, cur)
  local banner = ns.PerfCall("tracker: jump suggestion", BannerContent)

  -- Watermark in NOW: the look's emblem (ornate) or the class spell icon (simple).
  local look = ns.Theme.Current()
  if not look then HideOrnate(true) end
  local mark = CLASS_MARK[p.class]
  local nm = frame.now.mark
  nm:SetShown(look ~= nil or (flair and mark ~= nil))
  nm:ClearAllPoints()
  if look then
    nm:SetTexture(look.emblem); nm:SetDesaturated(false)
    nm:SetVertexColor(1, 1, 1, 0.15)
    nm:SetPoint("BOTTOMRIGHT") -- size and crop once the card's height is known
  elseif flair and mark then
    local r, g, b = UI.Accent()
    nm:SetTexture("Interface\\Icons\\" .. mark); nm:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    nm:SetDesaturated(true)
    nm:SetVertexColor(r, g, b, 0.12)
    nm:SetSize(110, 110); nm:SetPoint("BOTTOMRIGHT", 26, -30)
  end

  if compact then RefreshCompact(step, idx, cur, c, zf, banner, look); return end

  for _, t in ipairs(frame.corners) do t:SetShown(flair and not look) end
  frame.close:Show(); frame.dots:Show()

  -- Header. The ornate style leaves room for the top ornament.
  local top = look and 20 or 10
  if look then PaintOrnate(look, false); Crest(26, 14, top, look) else Crest(24, 10, top) end
  frame.title:SetFontObject(UI.Font("GameFontNormalLarge"))
  if look then frame.title:SetTextColor(look.c.metalHi[1], look.c.metalHi[2], look.c.metalHi[3])
  else frame.title:SetTextColor(unpack(frame.titleColor)) end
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

  local y = math.max(top + 34, top + frame.title:GetStringHeight() + 2 + frame.band:GetStringHeight() + 4)
  local paceText = idx == cur and ns.PaceText and ns.PerfCall("tracker: pace", ns.PaceText, step)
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
    frame.rule:Paint(look and look.c.metal)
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
  if look then
    -- The emblem sits 28px past the card's right edge and 34px below it; show only the part on
    -- the card (the card doesn't clip its own textures).
    local S, R, B = 134, 28, 34
    local vw, vh = S - R, math.min(nowH, S - B)
    now.mark:SetSize(vw, vh)
    now.mark:SetTexCoord(0, vw / S, (S - B - vh) / S, (S - B) / S)
  end
  now:ClearAllPoints(); now:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -y)
  now:Show()
  if ns.QuestItemButton then ns.PerfCall("tracker: item button", ns.QuestItemButton, c.item, now, -8, 8) end
  y = y + nowH + 8

  -- ALSO IN THIS AREA: quests to do along with NOW.
  local used = 0
  local also = ns.PerfCall("tracker: same area", TogetherRows, step, c, 3)
  if #also > 0 then
    frame.alsoLabel:ClearAllPoints(); frame.alsoLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
    frame.alsoLabel:Show()
    y = y + 15
    for _, t in ipairs(also) do
      used = used + 1
      local r = ThenRow(used)
      r.s, r.step, r.wp, r.quest, r.label = t.row, t.step, t.wp, t.id, t.title
      -- Off the route there's nothing to tick: the quest log says when it's done.
      r.box:Show(); r.box:EnableMouse(t.row ~= nil)
      r.box.tex:SetTexture(t.row and UI.STATUS.todo or UI.STATUS.current)
      r.text:SetText(Gold(t.title) .. (t.count and ("  |cffaaaaaa(" .. t.count .. ")|r") or ""))
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
      r:SetHeight(math.max(16, r.text:GetStringHeight() + 4))
      r:Show()
      y = y + r:GetHeight() + 2
    end
    y = y + 6
  end

  -- THEN.
  local rows = ns.PerfCall("tracker: THEN rows", ThenRows, step, c, 2, also)
  local checklist = (not c.s) and c.quests and #c.quests > 0 and c.quests or nil
  if #rows > 0 or checklist then
    frame.thenLabel:SetText("|cff808080" .. (c.near and "THEN, BACK ON THE PLAN" or "THEN") .. "|r")
    frame.thenLabel:ClearAllPoints(); frame.thenLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -y)
    frame.thenLabel:Show()
    y = y + 15
    local n = used
    if #rows > 0 then
      for _, s in ipairs(rows) do
        n = n + 1
        local r = ThenRow(n)
        r.s, r.step, r.wp, r.quest, r.label = s, nil, nil, nil, nil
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
        if n >= used + 3 then break end
        n = n + 1
        local name = type(q) == "table" and q[1] or q
        local r = ThenRow(n)
        r.s, r.step, r.wp, r.quest, r.label = nil, nil, nil, nil, name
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
  local hu = not banner and ns.PerfCall("tracker: heads-up", HeadsUp, step)
  if hu then
    local h = frame.heads
    h.icon:SetTexture(hu.icon)
    h.text:SetText(hu.text)
    h.onClick, h.onRightClick, h.tipTitle, h.tipLines = hu.onClick, hu.onRightClick, hu.tipTitle, hu.tipLines
    h.onButton = hu.onButton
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

  if look then y = y + 6 end -- a little more room for the bottom corners
  frame:SetHeight(y + 6)
  if look then PaintOrnateBody(look, y + 6) end
end

---------------------------------------------------------------------------
-- Context: instances, combat, mouseover
---------------------------------------------------------------------------
local inCombat = false
-- The mouse is over the tracker or something docked to it (the arrow, the quest list).
local function Hovered()
  if frame.IsMouseOver and frame:IsMouseOver() then return true end
  for _, name in ipairs({ "CoffeyGuideArrow", "CoffeyGuideQuestList" }) do
    local f = _G[name]
    if f and f:GetParent() == frame and f:IsShown() and f.IsMouseOver and f:IsMouseOver() then return true end
  end
  return false
end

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
  elseif db.mouseoverFade and not Hovered() then alpha = 0.4 end
  frame:SetAlpha(alpha)
end

local ctx = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
  pcall(ctx.RegisterEvent, ctx, e)
end
ns.PerfFrame("TrackerContext", ctx)
ctx:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_REGEN_DISABLED" then inCombat = true elseif e == "PLAYER_REGEN_ENABLED" then inCombat = false
  else context.override = false end
  if ns.db then ApplyContext() end
end)
-- Mouseover fade needs polling; the poll is only installed while that option is on.
local acc = 0
local function Poll(_, elapsed)
  acc = acc + elapsed
  if acc < 0.2 then return end
  acc = 0
  if frame and frame:IsShown() then ApplyContext() end
end
local function UpdatePoll()
  ctx:SetScript("OnUpdate", (ns.db and ns.db.mouseoverFade) and Poll or nil)
end
ns.On("Login", UpdatePoll)
ns.On("SettingsChanged", function() UpdatePoll(); if ns.db and not ns.db.mouseoverFade then ApplyContext() end end)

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
-- The distance on a turn-in in NOW (nearby, or ready where the plan is) updates as you walk,
-- without a full refresh.
ns.On("NearbyMoved", function()
  if not (frame and frame:IsShown()) then return end
  local plan, now, near = ns.NowRow(ns.route[ns.ViewIndex()])
  local s = plan and now and plan[now]
  local label = s and TurninLabel(s, near)
  if not label then return end
  if IsCompact() then Refresh()
  elseif not FlightLabel() then frame.now.label:SetText(label) end
end)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(30, ns.PerfWrap("ticker: hearth", function() if hearthShown and frame and frame:IsShown() then Refresh() end end))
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
