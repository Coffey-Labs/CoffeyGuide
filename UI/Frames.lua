-- Painted window frames: with the ornate style on, the guide's windows wear a frame painted for
-- your talent tree (the look the tracker shows). A look has five pieces in Art/Frames, drawn by
-- tools/frames/build.py: a corner (mirrored four ways), a rail along and a rail down (each
-- repeats), a crest for the top edge and an ornament for the bottom one. The frame sits around
-- the panel, just over its edge, so what's inside keeps its place.
local ADDON, ns = ...
local UI, Theme = ns.UI, ns.Theme
local ART = "Interface\\AddOns\\CoffeyGuide\\Art\\Frames\\"

-- Distances in the art, in its own units; `u` is how many pixels a unit takes in a window.
local OUTER, INNER = 74, 102          -- the rail's outer and inner line, in the corner and rail pieces
local MIDDLE = (OUTER + INNER) / 2
local CORNER, TILE, DEPTH = 256, 512, 128 -- corner size, one stretch of rail, rail piece thickness
local TOP = { w = 512, h = 256, seat = 176 }   -- seat: how far down the piece the rail runs
local BOTTOM = { w = 320, h = 128, seat = 46 }
local WINGS = 45                      -- how far the corners' ornaments mostly reach past the rail

local frames = {}

-- The look to frame windows with: nil when the style isn't ornate, painted frames are off, or
-- the look has none (the class looks, before the first talent point).
function Theme.Framed(look)
  look = look or Theme.Current()
  if look and look.tab > 0 and Theme.Ornate() and ns.db.paintedFrames ~= false then return look end
end

-- Whole stretches of rail that fit a length with the least stretching.
local function Repeats(length, u) return math.max(1, math.floor(length / (TILE * u) + 0.5)) end

local Frame = {}
Frame.__index = Frame

local function Piece(f, layer, sub)
  local t = f:CreateTexture(nil, layer, nil, sub)
  t:Hide()
  return t
end

local function Build(self)
  local f = self.panel
  self.fill = Piece(f, "BACKGROUND", -8)
  self.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
  self.rails, self.corners = {}, {}
  for _, k in ipairs({ "top", "bottom", "left", "right" }) do self.rails[k] = Piece(f, "BORDER", 2) end
  for _, k in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do self.corners[k] = Piece(f, "BORDER", 3) end
  self.crest = Piece(f, "BORDER", 5)
  self.foot = Piece(f, "BORDER", 5)
  self.all = { self.fill, self.crest, self.foot }
  for _, t in pairs(self.rails) do self.all[#self.all + 1] = t end
  for _, t in pairs(self.corners) do self.all[#self.all + 1] = t end
end

-- The rails repeat, so they need the wrap mode (both ways: some clients only read the first, and
-- a rail's long sides are empty); mipmaps (TRILINEAR) keep the small sizes smooth.
local function SetArt(t, look, piece, wrap)
  wrap = wrap or "CLAMP"
  t:SetTexture(ART .. look.key .. "_" .. piece, wrap, wrap, "TRILINEAR")
end

-- How far the frame stands off the panel: its edge runs under the rail.
local function Gap(u) return math.max(1, math.floor((INNER - OUTER) * u - 0.5)) end

-- Pixels from the panel's edge to the outside of the frame, for what docks beside it. 0 when bare.
function UI.FrameReach(f, side)
  local self = f and f.cgFrame
  if not (self and self.look) then return 0 end
  if side == "top" and self.crestScale then return math.ceil(Gap(self.u) + (TOP.seat * self.crestScale - (MIDDLE - OUTER)) * self.u) end
  if side == "bottom" and self.crestScale then
    return math.ceil(Gap(self.u) + ((BOTTOM.h - BOTTOM.seat) * self.crestScale - (MIDDLE - OUTER)) * self.u)
  end
  return math.ceil(Gap(self.u) + WINGS * self.u)
end

-- Where everything goes for the panel's size now.
function Frame:Layout()
  local look = self.look
  if not look then return end
  local f, u = self.panel, self.u
  local w, h = f:GetWidth() or 0, f:GetHeight() or 0
  if w == self.w and h == self.h and u == self.lu and self.crestScale == self.lc then return end
  self.w, self.h, self.lu, self.lc = w, h, u, self.crestScale
  local gap = Gap(u)
  local bw, bh = w + 2 * gap, h + 2 * gap -- the box the rail's outer line draws
  local out = gap + OUTER * u             -- from the panel's edge to the edge of the pieces

  self.fill:ClearAllPoints()
  self.fill:SetPoint("TOPLEFT", -gap + 1, gap - 1); self.fill:SetPoint("BOTTOMRIGHT", gap - 1, -gap + 1)

  -- Corners. In a panel too small for two of them side by side, they meet in the middle.
  local cw = math.min(CORNER, OUTER + bw / (2 * u))
  local ch = math.min(CORNER, OUTER + bh / (2 * u))
  for point, t in pairs(self.corners) do
    local left, top = point:find("LEFT") ~= nil, point:find("TOP") ~= nil
    t:ClearAllPoints()
    t:SetPoint(point, f, point, left and -out or out, top and out or -out)
    t:SetSize(cw * u, ch * u)
    local x, y = cw / CORNER, ch / CORNER
    t:SetTexCoord(left and 0 or x, left and x or 0, top and 0 or y, top and y or 0)
  end

  -- Rails between the corners, a pixel under each so no gap shows.
  local r, inX, inY = self.rails, cw * u - out - 1, ch * u - out - 1
  local lenX, lenY = w - 2 * inX - 2, h - 2 * inY - 2
  self.showX, self.showY = lenX > 1, lenY > 1
  for _, t in pairs(r) do t:ClearAllPoints() end
  r.top:SetPoint("TOPLEFT", inX, out); r.top:SetPoint("TOPRIGHT", -inX, out); r.top:SetHeight(DEPTH * u)
  r.bottom:SetPoint("BOTTOMLEFT", inX, -out); r.bottom:SetPoint("BOTTOMRIGHT", -inX, -out); r.bottom:SetHeight(DEPTH * u)
  r.left:SetPoint("TOPLEFT", -out, -inY); r.left:SetPoint("BOTTOMLEFT", -out, inY); r.left:SetWidth(DEPTH * u)
  r.right:SetPoint("TOPRIGHT", out, -inY); r.right:SetPoint("BOTTOMRIGHT", out, inY); r.right:SetWidth(DEPTH * u)
  local nx, ny = Repeats(math.max(0, lenX), u), Repeats(math.max(0, lenY), u)
  r.top:SetTexCoord(0, nx, 0, 1); r.bottom:SetTexCoord(0, nx, 1, 0)
  r.left:SetTexCoord(0, 1, 0, ny); r.right:SetTexCoord(1, 0, 0, ny)

  -- The crest and the bottom ornament sit on the middle of the rail.
  local s = (self.crestScale or 1) * u
  local rail = (MIDDLE - OUTER) * u - gap -- from the panel's edge in to the middle of the rail
  self.crest:ClearAllPoints(); self.crest:SetSize(TOP.w * s, TOP.h * s)
  self.crest:SetPoint("TOP", f, "TOP", 0, TOP.seat * s - rail)
  self.foot:ClearAllPoints(); self.foot:SetSize(BOTTOM.w * s, BOTTOM.h * s)
  self.foot:SetPoint("TOP", f, "BOTTOM", 0, BOTTOM.seat * s + rail)

  for _, k in ipairs({ "top", "bottom" }) do r[k]:SetShown(self.showX) end
  for _, k in ipairs({ "left", "right" }) do r[k]:SetShown(self.showY) end
end

-- Dress the panel for the look in use, or put its plain edge back. Returns the look it wears.
function Frame:Paint()
  local f = self.panel
  local look = Theme.Framed()
  if not look then
    if self.look then
      self.look, self.key = nil, nil
      for _, t in ipairs(self.all) do t:Hide() end
      UI.Style(f, self.alpha and self.alpha())
      f.cgStripe:Show(); f.cgShadow:Show()
      if self.onChange then self.onChange(false) end
    end
    return nil
  end
  if not self.fill then Build(self) end
  local was = self.look
  self.look = look
  if self.key ~= look.key then
    self.key = look.key
    for _, t in pairs(self.corners) do SetArt(t, look, "corner") end
    SetArt(self.rails.top, look, "edge_h", "REPEAT"); SetArt(self.rails.bottom, look, "edge_h", "REPEAT")
    SetArt(self.rails.left, look, "edge_v", "REPEAT"); SetArt(self.rails.right, look, "edge_v", "REPEAT")
    SetArt(self.crest, look, "top"); SetArt(self.foot, look, "bottom")
    self.w = nil -- lay out again
  end
  -- The background reaches under the rail, in the look's dark color; the panel's own is off.
  local b = look.c.base1
  self.fill:SetVertexColor(b[1], b[2], b[3], self.alpha and self.alpha() or 0.95)
  f:SetBackdropColor(0, 0, 0, 0); f:SetBackdropBorderColor(0, 0, 0, 0)
  f.cgStripe:Hide(); f.cgShadow:Hide()
  self.fill:Show()
  for _, t in pairs(self.corners) do t:Show() end
  self.crest:SetShown(self.crestScale ~= nil); self.foot:SetShown(self.crestScale ~= nil)
  self:Layout()
  for _, k in ipairs({ "top", "bottom" }) do self.rails[k]:SetShown(self.showX) end
  for _, k in ipairs({ "left", "right" }) do self.rails[k]:SetShown(self.showY) end
  if not was and self.onChange then self.onChange(true) end
  return look
end

-- Another size for the same panel (the tracker's compact mode). crest: nil for none.
function Frame:Resize(u, crest)
  self.u, self.crestScale = u, crest
end

-- Give a panel (UI.Panel) a painted frame. o.u: pixels per art unit. o.crest: size of the top and
-- bottom pieces next to the rest, nil for none (small popups). o.alpha(): the background's alpha.
-- o.onChange(framed): move what the corners would cover.
function UI.Frame(f, o)
  local self = setmetatable({ panel = f, u = o.u, crestScale = o.crest, alpha = o.alpha, onChange = o.onChange }, Frame)
  f.cgFrame = self
  frames[#frames + 1] = self
  f:HookScript("OnSizeChanged", function() self:Layout() end)
  self:Paint()
  return self
end

-- Every framed panel, when a setting or the look changes (UI.Restyle).
local painted
function UI.PaintFrames()
  local look = Theme.Framed()
  painted = look and look.key or nil
  for _, x in ipairs(frames) do x:Paint() end
end

-- The talents can arrive after the windows are made.
ns.On("Refresh", function()
  local look = Theme.Framed()
  if (look and look.key or nil) ~= painted then UI.PaintFrames() end
end)
